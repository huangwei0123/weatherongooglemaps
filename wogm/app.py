"""FastAPI app: layer metadata and legends, latest-run info, on-demand XYZ tiles, AWC PIREP and
SIGMET/G-AIRMET GeoJSON, static front-end.

Run with ``uv run uvicorn wogm.app:app --port 8000`` and open http://127.0.0.1:8000/.

Hardening (M8a/M8b): single-flight field loads and upstream budgets (503 + Retry-After), per-client
token buckets for tiles, cold tiles and the AWC endpoints (429 + Retry-After), a background disk
cache pruner (``wogm.cache``), gzip for text responses of 1000 bytes or more, ``nosniff`` and
``Referrer-Policy`` headers on every response, and ``WOGM_DOCS=0`` to hide the API docs.

Embedding (M6): ``GET /tilejson/{layer}.json`` (TileJSON 3.0.0 with absolute tile URLs for the
resolved run), opt-in CORS via ``WOGM_CORS_ORIGINS`` (GET/HEAD, no credentials, only on
``/tiles/``, ``/tilejson/`` and ``/api/``), ``WOGM_PUBLIC_URL`` as the base of absolute URLs, and
``Cache-Control`` on the JSON endpoints.

Fair sharing (M8c): every 503 carries ``Retry-After`` (the AWC guard's own wait, 60 s when the
latest run is unknown, otherwise a 30 s fallback added by :class:`SecurityHeadersMiddleware`), and
incomplete or stale AWC answers are not cached publicly for long (``no-store`` / ``max-age=60``).
"""

from __future__ import annotations

import functools
import logging
import math
import re
import threading
import time
from collections.abc import AsyncIterator, Callable
from contextlib import asynccontextmanager
from dataclasses import dataclass
from datetime import timedelta
from pathlib import Path

import xarray as xr
from fastapi import FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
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
# M8c: any 503 without its own Retry-After gets this one (so the header cannot regress).
RETRY_AFTER_FALLBACK_S = 30
RETRY_AFTER_LATEST_S = 60  # latest run unknown and nothing cached: discovery is retried after this
GZIP_MIN_BYTES = 1000  # JSON/JS/CSS/HTML at or above this size are gzipped; PNG tiles never are

# CORS (M6): only the embeddable API paths, read-only methods, and the headers an embedder needs.
CORS_PATH_PREFIXES = ("/tiles/", "/tilejson/", "/api/")
CORS_METHODS = ("GET", "HEAD")
CORS_EXPOSE_HEADERS = ("X-WOGM-Run", "Retry-After")
CORS_MAX_AGE_S = 600
# Cache-Control (M6): AWC proxies follow the 5-min upstream cache; layer metadata changes only
# with a deploy; a "latest" TileJSON names a concrete run, which stays inside the run window
# (6 DAFS / 4 GFS runs) far longer than 5 min.
CACHE_AWC = "public, max-age=300"
CACHE_AWC_STALE = "public, max-age=60"  # M8c: served from a stale copy while AWC failed
CACHE_AWC_INCOMPLETE = "no-store"  # M8c: some PIREP windows missing; never cache publicly
CACHE_METADATA = "public, max-age=3600"
CACHE_TILEJSON_LATEST = "public, max-age=300"
CACHE_TILEJSON_RUN = "public, max-age=3600"
TILEJSON_VERSION = "3.0.0"
NOT_OPERATIONAL = "Not for operational use."
# Host header check when WOGM_PUBLIC_URL is unset: a DNS name, IPv4 or [IPv6], optional port.
_HOST_HEADER_RE = re.compile(r"(\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9.-]+)(?::(\d{1,5}))?")


def _latest_runs() -> dict[str, str]:
    """Latest run per source as discovered by this process (hint for the cache pruner)."""
    with _lock:
        return {name: run for name, (_t, run) in _latest.items()}


