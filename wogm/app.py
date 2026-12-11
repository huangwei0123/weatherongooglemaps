"""FastAPI app: layer metadata and legends, latest-run info, on-demand XYZ tiles, AWC PIREP and
SIGMET/G-AIRMET GeoJSON, static front-end.

Run with ``uv run uvicorn wogm.app:app --port 8000`` and open http://127.0.0.1:8000/.
"""

from __future__ import annotations

import logging
import re
import threading
import time
from pathlib import Path

import xarray as xr
from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import FileResponse, Response
from fastapi.staticfiles import StaticFiles

from wogm import awc, dafs, gfs
from wogm.layers import LAYERS, Layer, legend
from wogm.render import render_tile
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

app = FastAPI(
    title="wogm",
    version="0.1.0",
    description=(
        "Self-hosted aviation-weather map tiles from public NOAA data "
        "(XYZ PNG tiles; Leaflet/OSM by default, Google Maps optional)"
    ),
)

_lock = threading.Lock()
_latest: dict[str, tuple[float, str]] = {}  # source name -> (monotonic time, discovered run id)
_fields: dict[tuple[str, str | None, str, int, str, str], xr.DataArray] = {}  # insertion order = LRU order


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
    now = time.monotonic()
    cached = _latest.get(source.name)
    if cached and now - cached[0] < LATEST_TTL_S:
        rid, origin = cached[1], "discovery"
    else:
        try:
            rid, origin = discover_latest_run(source), "discovery"
            _latest[source.name] = (now, rid)
        except Exception as exc:  # network down etc.
            local = source.local_runs(data_dir())
            if not local:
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


def _cache_bytes() -> int:
    return sum(int(da.nbytes) for da in _fields.values())


def get_field(layer: Layer, run: str, fhr: int, level: str | None = None) -> xr.DataArray:
    key = (layer.source, layer.product, run, fhr, layer.var, level or layer.level)
    with _lock:
        if key in _fields:
            _fields[key] = _fields.pop(key)  # mark as most recently used
            return _fields[key]
        try:
            da = load_field(layer, run, fhr, level)
        except HTTPException:
            raise
        except gfs.RunNotFound as exc:
            raise HTTPException(404, str(exc)) from exc
        except Exception as exc:
            raise HTTPException(502, f"could not load {layer.source.upper()} field: {exc}") from exc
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


def _awc_call(fn, *args) -> dict:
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
    bbox: str | None = Query(
        None, description="minLat,minLon,maxLat,maxLon (AWC order); default CONUS 20,-130,55,-60"
    ),
    age: int = Query(awc.DEFAULT_AGE_H, description=f"hours back, 1-{awc.MAX_AGE_H}"),
    fl: str | None = Query(None, description="keep reports within ±2000 ft of this flight level, e.g. FL340"),
) -> dict:
    """Pilot reports (PIREP/AIREP) from the AWC Data API as GeoJSON points (cached 5 min)."""
    try:
        box = awc.parse_bbox(bbox)
        level = awc.parse_fl(fl)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    return awc.filter_fl(_awc_call(awc.pireps, box, age), level)


@app.get("/api/advisories")
def api_advisories(
    type: str = Query("sigmet", description="sigmet (US), isigmet (international) or gairmet (CONUS)"),
) -> dict:
    """SIGMET / international SIGMET / G-AIRMET polygons from the AWC Data API as GeoJSON (cached 5 min)."""
    return _awc_call(awc.advisories, type)


@app.get(
    "/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png",
    responses={200: {"content": {"image/png": {}}}, 400: {}, 404: {}},
    response_class=Response,
)
def tile(
    layer: str,
    run: str,
    fhr: int,
    z: int,
    x: int,
    y: int,
    level: str | None = Query(None, description="Flight level such as FL340 (only for layers with levels)"),
) -> Response:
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
    rid = latest_run_id(src) if run == "latest" else run
    try:
        src.validate_run(rid)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc

    level_dir = level or SURFACE_DIR
    tile_dir = data_dir() / "tiles" / lyr.cache_name() / rid / str(fhr) / level_dir
    cache = tile_dir / str(z) / str(x) / f"{y}.png"
    max_age = 600 if run == "latest" else 86400
    headers = {"Cache-Control": f"public, max-age={max_age}", "X-WOGM-Run": rid}
    if cache.exists():
        return Response(cache.read_bytes(), media_type="image/png", headers=headers)

    png = render_tile(get_field(lyr, rid, fhr, level), lyr, z, x, y)
    cache.parent.mkdir(parents=True, exist_ok=True)
    tmp = cache.with_suffix(f".{threading.get_ident()}.part")
    tmp.write_bytes(png)
    tmp.replace(cache)
    return Response(png, media_type="image/png", headers=headers)


@app.get("/config.js", include_in_schema=False)
def config_js() -> Response:
    local = WEB_DIR / "config.local.js"
    if local.is_file():
        return FileResponse(local, media_type="text/javascript", headers={"Cache-Control": "no-store"})
    return Response(CONFIG_STUB, media_type="text/javascript", headers={"Cache-Control": "no-store"})


# Static front-end last so API routes win.
app.mount("/", StaticFiles(directory=WEB_DIR, html=True), name="web")
