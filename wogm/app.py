"""FastAPI app: layer metadata and legends, latest-run info, on-demand XYZ tiles, AWC PIREP and
SIGMET/G-AIRMET GeoJSON, static front-end.

Run with ``uv run uvicorn wogm.app:app --port 8000`` and open http://127.0.0.1:8000/.

Hardening (M8a/M8b): single-flight field loads and upstream budgets (503 + Retry-After), per-client
token buckets for tiles, cold tiles and the AWC endpoints (429 + Retry-After), a background disk
cache pruner (``wogm.cache``), gzip for text responses of 1000 bytes or more, ``nosniff`` and
``Referrer-Policy`` headers on every response, and ``WOGM_DOCS=0`` to hide the API docs.
"""

from __future__ import annotations

import functools
import logging
import re
import threading
import time
from collections.abc import AsyncIterator, Callable
from contextlib import asynccontextmanager
from pathlib import Path

import xarray as xr
from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.openapi.docs import get_redoc_html, get_swagger_ui_html
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse, Response
from fastapi.staticfiles import StaticFiles
from starlette.datastructures import MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from wogm import awc, cache, config, dafs, gfs, grids, limits
from wogm.layers import LAYERS, Layer, legend
from wogm.render import empty_png, render_tile
from wogm.sources import SOURCES, Source

log = logging.getLogger("wogm")
if not log.handlers:  # show wogm INFO lines (e.g. AWC upstream requests vs cache hits) in the server log
    _handler = logging.StreamHandler()
    _handler.setFormatter(logging.Formatter("%(levelname)s:     %(name)s: %(message)s"))
    log.addHandler(_handler)
    log.setLevel(logging.INFO)
    log.propagate = False

WEB_DIR = gfs.REPO_ROOT / "web"
MAX_ZOOM = 7
LATEST_TTL_S = 600.0
SURFACE_DIR = "sfc"  # cache-path level segment for layers without levels
# In-memory field cache bound: a 3 km DAFS field is ~7.6 MB (float32), a GFS 0.25° field ~4-8 MB.
FIELD_CACHE_BYTES = 200 * 1024 * 1024

CONFIG_STUB = (
    'window.WOGM_CONFIG = { MAP_PROVIDER: "", MAPS_API_KEY: "", MAP_ID: "" };\n'
    'console.warn("wogm: web/config.local.js not found; using the free Leaflet/OpenStreetMap '
    'basemap. Copy web/config.example.js to web/config.local.js to use Google Maps.");\n'
)

# Headers added to every response (M8b). No CSP yet: the Google/unpkg scripts need one written
# together with the hosting setup (PLAN M8b, out of scope).
SECURITY_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "strict-origin-when-cross-origin",
}
GZIP_MIN_BYTES = 1000  # JSON/JS/CSS/HTML at or above this size are gzipped; PNG tiles never are


def _latest_runs() -> dict[str, str]:
    """Latest run per source as discovered by this process (hint for the cache pruner)."""
    with _lock:
        return {name: run for name, (_t, run) in _latest.items()}


# Disk-cache pruning in a background thread (M8b): at startup, then every 10 min or 500 new files.
pruner = cache.Pruner(data_dir=lambda: data_dir(), latest=lambda: _latest_runs())


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    pruner.start()
    try:
        yield
    finally:
        pruner.stop()


# /docs, /redoc and /openapi.json are served by the routes below so WOGM_DOCS=0 can hide them.
app = FastAPI(
    title="wogm",
    version="0.1.0",
    description=(
        "Self-hosted aviation-weather map tiles from public NOAA data "
        "(XYZ PNG tiles; Leaflet/OSM by default, Google Maps optional)"
    ),
    docs_url=None,
    redoc_url=None,
    openapi_url=None,
    lifespan=lifespan,
)