# Disk-cache pruning in a background thread (M8b): at startup, then every 10 min or 500 new files.
pruner = cache.Pruner(data_dir=lambda: data_dir(), latest=lambda: _latest_runs())


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    for line in config.describe(config.settings):  # M6: effective embedding config
        log.info("%s", line)
    for line in config.budget_warnings(config.settings):  # M8c: per-client vs shared budgets
        log.warning("%s", line)
    if config.settings.cors_origins == ("*",):
        log.warning("WOGM_CORS_ORIGINS='*': any website can embed this server's tiles and API")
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
    """Pure ASGI middleware: add :data:`SECURITY_HEADERS` to every HTTP response, and
    ``Retry-After: RETRY_AFTER_FALLBACK_S`` to any 503 that lacks one (M8c)."""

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
                if message["status"] == 503:
                    headers.setdefault("Retry-After", str(RETRY_AFTER_FALLBACK_S))
            await send(message)

        await self.app(scope, receive, send_with_headers)


class OptInCORSMiddleware:
    """CORS only when ``WOGM_CORS_ORIGINS`` is set (M6, user decision 4: off by default).

    Settings are read per request (like ``WOGM_DOCS``), so tests and operators toggle them
    without rebuilding the app. Requests outside :data:`CORS_PATH_PREFIXES` (the front-end,
    docs, config.js) never get CORS headers. The actual work is done by Starlette's
    ``CORSMiddleware`` with GET/HEAD, no credentials and only the safelisted request headers;
    ``*`` is therefore never combined with credentials.
    """

    def __init__(self, app: ASGIApp) -> None:
        self.app = app
        self._by_origins: dict[tuple[str, ...], CORSMiddleware] = {}

    def _cors(self, origins: tuple[str, ...]) -> CORSMiddleware:
        mw = self._by_origins.get(origins)
        if mw is None:
            mw = CORSMiddleware(
                self.app,
                allow_origins=origins,
                allow_methods=CORS_METHODS,
                allow_headers=(),
                allow_credentials=False,
                expose_headers=CORS_EXPOSE_HEADERS,
                max_age=CORS_MAX_AGE_S,
            )
            self._by_origins = {origins: mw}  # one config at a time
        return mw

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        origins = config.settings.cors_origins
        if scope["type"] != "http" or not origins or not scope["path"].startswith(CORS_PATH_PREFIXES):
            await self.app(scope, receive, send)
            return
        await self._cors(origins)(scope, receive, send)


# Starlette's GZipMiddleware skips image/png (and other compressed types) by content type.
app.add_middleware(GZipMiddleware, minimum_size=GZIP_MIN_BYTES, compresslevel=6)
app.add_middleware(SecurityHeadersMiddleware)
# Outermost, so 429/503/404 responses carry CORS headers too (embedders can read Retry-After).
app.add_middleware(OptInCORSMiddleware)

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
                    raise HTTPException(
                        503,
                        f"cannot determine latest {source.title} run: {exc}",
                        headers={"Retry-After": str(RETRY_AFTER_LATEST_S)},
                    ) from exc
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
def api_layers(response: Response) -> list[dict]:
    response.headers["Cache-Control"] = CACHE_METADATA
    return [layer.to_dict() for layer in LAYERS.values()]


@app.get("/api/layers/{name}/legend")
def api_layer_legend(name: str, response: Response) -> dict:
    lyr = LAYERS.get(name)
    if lyr is None:
        raise HTTPException(404, f"unknown layer {name!r}")
    response.headers["Cache-Control"] = CACHE_METADATA
    return legend(lyr)


@app.get("/api/runs/latest")
def api_runs_latest(source: str = "gfs") -> dict:
    return latest_run_info(get_source(source))


def awc_cache_control(fc: dict) -> str:
    """``Cache-Control`` for an AWC GeoJSON answer (M8c): incomplete -> no-store, stale -> 60 s."""
    meta = fc.get("metadata", {})
    if meta.get("incomplete"):
        return CACHE_AWC_INCOMPLETE
    if meta.get("stale"):
        return CACHE_AWC_STALE
    return CACHE_AWC


def _awc_call(request: Request, fn, *args) -> dict:
    limits.CLIENTS.api.take(client_id(request))  # M8b: per-client AWC proxy limit -> 429
    try:
        return fn(*args)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    except awc.AwcRateLimited as exc:
        raise HTTPException(
            503,
            f"AWC request budget exhausted: {exc}; retry in {exc.retry_after} s",
            headers={"Retry-After": str(exc.retry_after)},
        ) from exc
    except awc.AwcError as exc:
        raise HTTPException(502, str(exc)) from exc


