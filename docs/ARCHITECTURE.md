# Architecture

State as of M4a (commit `0cbf84e`, 2026-12-10). Two data sources (GFS, DAFS),
four layers. Items marked *planned* do not exist in the code yet.

## Data flow

```mermaid
flowchart LR
    subgraph NOAA
        AWS["AWS Open Data<br/>noaa-gfs-bdp-pds<br/>(GFS .idx + GRIB2)"]
        FILT["NOMADS<br/>filter_gfs_0p25.pl<br/>(GFS fallback)"]
        DAFS["NOMADS DAFS<br/>dafs.YYYYMMDD/<br/>(GTG / IFI .idx + GRIB2)"]
    end
    subgraph wogm["wogm (Python 3.12)"]
        SRC["sources.py<br/>run rules · latest-run discovery"]
        GFS["gfs.py<br/>fetch_field · open_field (cfgrib)"]
        DF["dafs.py<br/>find_level · fetch_field · open_field (eccodes)"]
        GRIB[("data/gfs/&lt;run&gt;/*.grib2<br/>data/dafs/&lt;run&gt;/*.grib2")]
        MEM["in-memory field cache<br/>(LRU, 200 MB)"]
        GRD["grids.py<br/>sample_latlon | sample_projected (pyproj)"]
        REND["render.py<br/>tile_lonlat → sample → transform → colorize → PNG"]
        TILES[("data/tiles/&lt;layer&gt;/&lt;run&gt;/&lt;fhr&gt;/&lt;level|sfc&gt;/&lt;z&gt;/&lt;x&gt;/&lt;y&gt;.png")]
        APP["app.py (FastAPI)<br/>/api/* · /tiles/* · /config.js · static web/"]
    end
    subgraph Browser
        JS["web/main.js<br/>layer · level · fhr · opacity · legend"]
        LEAF["Leaflet + OSM<br/>(default)"]
        GOOG["Google Maps ImageMapType<br/>(optional, UNVERIFIED)"]
    end
    AWS -- "HEAD idx · GET idx + Range GET" --> GFS
    FILT -- "GET subset" --> GFS
    DAFS -- "HEAD idx · GET idx + Range GET" --> DF
    SRC --> APP
    GFS --> GRIB
    DF --> GRIB
    GRIB --> MEM --> GRD --> REND --> TILES
    REND --> APP
    TILES --> APP
    APP -- "PNG tiles + JSON" --> JS
    JS --> LEAF
    JS --> GOOG
```

### One tile request

`GET /tiles/gtg_edr/latest/1/4/3/5.png?level=FL340`

1. **Validate** (`app.tile`). Unknown layer → 400. A `run` that is neither
   `latest` nor `YYYYMMDDHH` → 400. `z > 7` or `x`/`y` outside `0..2^z-1` → 404.
   `fhr` not in `layer.fhrs` → 404 (for example IFI f000).
   `?level=` on a surface layer → 400. A level not in `layer.levels` → 404 (case-insensitive).
   A level layer without `?level=` uses its `default_level`.
2. **Resolve the run** through the layer's source (`sources.SOURCES[layer.source]`):
   - GFS: the newest `data/gfs/<run>/manifest.json` younger than 48 h, else
     discovery (HEAD of the AWS f000 idx, stepping back 6 h, up to 8 cycles).
   - DAFS: discovery only (`dafs.latest_complete_run`), the newest hourly cycle whose
     GTG f018 **and** IFI f018 idx exist on NOMADS (up to 8 h back).
   - Discovery is cached per source for 10 min (`LATEST_TTL_S`). If it fails, the
     newest run in the local cache is used. If there is none → 503.
   - The run is checked against the source's cycle (GFS every 6 h, DAFS every hour) → 400 otherwise.
3. **Tile cache.** If the PNG exists on disk, it is returned.
4. **Field** (`get_field` → `load_field`). The in-memory cache key is
   `(source, product, run, fhr, var, level)`.
   - GFS: `gfs.fetch_field` → AWS idx + Range GET of one record, NOMADS filter
     fallback; `gfs.open_field` reads it with cfgrib → `(latitude, longitude)`.
   - DAFS: `dafs.fetch_field` → NOMADS idx; `find_level` picks the record whose
     height is within 1 m of `FL × 100 × 0.3048` m; one Range GET (refuses a full-file
     200 response, checks `GRIB` … `7777`). `dafs.open_field` reads it with
     eccodes into a float32 `(y, x)` array with `GRIB_*` grid attrs and
     `wogm_grid="projected"`. It rejects anything other than a sphere (shapeOfTheEarth 6) or other scanning modes.
   - `RunNotFound` (missing upstream) → 404. Other load errors → 502.
   - The cache evicts least-recently-used fields above 200 MB (`FIELD_CACHE_BYTES`).
     The lock is held during a download, so one slow fetch blocks other uncached loads.