class SecurityHeadersMiddleware:
    """Pure ASGI middleware: add :data:`SECURITY_HEADERS` to every HTTP response."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        async def send_with_headers(message: Message) -> None:
            if message["type"] == "http.response.start":
                headers = MutableHeaders(scope=message)
                for name, value in SECURITY_HEADERS.items():
                    headers.setdefault(name, value)
            await send(message)

        await self.app(scope, receive, send_with_headers)


# Starlette's GZipMiddleware skips image/png (and other compressed types) by content type.
app.add_middleware(GZipMiddleware, minimum_size=GZIP_MIN_BYTES, compresslevel=6)
app.add_middleware(SecurityHeadersMiddleware)

# Concurrency (M8a): ``_lock`` is a short mutex for the two dicts below and is never held during
# I/O. Loads are single-flight per key (``_field_locks`` / ``_latest_locks``), so one slow
# download no longer blocks tiles of other, already loaded fields.
_lock = threading.Lock()
_latest: dict[str, tuple[float, str]] = {}  # source name -> (monotonic time, discovered run id)
_fields: dict[tuple[str, str | None, str, int, str, str], xr.DataArray] = {}  # insertion order = LRU order
_field_locks = limits.KeyedLocks()
_latest_locks = limits.KeyedLocks()


@app.exception_handler(limits.UpstreamBusy)
def _upstream_busy(request: Request, exc: limits.UpstreamBusy) -> JSONResponse:
    """Upstream budget or download slots exhausted -> 503 with Retry-After (M8a)."""
    return JSONResponse(
        {"detail": f"upstream busy: {exc}; retry in {exc.retry_after} s"},
        status_code=503,
        headers={"Retry-After": str(exc.retry_after)},
    )


@app.exception_handler(limits.ClientLimited)
def _client_limited(request: Request, exc: limits.ClientLimited) -> JSONResponse:
    """A client exceeded its per-client rate limit -> 429 with Retry-After (M8b)."""
    return JSONResponse(
        {"detail": f"rate limit: {exc}; retry in {exc.retry_after} s"},
        status_code=429,
        headers={"Retry-After": str(exc.retry_after)},
    )


def client_id(request: Request) -> str:
    """Address used for per-client limits (``X-Forwarded-For`` only with ``WOGM_TRUST_PROXY``)."""
    peer = request.client.host if request.client else None
    return limits.client_ip(peer, request.headers.get("x-forwarded-for"))


def data_dir() -> Path:
    return gfs.DATA_DIR


def discover_latest_run(source: Source) -> str:
    """Latest upstream run of a source (network). Separated so tests can monkeypatch it."""
    return source.latest_run()


def get_source(name: str) -> Source:
    src = SOURCES.get(name)
    if src is None:
        raise HTTPException(404, f"unknown source {name!r}; known: {sorted(SOURCES)}")
    return src


def latest_run_info(source: Source) -> dict:
    """Latest run of a source and its forecast hours.

    Prefers the newest local manifest (written by ``python -m wogm.gfs fetch``)
    when it is younger than ``sources.MANIFEST_MAX_AGE``; otherwise asks
    upstream (cached for LATEST_TTL_S), and if that fails uses the newest cached run.
    """
    manifest = source.manifest_run(data_dir())
    if manifest is not None:
        return {"source": source.name, "run": manifest["run"], "fhrs": manifest["fhrs"], "from": "manifest"}
    cached = _latest.get(source.name)
    if cached and time.monotonic() - cached[0] < LATEST_TTL_S:
        return {"source": source.name, "run": cached[1], "fhrs": list(source.fhrs), "from": "discovery"}
    with _latest_locks.hold(source.name):  # concurrent misses share one discovery
        cached = _latest.get(source.name)
        now = time.monotonic()
        if cached and now - cached[0] < LATEST_TTL_S:
            rid, origin = cached[1], "discovery"
        else:
            try:
                rid, origin = discover_latest_run(source), "discovery"
                _latest[source.name] = (now, rid)
            except Exception as exc:  # network down, budget exhausted etc.
                local = source.local_runs(data_dir())
                if not local:
                    if isinstance(exc, limits.UpstreamBusy):
                        raise
                    raise HTTPException(503, f"cannot determine latest {source.title} run: {exc}") from exc
                log.warning("latest-run discovery failed (%s); using cached run %s", exc, local[0])
                rid, origin = local[0], "cache"
    return {"source": source.name, "run": rid, "fhrs": list(source.fhrs), "from": origin}


def latest_run_id(source: Source) -> str:
    return latest_run_info(source)["run"]


def load_field(layer: Layer, run: str, fhr: int, level: str | None = None) -> xr.DataArray:
    """Fetch (if needed) and open the GRIB field behind a layer. Monkeypatched in tests.

    ``level`` is a flight level such as ``"FL340"`` for layers with levels; surface layers get ``None``.
    """
    if layer.source == "dafs":
        if layer.product is None:
            raise ValueError(f"DAFS layer {layer.name} has no product")
        path = dafs.fetch_field(dafs.parse_run_id(run), layer.product, fhr, layer.var, level, data_dir())
        return dafs.open_field(path)
    path = gfs.fetch_field(gfs.parse_run_id(run), fhr, layer.var, layer.level, data_dir())
    return gfs.open_field(path)


@functools.cache
def transparent_png() -> bytes:
    """The fully transparent tile returned for tiles outside a regional product's domain."""
    return empty_png()


def layer_grid(layer: Layer) -> str | None:
    """Known projected grid of a layer (``wogm.grids.KNOWN_GRIDS`` id); None for global GFS."""
    if layer.source == "dafs" and layer.product is not None:
        return dafs.PRODUCTS[layer.product].get("grid")
    return None


def _cache_bytes() -> int:
    return sum(int(da.nbytes) for da in _fields.values())