@app.get("/api/pireps")
def api_pireps(
    request: Request,
    response: Response,
    bbox: str | None = Query(
        None, description="minLat,minLon,maxLat,maxLon (AWC order); default CONUS 20,-130,55,-60"
    ),
    age: int = Query(awc.DEFAULT_AGE_H, description=f"hours back, 1-{awc.MAX_AGE_H}"),
    fl: str | None = Query(None, description="keep reports within ±2000 ft of this flight level, e.g. FL340"),
) -> dict:
    """Pilot reports (PIREP/AIREP) from the AWC Data API as GeoJSON points.

    Upstream, PIREPs are always fetched for the fixed CONUS region as fixed time windows
    (concurrently): the open window is cached 5 min, closed windows (ended more than 10 min ago)
    1 h. ``bbox`` filters them locally; ``metadata.clipped`` is true when it extends outside CONUS.
    """
    try:
        box = awc.parse_bbox(bbox)
        level = awc.parse_fl(fl)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    out = awc.filter_fl(_awc_call(request, awc.pireps, box, age), level)
    response.headers["Cache-Control"] = awc_cache_control(out)
    return out


@app.get("/api/advisories")
def api_advisories(
    request: Request,
    response: Response,
    type: str = Query("sigmet", description="sigmet (US), isigmet (international) or gairmet (CONUS)"),
) -> dict:
    """SIGMET / international SIGMET / G-AIRMET polygons from the AWC Data API as GeoJSON (cached 5 min)."""
    out = _awc_call(request, awc.advisories, type)
    response.headers["Cache-Control"] = awc_cache_control(out)
    return out


@dataclass(frozen=True)
class TileTarget:
    """A validated layer/run/fhr/level combination (shared by /tiles and /tilejson)."""

    layer: Layer
    source: Source
    run: str  # resolved 10-digit run id
    fhr: int
    level: str | None  # None for surface layers
    latest: bool  # requested as "latest"


def _check_layer_run(layer: str, run: str, unknown_layer_status: int) -> Layer:
    lyr = LAYERS.get(layer)
    if lyr is None:
        raise HTTPException(unknown_layer_status, f"unknown layer {layer!r}")
    if run != "latest" and not re.fullmatch(r"\d{10}", run):
        raise HTTPException(400, "run must be 'latest' or YYYYMMDDHH")
    return lyr


def resolve_target(lyr: Layer, run: str, fhr: int, level: str | None) -> TileTarget:
    """Validate fhr/level, resolve ``latest`` and enforce the M8a run window (400/404 otherwise)."""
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
    return TileTarget(lyr, src, rid, fhr, level, run == "latest")


def public_base_url(request: Request) -> str:
    """Base for absolute URLs in API documents, without a trailing slash.

    ``WOGM_PUBLIC_URL`` wins when set (the Host header is then never used). Otherwise the
    request's scheme, Host header and root path, with the Host header checked to be a plain
    host name / IP and port (400 otherwise), so no odd header ends up in a URL.
    """
    if config.settings.public_url:
        return config.settings.public_url
    host = request.headers.get("host", "")
    m = _HOST_HEADER_RE.fullmatch(host)
    if m is None or (m.group(2) is not None and not (0 < int(m.group(2)) <= 65535)):
        raise HTTPException(400, "invalid Host header (set WOGM_PUBLIC_URL to fix the public base URL)")
    name = m.group(1)
    if not name.startswith("[") and not config.valid_host(name):
        raise HTTPException(400, "invalid Host header (set WOGM_PUBLIC_URL to fix the public base URL)")
    scheme = request.url.scheme if request.url.scheme in ("http", "https") else "http"
    root = str(request.scope.get("root_path", "")).rstrip("/")
    if root and not re.fullmatch(r"(/[A-Za-z0-9._~-]+)+", root):
        root = ""
    return f"{scheme}://{host.lower()}{root}"


