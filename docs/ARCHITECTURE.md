# Architecture

State as of M1 + M1a (2026-12-09). One layer (`t2m`) and one forecast hour (f000)
are served. Items marked *planned* do not exist in the code yet.

## Data flow

```mermaid
flowchart LR
    subgraph NOAA
        AWS["AWS Open Data<br/>noaa-gfs-bdp-pds<br/>(.idx + GRIB2)"]
        NOMADS["NOMADS<br/>filter_gfs_0p25.pl<br/>(fallback)"]
    end
    subgraph wogm["wogm (Python 3.12)"]
        GFS["gfs.py<br/>latest_run · parse_idx · fetch_field · open_field"]
        GRIB[("data/gfs/&lt;run&gt;/<br/>TMP_2m_f000.grib2")]
        MEM["in-memory field cache<br/>(max 8 DataArrays)"]
        REND["render.py<br/>tile_lonlat → sample → colorize → PNG"]
        TILES[("data/tiles/&lt;layer&gt;/&lt;run&gt;/&lt;fhr&gt;/&lt;z&gt;/&lt;x&gt;/&lt;y&gt;.png")]
        APP["app.py (FastAPI)<br/>/api/* · /tiles/* · /config.js · static web/"]
    end
    subgraph Browser
        JS["web/main.js"]
        LEAF["Leaflet + OSM basemap<br/>(default)"]
        GOOG["Google Maps ImageMapType<br/>(optional, unverified)"]
    end
    AWS -- "HEAD idx (latest run)<br/>GET idx + Range GET" --> GFS
    NOMADS -- "GET subset" --> GFS
    GFS --> GRIB --> MEM --> REND --> TILES
    REND --> APP
    TILES --> APP
    APP -- "PNG tiles + JSON" --> JS
    JS --> LEAF
    JS --> GOOG
```

Steps for one tile request `GET /tiles/t2m/latest/0/2/1/1.png`:

1. **Validate.** An unknown layer gives 400, and so does a `run` that is not
   `latest` or `YYYYMMDDHH`. You get 404 when `z > 7`, `x`/`y` are outside
   `0..2^z-1`, or `fhr` is not in `FHRS` (currently `[0]`).
2. **Resolve run.** For `latest`, `gfs.latest_run()` sends a HEAD request for
   `gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.f000.idx` on AWS, stepping back
   6 h at a time (up to 8 cycles). The result is cached for 10 min. If the
   network is down, the newest run already in `data/gfs/` is used. If there is
   none, the response is 503.
3. **Tile cache.** If `data/tiles/...png` exists, it is returned as is.
4. **Field.** `fetch_field` downloads the `.idx`, finds the record
   (`TMP` / `2 m above ground`) and does a Range GET for that one GRIB2 message
   (about 0.9 MB). If that fails, it uses the NOMADS GRIB filter. The file is
   written atomically to `data/gfs/<run>/`. `open_field` reads it with
   xarray + cfgrib (no `.idx` sidecar files). A load failure gives 502.
5. **Render.** `tile_lonlat` computes the pixel-centre lon/lat of the 256×256
   tile (Web Mercator). `sample` interpolates bilinearly. It wraps periodically
   for global 0..360 grids, clips latitude to ±85.0511, and returns NaN outside
   regional grids. The layer `transform` converts K to °C. `colorize` applies
   the matplotlib colormap to `vmin..vmax`. Pixels are fully opaque, and NaN
   pixels are transparent.
6. **Respond.** The PNG is written to the tile cache and returned with
   `Cache-Control: max-age=600` (`latest`) or `86400` (explicit run) and an
   `X-WOGM-Run: <run>` header.

The browser displays the overlay at the layer's `alpha` (0.6). It is applied
once by the map library, not baked into the PNG.

## HTTP API