5. **Render** (`render.render_tile`). `tile_lonlat` gives the 256×256 pixel-centre lon/lat
   (Web Mercator). `grids.sample` dispatches on the DataArray:
   - **lat/lon** (GFS): bilinear, periodic in longitude, latitude clipped to ±85.0511.
   - **projected** (DAFS): a pyproj `lcc` (CONUS) or `stere` (AK) projection is
     built from the GRIB keys on a sphere R = 6371229 m (cached per thread).
     lon/lat → x/y → fractional indices `fi = (x − x0)/Dx`, `fj = (y − y0)/Dy`,
     where (x0, y0) is the projected first grid point. Then bilinear (or nearest for
     `resample="nearest"`). NaN outside `[0, N−1]`.
   - `layer.transform` (K → °C, fraction → %), then `colorize`: continuous colormap
     or flat bin colours. NaN, values below the first bin or `transparent_below`,
     and values above `valid_max` are transparent. Visible pixels are fully opaque.
     The map library applies the layer opacity.
6. **Respond.** The PNG is written atomically to the tile cache. Headers:
   `Cache-Control: public, max-age=600` (`latest`) or `86400` (explicit run),
   `X-WOGM-Run: <run>`. Tiles outside a regional grid render as all-transparent 200
   PNGs and are cached the same way. The field is still loaded once; there is no bounding-box short-cut.

## HTTP API

