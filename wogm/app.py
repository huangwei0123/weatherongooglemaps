"""FastAPI app: layer metadata, latest-run info, on-demand XYZ tiles, static front-end.

Run with ``uv run uvicorn wogm.app:app --port 8000`` and open http://127.0.0.1:8000/.
"""

from __future__ import annotations

import logging
import re
import threading
import time
from pathlib import Path

import xarray as xr
from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse, Response
from fastapi.staticfiles import StaticFiles

from wogm import gfs
from wogm.layers import LAYERS, Layer
from wogm.render import render_tile

log = logging.getLogger("wogm")

WEB_DIR = gfs.REPO_ROOT / "web"
MAX_ZOOM = 7
FHRS = [0]  # M1: analysis only; the slider (M3) extends this
LATEST_TTL_S = 600.0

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
_latest: tuple[float, str] | None = None
_fields: dict[tuple[str, int, str, str], xr.DataArray] = {}


def data_dir() -> Path:
    return gfs.DATA_DIR


def discover_latest_run() -> str:
    """Latest GFS cycle on AWS (network). Separated so tests can monkeypatch it."""
    return gfs.run_id(gfs.latest_run())


def latest_run_id() -> str:
    """Latest run id, cached for LATEST_TTL_S; falls back to the newest cached run offline."""
    global _latest
    now = time.monotonic()
    if _latest and now - _latest[0] < LATEST_TTL_S:
        return _latest[1]
    try:
        rid = discover_latest_run()
    except Exception as exc:  # network down etc.
        local = gfs.local_runs(data_dir())
        if not local:
            raise HTTPException(503, f"cannot determine latest GFS run: {exc}") from exc
        log.warning("latest-run discovery failed (%s); using cached run %s", exc, local[0])
        rid = local[0]
    _latest = (now, rid)
    return rid


def load_field(layer: Layer, run: str, fhr: int) -> xr.DataArray:
    """Fetch (if needed) and open the GRIB field behind a layer. Monkeypatched in tests."""
    path = gfs.fetch_field(gfs.parse_run_id(run), fhr, layer.var, layer.level, data_dir())
    return gfs.open_field(path)


def get_field(layer: Layer, run: str, fhr: int) -> xr.DataArray:
    key = (run, fhr, layer.var, layer.level)
    with _lock:
        if key not in _fields:
            try:
                _fields[key] = load_field(layer, run, fhr)
            except HTTPException:
                raise
            except gfs.RunNotFound as exc:
                raise HTTPException(404, str(exc)) from exc
            except Exception as exc:
                raise HTTPException(502, f"could not load GFS field: {exc}") from exc
            # keep memory bounded: a 0.25 deg global field is ~8 MB as float64
            while len(_fields) > 8:
                _fields.pop(next(iter(_fields)))
        return _fields[key]


@app.get("/api/layers")
def api_layers() -> list[dict]:
    return [layer.to_dict() for layer in LAYERS.values()]


@app.get("/api/runs/latest")
def api_runs_latest() -> dict:
    return {"run": latest_run_id(), "fhrs": FHRS}


@app.get(
    "/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png",
    responses={200: {"content": {"image/png": {}}}, 400: {}, 404: {}},
    response_class=Response,
)
def tile(layer: str, run: str, fhr: int, z: int, x: int, y: int) -> Response:
    lyr = LAYERS.get(layer)
    if lyr is None:
        raise HTTPException(400, f"unknown layer {layer!r}")
    if run != "latest" and not re.fullmatch(r"\d{10}", run):
        raise HTTPException(400, "run must be 'latest' or YYYYMMDDHH")
    if not (0 <= z <= MAX_ZOOM) or not (0 <= x < (1 << z)) or not (0 <= y < (1 << z)):
        raise HTTPException(404, "tile out of range")
    if fhr not in FHRS:
        raise HTTPException(404, f"forecast hour {fhr} not available")
    rid = latest_run_id() if run == "latest" else run
    try:
        gfs.parse_run_id(rid)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc

    cache = data_dir() / "tiles" / lyr.name / rid / str(fhr) / str(z) / str(x) / f"{y}.png"
    max_age = 600 if run == "latest" else 86400
    headers = {"Cache-Control": f"public, max-age={max_age}", "X-WOGM-Run": rid}
    if cache.exists():
        return Response(cache.read_bytes(), media_type="image/png", headers=headers)

    png = render_tile(get_field(lyr, rid, fhr), lyr, z, x, y)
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