def layer_bounds(lyr: Layer) -> list[float]:
    """TileJSON ``bounds`` [west, south, east, north]: the envelope of a projected grid's outer
    ring (rounded outwards to 1e-4 deg) or the Web Mercator world for global layers. TileJSON
    3.0.0 bounds must not wrap the antimeridian; a grid that crosses it gets the full lon range."""
    world = [-180.0, -85.0511, 180.0, 85.0511]
    grid_id = layer_grid(lyr)
    if grid_id is None:
        return world
    lon, lat = grids.grid_border_lonlat(grid_id)
    west, east = float(lon.min()), float(lon.max())
    if east - west > 180.0:  # ring crosses the antimeridian (e.g. Alaska)
        west, east = -180.0, 180.0

    def down(v: float) -> float:
        return math.floor(v * 1e4) / 1e4

    def up(v: float) -> float:
        return math.ceil(v * 1e4) / 1e4

    return [
        max(-180.0, down(west)),
        max(-85.0511, down(float(lat.min()))),
        min(180.0, up(east)),
        min(85.0511, up(float(lat.max()))),
    ]


def tilejson_doc(t: TileTarget, base: str) -> dict:
    """TileJSON 3.0.0 document (https://github.com/mapbox/tilejson-spec/tree/master/3.0.0)."""
    lyr = t.layer
    valid = (t.source.validate_run(t.run) + timedelta(hours=t.fhr)).strftime("%Y-%m-%dT%H:%MZ")
    query = f"?level={t.level}" if t.level else ""
    tiles = f"{base}/tiles/{lyr.name}/{t.run}/{t.fhr}/{{z}}/{{x}}/{{y}}.png{query}"
    at = f" at {t.level}" if t.level else ""
    bounds = layer_bounds(lyr)
    doc: dict = {
        "tilejson": TILEJSON_VERSION,
        "name": f"{lyr.title}{at}, +{t.fhr} h",
        "description": (
            f"{lyr.title}{at} ({lyr.units}), {t.source.title} run {t.run} +{t.fhr} h, "
            f"valid {valid}. {NOT_OPERATIONAL}"
        ),
        "attribution": f"{lyr.attribution} via wogm. {NOT_OPERATIONAL}",
        "tiles": [tiles],
        "minzoom": 0,
        "maxzoom": MAX_ZOOM,
        "bounds": bounds,
        "scheme": "xyz",
        "format": "png",
        "wogm:layer": lyr.name,
        "wogm:run": t.run,
        "wogm:fhr": t.fhr,
        "wogm:level": t.level,
        "wogm:valid": valid,
        "wogm:units": lyr.units,
        "wogm:legend": f"{base}/api/layers/{lyr.name}/legend",
    }
    if bounds[2] - bounds[0] < 360.0:  # regional: centre of the domain at zoom 3
        doc["center"] = [round((bounds[0] + bounds[2]) / 2, 4), round((bounds[1] + bounds[3]) / 2, 4), 3]
    return doc


@app.get("/tilejson/{layer}.json")
def tilejson(
    request: Request,
    layer: str,
    response: Response,
    level: str | None = Query(None, description="Flight level such as FL340 (default: the layer's default)"),
    fhr: int | None = Query(None, description="Forecast hour (default: the layer's first)"),
    run: str = Query("latest", description="'latest' or YYYYMMDDHH inside the served window"),
) -> dict:
    """TileJSON 3.0.0 for one layer/level/forecast hour; ``tiles`` names the resolved run, so all
    tiles of a map come from one run even when a newer one appears meanwhile."""
    limits.CLIENTS.tiles.take(client_id(request))  # same per-client bucket as /tiles (M8b)
    lyr = _check_layer_run(layer, run, unknown_layer_status=404)
    target = resolve_target(lyr, run, lyr.fhrs[0] if fhr is None else fhr, level)
    doc = tilejson_doc(target, public_base_url(request))
    response.headers["Cache-Control"] = CACHE_TILEJSON_LATEST if target.latest else CACHE_TILEJSON_RUN
    response.headers["X-WOGM-Run"] = target.run
    return doc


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
    lyr = _check_layer_run(layer, run, unknown_layer_status=400)
    if not (0 <= z <= MAX_ZOOM) or not (0 <= x < (1 << z)) or not (0 <= y < (1 << z)):
        raise HTTPException(404, "tile out of range")
    target = resolve_target(lyr, run, fhr, level)
    rid, level = target.run, target.level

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