| Route | Returns |
|---|---|
| `GET /api/layers` | List of layers: `name`, `title`, `source`, `product`, `var`, `level`, `levels`, `default_level`, `fhrs`, `units`, `range`, `cmap`, `alpha`, `legend`, `attribution` |
| `GET /api/layers/{name}/legend` | `{name, title, units, type: "continuous"\|"bins", stops: [{value, color, label?}], transparent_below?}`. 404 for an unknown layer |
| `GET /api/runs/latest?source=gfs\|dafs` | `{source, run, fhrs, from: "manifest"\|"discovery"\|"cache"}`. Default source `gfs`, 404 for an unknown source |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png[?level=FLnnn]` | 256×256 RGBA PNG |
| `GET /config.js` | `web/config.local.js` if present, otherwise a stub (`no-store`) |
| `GET /docs`, `/openapi.json` | FastAPI's generated API docs |
| `GET /` and other paths | Static files from `web/` |

## Layers

| Layer | Source / product | Record | Levels (default) | fhrs | Display |
|---|---|---|---|---|---|
| `t2m` | GFS 0.25° | `TMP` / `2 m above ground` | surface | 0–48 step 3 | −40…40 °C, `RdYlBu_r`, opacity 0.6 |
| `gtg_edr` | DAFS `gtg` | `EDPARM` | FL010–FL450 step 10 (FL340) | 0–18 | bins ≥0.15 light, ≥0.20 moderate, ≥0.44 severe, ≥0.79 extreme; opacity 0.7 |
| `ifi_prob` | DAFS `ifi` | `ICPRB` (0–1 → %) | FL010–FL300 step 10 (FL100) | 1–18 | 0–100 %, `YlGnBu`, < 5 % transparent; opacity 0.7 |
| `ifi_sev` | DAFS `ifi` | `parmcat=19 parm=37` (`ICESEV`) | FL010–FL300 step 10 (FL100) | 1–18 | codes 1–4 trace/light/moderate/severe, nearest-neighbour; 0 and > 4 transparent |

## Tile naming scheme

```
/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png?level=FL340
```

| Part | Meaning | Values |
|---|---|---|
| `layer` | Key in `wogm.layers.LAYERS` | `t2m`, `gtg_edr`, `ifi_prob`, `ifi_sev` |
| `run` | Cycle `YYYYMMDDHH` or `latest` | GFS: HH ∈ 00/06/12/18. DAFS: any hour, within NOMADS retention (~2 days) |
| `fhr` | Forecast hour, integer without padding | per layer, see above |
| `z/x/y` | **XYZ** (Google/OSM) addressing, y = 0 at the north edge | z 0–7 |
| `level` | Query parameter, flight level `FLnnn` | only for layers with `levels`; omitted → `default_level` |

- The front-end requests tiles with the explicit run id from `/api/runs/latest`
  (one run per page load per source). `latest` URLs still work.
- The legacy system used **TMS** rows (y flipped: `2^z - 1 - y`) and file names
  like `<product>_tile_x_<x>_y_<y>_z_<z>.png`. The new scheme does not.
- Leaflet upscales the overlay beyond z7 (`maxNativeZoom: 7`; basemap to z12). The Google
  front-end wraps `x` across the antimeridian and hides the overlay above z7.

### Caches

All under `WOGM_DATA_DIR` (default `<repo>/data`, git-ignored):

```
data/gfs/<run>/<VAR>_<levelslug>_f<FFF>.grib2          e.g. data/gfs/2026121012/TMP_2m_f024.grib2
data/gfs/<run>/manifest.json                           {run, fhrs, fields}, written by the GFS CLI
data/dafs/<run>/<product>_<VAR>_FL<nnn>_f<FFF>.grib2   e.g. data/dafs/2026121018/gtg_EDPARM_FL340_f001.grib2
data/tiles/<layer>/<run>/<fhr>/<level|sfc>/<z>/<x>/<y>.png
```

`latest` is resolved to a concrete run before caching, so runs never mix. Nothing is
pruned yet (M8). Cached tiles of an expired DAFS run are still served from disk.
Tiles rendered before M3 (no level segment) are orphaned and can be deleted.
Tiles are not invalidated when a layer's colours change, so clear `data/tiles/<layer>/` in that case.

## Configuration

| Setting | Where | Default | Effect |
|---|---|---|---|
| `WOGM_DATA_DIR` | environment variable | `<repo>/data` | Root of GRIB and tile caches |
| `--host`, `--port` | `uvicorn` CLI | `127.0.0.1:8000` | Bind address |
| `MAP_PROVIDER` | `web/config.local.js` | `""` → Google if a key is set, else Leaflet | Basemap |
| `MAPS_API_KEY` | `web/config.local.js` | `""` | Google Maps key (Google mode only) |
| `MAP_ID` | `web/config.local.js` | `""` | Optional Google Map ID |
| `MAX_ZOOM = 7` | `wogm/app.py` (and `web/main.js`) | 7 | Highest zoom rendered |
| `LATEST_TTL_S = 600` | `wogm/app.py` | 600 s | Latest-run discovery cache per source |
| `FIELD_CACHE_BYTES` | `wogm/app.py` | 200 MiB | In-memory field cache bound |
| `MANIFEST_MAX_AGE` | `wogm/sources.py` | 48 h | GFS manifests older than this are ignored |
| `GFS_FHRS`, `DAFS_GTG_FHRS`, `DAFS_IFI_FHRS` | `wogm/sources.py` | 0–48:3, 0–18, 1–18 | Forecast hours |
| `AWS_BASE`, `NOMADS_FILTER`, `USER_AGENT` | `wogm/gfs.py` | see [DATA_SOURCES](DATA_SOURCES.md) | GFS endpoints |
| `NOMADS_BASE`, `PRODUCTS`, `VAR_ALIASES`, `USER_AGENT` | `wogm/dafs.py` | see [DATA_SOURCES](DATA_SOURCES.md) | DAFS endpoints, products, idx names |
| Layer definitions | `wogm/layers.py` `LAYERS` | 4 layers | Source, record, levels, fhrs, colours, legend, opacity, attribution |

`.env` is git-ignored, but **no code reads it**. `.env.example` is planned for M8.
The OSM basemap URL is hard-coded in `web/main.js` (configurable basemap planned for M8).

## Modules

| Module | Key functions |
|---|---|
| `wogm/gfs.py` | `latest_run`, `parse_idx`/`IdxEntry`, `find_entry`, `fetch_field`, `open_field`, `RunNotFound`, `parse_fhrs`, manifest helpers, `local_runs`, CLI `main` |
| `wogm/dafs.py` | `PRODUCTS`, `VAR_ALIASES`, `grib_url`/`idx_url`, `latest_run`, `latest_complete_run`, `fl_to_level_m`, `find_level`, `find_column`, `fetch_field`, `open_field`, `local_runs`, CLI `main` |
| `wogm/sources.py` | `Source` (`validate_run`, `latest_run`, `manifest_run`, `local_runs`), `SOURCES` (`gfs`, `dafs`) |
| `wogm/grids.py` | `bilinear`, `nearest`, `sample_latlon`, `ProjectedGrid`, `projected_grid`, `projected_sampler`, `sample_projected`, `sample` |
| `wogm/layers.py` | `Layer`, `LAYERS`, `legend`, `flight_levels`, transforms |
| `wogm/render.py` | `tile_bounds`, `tile_lonlat`, `colorize`, `encode_png`, `empty_png` (unused by the app), `render_tile` |
| `wogm/app.py` | `latest_run_info`, `load_field`, `get_field`, routes above |

## Front-end

`web/main.js` is a plain ES module. It loads `/api/layers`, builds the layer and level
selectors and the forecast slider from each layer's metadata, and fetches
`/api/runs/latest?source=<layer.source>` once per source. It keeps
`?layer=&fhr=&level=` in the URL (`history.replaceState`). When the layer changes it keeps the
nearest forecast hour and the level if the new layer has it. Map adapters:

- **Leaflet** (default): Leaflet 1.9.4 from unpkg with SRI, OSM basemap, the weather
  attribution follows the layer's source, `keyboard: false` so the arrow keys step the forecast hour.
- **Google** (optional, UNVERIFIED): dynamic `importLibrary` loader (`v=weekly`),
  `ImageMapType` overlay rebuilt on every selection change, `maxZoom` 7 with a
  notice above it, NOAA attribution as a custom control.

The initial view is CONUS at z4 for DAFS layers and the world at z2 otherwise. The initial
opacity is the first layer's `alpha`. It does not change when you switch layers.