def _cached_field(key: tuple) -> xr.DataArray | None:
    with _lock:
        da = _fields.get(key)
        if da is not None:
            _fields[key] = _fields.pop(key)  # mark as most recently used
        return da


def get_field(
    layer: Layer,
    run: str,
    fhr: int,
    level: str | None = None,
    on_load: Callable[[], None] | None = None,
) -> xr.DataArray:
    """In-memory field cache with single-flight loads per key.

    Lookups take the short ``_lock`` only. A miss takes the field's own lock (so concurrent
    requests for the same field wait for one load, other fields are not blocked) and one of the
    ``WOGM_MAX_CONCURRENT_DOWNLOADS`` download slots. Upstream requests made by the load are
    charged to the NOMADS / AWS budgets; ``limits.UpstreamBusy`` propagates (-> 503).

    ``on_load`` runs only in the request that actually loads the field, before the load (M8b: it
    charges the client's cold-tile bucket and may raise ``limits.ClientLimited`` -> 429).
    Requests that waited for another request's load are not charged.
    """
    key = (layer.source, layer.product, run, fhr, layer.var, level or layer.level)
    da = _cached_field(key)
    if da is not None:
        return da
    with _field_locks.hold(key):
        da = _cached_field(key)  # loaded by the request we waited for
        if da is not None:
            return da
        if on_load is not None:
            on_load()
        try:
            with limits.DOWNLOADS.slot():
                try:
                    da = load_field(layer, run, fhr, level)
                except FileNotFoundError:  # GRIB pruned between the cache check and the read
                    log.info("field %s vanished from the disk cache while loading; fetching again", key)
                    da = load_field(layer, run, fhr, level)
                pruner.note_new_file()
        except (HTTPException, limits.UpstreamBusy):
            raise
        except gfs.RunNotFound as exc:
            raise HTTPException(404, str(exc)) from exc
        except Exception as exc:
            raise HTTPException(502, f"could not load {layer.source.upper()} field: {exc}") from exc
        grid_id = layer_grid(layer)
        if grid_id and grids.is_projected(da) and not grids.matches_known_grid(da.attrs, grid_id):
            log.warning("%s field %s differs from the known %s grid constants", layer.name, key, grid_id)
        with _lock:
            _fields[key] = da
            # keep memory bounded by bytes (evict least recently used, keep at least the new field)
            while len(_fields) > 1 and _cache_bytes() > FIELD_CACHE_BYTES:
                _fields.pop(next(iter(_fields)))
        return da


@app.get("/api/layers")
def api_layers() -> list[dict]:
    return [layer.to_dict() for layer in LAYERS.values()]


@app.get("/api/layers/{name}/legend")
def api_layer_legend(name: str) -> dict:
    lyr = LAYERS.get(name)
    if lyr is None:
        raise HTTPException(404, f"unknown layer {name!r}")
    return legend(lyr)


@app.get("/api/runs/latest")
def api_runs_latest(source: str = "gfs") -> dict:
    return latest_run_info(get_source(source))


def _awc_call(request: Request, fn, *args) -> dict:
    limits.CLIENTS.api.take(client_id(request))  # M8b: per-client AWC proxy limit -> 429
    try:
        return fn(*args)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    except awc.AwcRateLimited as exc:
        raise HTTPException(503, f"AWC request budget exhausted, retry in a minute: {exc}") from exc
    except awc.AwcError as exc:
        raise HTTPException(502, str(exc)) from exc


@app.get("/api/pireps")
def api_pireps(
    request: Request,
    bbox: str | None = Query(
        None, description="minLat,minLon,maxLat,maxLon (AWC order); default CONUS 20,-130,55,-60"
    ),
    age: int = Query(awc.DEFAULT_AGE_H, description=f"hours back, 1-{awc.MAX_AGE_H}"),
    fl: str | None = Query(None, description="keep reports within ±2000 ft of this flight level, e.g. FL340"),
) -> dict:
    """Pilot reports (PIREP/AIREP) from the AWC Data API as GeoJSON points.

    Fetched as fixed time windows (concurrently): the open window is cached 5 min, closed
    windows (ended more than 10 min ago) 1 h.
    """
    try:
        box = awc.parse_bbox(bbox)
        level = awc.parse_fl(fl)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    return awc.filter_fl(_awc_call(request, awc.pireps, box, age), level)


@app.get("/api/advisories")
def api_advisories(
    request: Request,
    type: str = Query("sigmet", description="sigmet (US), isigmet (international) or gairmet (CONUS)"),
) -> dict:
    """SIGMET / international SIGMET / G-AIRMET polygons from the AWC Data API as GeoJSON (cached 5 min)."""
    return _awc_call(request, awc.advisories, type)