| Route | Returns |
|---|---|
| `GET /api/layers` | JSON list: `name`, `title`, `var`, `level`, `units`, `range`, `cmap`, `alpha` |
| `GET /api/runs/latest` | `{"run": "YYYYMMDDHH", "fhrs": [0]}` |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` | 256×256 RGBA PNG |
| `GET /config.js` | `web/config.local.js` if present, otherwise a stub (`no-store`) |
| `GET /docs`, `/openapi.json` | FastAPI's generated API docs |
| `GET /` and other paths | Static files from `web/` |

## Tile naming scheme

```
/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png
```

| Part | Meaning | Values today |
|---|---|---|
| `layer` | Key in `wogm.layers.LAYERS` | `t2m` |
| `run` | GFS cycle, `YYYYMMDDHH` (HH ∈ 00/06/12/18), or `latest` | any cycle on AWS |
| `fhr` | Forecast hour (integer, no padding) | `0` only (M3 plans 0–48 step 3) |
| `z/x/y` | **XYZ** (Google/OSM) addressing: y = 0 at the north edge | z 0–7 |

- **Vertical level** is not part of the URL. Each layer fixes its GRIB level
  (`t2m` → `2 m above ground`). M4 plans flight-level layers, either with a
  `?level=FL300` parameter or a path segment (not decided yet).
- The legacy system used **TMS** rows (y flipped: `2^z - 1 - y`) and file names
  like `<product>_tile_x_<x>_y_<y>_z_<z>.png`. The new scheme does not.
- The Google front-end wraps `x` across the antimeridian before building the
  URL. Leaflet wraps by default. In Leaflet mode the overlay is upscaled
  beyond z7 (`maxNativeZoom: 7`, basemap to z12). In Google mode the overlay
  `maxZoom` is 7.

On-disk layout (under `WOGM_DATA_DIR`, default `<repo>/data`):

```
data/gfs/<run>/<VAR>_<levelslug>_f<FFF>.grib2     e.g. data/gfs/2026120918/TMP_2m_f000.grib2
data/tiles/<layer>/<run>/<fhr>/<z>/<x>/<y>.png    e.g. data/tiles/t2m/2026120918/0/2/1/1.png
```

`latest` is resolved to a concrete run before caching, so tiles from different
runs never mix. Old runs are **not pruned** yet (planned in M8).

## Configuration

| Setting | Where | Default | Effect |
|---|---|---|---|
| `WOGM_DATA_DIR` | environment variable | `<repo>/data` | Root of GRIB and tile caches |
| `--host`, `--port` | `uvicorn` CLI | `127.0.0.1:8000` | Bind address |
| `MAP_PROVIDER` | `web/config.local.js` | `""` → Google if a key is set, else Leaflet | Basemap |
| `MAPS_API_KEY` | `web/config.local.js` | `""` | Google Maps key (Google mode only) |
| `MAP_ID` | `web/config.local.js` | `""` | Optional Google Map ID |
| `MAX_ZOOM = 7` | `wogm/app.py` constant | 7 | Highest zoom rendered |
| `FHRS = [0]` | `wogm/app.py` constant | `[0]` | Forecast hours served |
| `LATEST_TTL_S = 600` | `wogm/app.py` constant | 600 s | Latest-run discovery cache |
| `AWS_BASE`, `NOMADS_FILTER`, `USER_AGENT` | `wogm/gfs.py` constants | see [DATA_SOURCES](DATA_SOURCES.md) | Upstream endpoints |
| Layer definitions | `wogm/layers.py` `LAYERS` | `t2m` | Variable, level, units, range, colormap, opacity |

`.env` is git-ignored, but **no code reads it**. `.env.example` is planned for M8.

## Modules

| Module | Key functions |
|---|---|
| `wogm/gfs.py` | `latest_run`, `parse_idx`/`IdxEntry`, `find_entry`, `fetch_field`, `open_field`, `local_runs`, `field_path`, CLI `main` |
| `wogm/layers.py` | `Layer` dataclass, `LAYERS`, `get_layer`, `kelvin_to_celsius` |
| `wogm/render.py` | `tile_bounds`, `tile_lonlat`, `sample`, `colorize`, `encode_png`, `render_tile` |
| `wogm/app.py` | `latest_run_id`, `load_field`, `get_field`, routes above |