@app.get(
    "/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png",
    responses={200: {"content": {"image/png": {}}}, 400: {}, 404: {}},
    response_class=Response,
)
def tile(
    request: Request,
    layer: str,
    run: str,
    fhr: int,
    z: int,
    x: int,
    y: int,
    level: str | None = Query(None, description="Flight level such as FL340 (only for layers with levels)"),
) -> Response:
    client = client_id(request)
    limits.CLIENTS.tiles.take(client)  # M8b: every tile request counts (-> 429 over the limit)
    lyr = LAYERS.get(layer)
    if lyr is None:
        raise HTTPException(400, f"unknown layer {layer!r}")
    if run != "latest" and not re.fullmatch(r"\d{10}", run):
        raise HTTPException(400, "run must be 'latest' or YYYYMMDDHH")
    if not (0 <= z <= MAX_ZOOM) or not (0 <= x < (1 << z)) or not (0 <= y < (1 << z)):
        raise HTTPException(404, "tile out of range")
    if fhr not in lyr.fhrs:
        raise HTTPException(404, f"forecast hour {fhr} not available for {lyr.name}")
    if level is not None:
        if lyr.levels is None:
            raise HTTPException(400, f"layer {lyr.name!r} is a surface layer and takes no level")
        level = level.upper()
        if level not in lyr.levels:
            raise HTTPException(404, f"level {level!r} not available for {lyr.name}")
    elif lyr.levels is not None:
        level = lyr.default_level or lyr.levels[0]
    src = get_source(lyr.source)
    if run != "latest":
        try:
            src.validate_run(run)
        except ValueError as exc:
            raise HTTPException(400, str(exc)) from exc
    latest = latest_run_id(src)
    rid = latest if run == "latest" else run
    try:
        src.validate_run(rid)
        window = src.allowed_runs(latest)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    if rid not in window:  # M8a: never download runs outside the served window
        raise HTTPException(
            404,
            f"run {rid} outside the served window "
            f"({len(window)} newest {src.title} runs: {window[-1]}..{latest})",
        )

    level_dir = level or SURFACE_DIR
    tile_dir = data_dir() / "tiles" / lyr.cache_name() / rid / str(fhr) / level_dir
    tile_path = tile_dir / str(z) / str(x) / f"{y}.png"
    max_age = 600 if run == "latest" else 86400
    headers = {"Cache-Control": f"public, max-age={max_age}", "X-WOGM-Run": rid}
    try:
        return Response(tile_path.read_bytes(), media_type="image/png", headers=headers)
    except OSError:  # not cached yet, pruned a moment ago (M8b) or unreadable: render it
        pass
    if not grids.tile_intersects_grid(layer_grid(lyr), z, x, y):  # M8a: outside the domain, no download
        return Response(transparent_png(), media_type="image/png", headers=headers)

    def charge_cold() -> None:
        limits.CLIENTS.cold.take(client)

    png = render_tile(get_field(lyr, rid, fhr, level, on_load=charge_cold), lyr, z, x, y)
    _store_tile(tile_path, png)
    return Response(png, media_type="image/png", headers=headers)


def _store_tile(path: Path, png: bytes) -> None:
    """Write a rendered tile to the disk cache atomically; best effort (a failed write, e.g. a dir
    pruned concurrently, only costs a re-render later)."""
    tmp = path.with_suffix(f".{threading.get_ident()}.part")
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp.write_bytes(png)
        tmp.replace(path)
    except OSError as exc:
        log.warning("could not cache tile %s: %s", path, exc)
        try:
            tmp.unlink(missing_ok=True)
        except OSError:
            pass
        return
    pruner.note_new_file()


def _docs_enabled() -> None:
    if not config.settings.docs:
        raise HTTPException(404, "Not Found")


@app.get("/openapi.json", include_in_schema=False)
def openapi_json() -> JSONResponse:
    _docs_enabled()
    return JSONResponse(app.openapi())


@app.get("/docs", include_in_schema=False)
def swagger_docs() -> HTMLResponse:
    _docs_enabled()
    return get_swagger_ui_html(openapi_url="/openapi.json", title=f"{app.title} - Swagger UI")


@app.get("/redoc", include_in_schema=False)
def redoc_docs() -> HTMLResponse:
    _docs_enabled()
    return get_redoc_html(openapi_url="/openapi.json", title=f"{app.title} - ReDoc")


@app.get("/config.js", include_in_schema=False)
def config_js() -> Response:
    local = WEB_DIR / "config.local.js"
    if local.is_file():
        return FileResponse(local, media_type="text/javascript", headers={"Cache-Control": "no-store"})
    return Response(CONFIG_STUB, media_type="text/javascript", headers={"Cache-Control": "no-store"})


# Static front-end last so API routes win.
app.mount("/", StaticFiles(directory=WEB_DIR, html=True), name="web")
