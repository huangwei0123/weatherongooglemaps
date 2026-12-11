# Architecture

State as of M5c (commit `157e9a1`, 2026-12-11). Two gridded sources (GFS, DAFS), four tile
layers, and an AWC proxy for PIREPs and advisories. Items marked *planned* do not exist in
the code yet. The server is **not hardened for public exposure** (see
[Known limits](#known-limits-before-m8am8b)).

## Data flow

```mermaid
flowchart LR
    subgraph NOAA
        AWS["AWS Open Data<br/>noaa-gfs-bdp-pds<br/>(GFS .idx + GRIB2)"]
        FILT["NOMADS<br/>filter_gfs_0p25.pl<br/>(GFS fallback)"]
        DAFS["NOMADS DAFS<br/>dafs.YYYYMMDD/<br/>(GTG / IFI .idx + GRIB2)"]
        AWC["AWC Data API<br/>aviationweather.gov/api/data<br/>pirep · airsigmet · isigmet · gairmet"]
    end
    subgraph wogm["wogm (Python 3.12)"]
        SRC["sources.py<br/>run rules · latest-run discovery"]
        GFS["gfs.py<br/>fetch_field · open_field (cfgrib)"]
        DF["dafs.py<br/>find_level · fetch_field · open_field (eccodes)"]
        GRIB[("data/gfs/&lt;run&gt;/*.grib2<br/>data/dafs/&lt;run&gt;/*.grib2")]
        MEM["in-memory field cache<br/>(LRU, 200 MB)"]
        GRD["grids.py<br/>sample_latlon | sample_projected (pyproj)<br/>+ edge mask"]
        REND["render.py<br/>tile_lonlat → sample → transform → colorize → PNG"]
        TILES[("data/tiles/&lt;cache_name&gt;/&lt;run&gt;/&lt;fhr&gt;/&lt;level|sfc&gt;/&lt;z&gt;/&lt;x&gt;/&lt;y&gt;.png")]
        AWCC["awc.py AwcClient<br/>in-memory cache · single-flight per endpoint<br/>20 req/min guard · stale fallback<br/>PIREP half-hour windows"]
        APP["app.py (FastAPI)<br/>/api/* · /tiles/* · /config.js · static web/"]
    end
    subgraph Browser
        JS["web/main.js<br/>layer · level · fhr · opacity · legend · panel"]
        OV["web/overlays.js<br/>toggles · 5 min refresh · FL filter · popups"]
        UT["web/util.js<br/>valid time · debounce · URL helpers"]
        LEAF["Leaflet + OSM<br/>(default)"]
        GOOG["Google Maps ImageMapType + Data<br/>(optional, UNVERIFIED)"]
    end
    AWS -- "HEAD idx · GET idx + Range GET" --> GFS
    FILT -- "GET subset" --> GFS
    DAFS -- "HEAD idx · GET idx + Range GET" --> DF
    AWC -- "GET ?format=json" --> AWCC
    SRC --> APP
    GFS --> GRIB
    DF --> GRIB
    GRIB --> MEM --> GRD --> REND --> TILES
    REND --> APP
    TILES --> APP
    AWCC -- "GeoJSON" --> APP
    APP -- "PNG tiles + JSON" --> JS
    APP -- "GeoJSON" --> OV
    UT --> JS
    OV --> JS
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
     Any well-formed past run is accepted (no run window yet, *planned* M8a).
3. **Tile cache.** If the PNG exists on disk under `data/tiles/<layer.cache_name()>/…`, it is returned.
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
     **One process-wide lock is held during a download**, so one slow fetch blocks all other
     uncached loads (per-key single-flight *planned* M8a).
5. **Render** (`render.render_tile`). `tile_lonlat` gives the 256×256 pixel-centre lon/lat
   (Web Mercator). `grids.sample` dispatches on the DataArray:
   - **lat/lon** (GFS): bilinear, periodic in longitude, latitude clipped to ±85.0511.
   - **projected** (DAFS): a pyproj `lcc` (CONUS) or `stere` (AK) projection is
     built from the GRIB keys on a sphere R = 6371229 m (cached per thread).
     lon/lat → x/y → fractional indices `fi = (x − x0)/Dx`, `fj = (y − y0)/Dy`,
     where (x0, y0) is the projected first grid point. Then bilinear (or nearest for
     `resample="nearest"`). NaN outside `[0, N−1]`.
   - **Edge mask** (projected grids only, `layer.edge_mask()`): samples whose bilinear stencil
     reaches into a masked strip are set to NaN, e.g. `fi > nx − 1 − cells` for the east side
     (`grids.edge_mask_outside`, tolerance 1e-6 cells for PROJ round-off). Done on the sampled
     pixels, not by copying the field. Only `gtg_edr` uses it (east, 12 cells, see below).
   - `layer.transform` (K → °C, fraction → %), then `colorize`: continuous colormap
     or flat bin colours. NaN, values below the first bin or `transparent_below`,
     and values above `valid_max` are transparent. Visible pixels are fully opaque.
     The map library applies the layer opacity.
6. **Respond.** The PNG is written atomically to the tile cache. Headers:
   `Cache-Control: public, max-age=600` (`latest`) or `86400` (explicit run),
   `X-WOGM-Run: <run>`. Tiles outside a regional grid render as all-transparent 200
   PNGs and are cached the same way. The field is still loaded once; there is no
   bounding-box short-cut yet (*planned* M8a).

### GTG east-edge mask

The DAFS GTG field sometimes shows a band of elevated EDR along its eastern boundary.
Measured (WORKLOG M5c, share of the column ≥ 0.15 "light", f001 FL340):

| Run | col −1 | Excess over baseline ends at | Interior |
|---|---|---|---|
| 2026121018 | 38 % | col −9 (baseline ~6 %) | 8.9 % |
| 2026121019 | 41 % | col −12 (baseline ~7 %) | 9.3 % |
| 2026121023 | 38 % | col −9 (baseline ~9 %) | 11.4 % |
| 2026121114 | 22 % (no band, real weather) | — | — |

The band is intermittent (3 of 4 runs) and cannot be predicted per run, so `gtg_edr` masks
**12 cells (36 km) on the east edge for every run, fhr and level**. Override with
`WOGM_GTG_EAST_EDGE_MASK` (0 = off, max 200; invalid values raise at import). IFI was not
examined; the planned GTG-N layer showed no band and will keep 0.

## AWC client (`wogm/awc.py`)

| Mechanism | Detail |
|---|---|
| Endpoints | Allow-list `pirep`, `airsigmet`, `isigmet`, `gairmet` under `https://aviationweather.gov/api/data`, always `format=json` |
| Cache | In memory, per `(endpoint, sorted params)`. TTL 300 s (`TTL_S`); closed PIREP windows 3600 s (`CLOSED_TTL_S`). At most 128 entries (`MAX_CACHE_ENTRIES`), oldest dropped |
| Single-flight | One lock per endpoint around lookup + upstream fetch, so concurrent misses collapse to one request. Different endpoints do not block each other |
| Guard | Own sliding window of 20 upstream requests/min (`MAX_UPSTREAM_PER_MIN`, AWC allows 100). Over budget → stale copy, else `AwcRateLimited` → HTTP 503 |
| Errors | Timeout 10 s. HTTP ≠ 200/204, invalid JSON or a non-list payload → stale copy up to 1 h (`STALE_MAX_S`), else HTTP 502. 204 → empty list |
| User-Agent | `wogm/0.1 (aviation weather tile viewer)` (generic, no personal data) |
| Output | GeoJSON `FeatureCollection` with a foreign member `metadata` (`source`, `endpoint`, `count`, `upstream_count`, `truncated`, `cached`, `stale`, `age_s`, `fetched_at`) |
| Logging | `INFO wogm.awc: AWC upstream GET …` vs `AWC cache hit …` in the uvicorn log |

### PIREP windows (M5c)

AWC returns at most 400 reports per request, newest first, so one 2 h CONUS request is cut on
busy afternoons. `pireps(bbox, age)` splits `[now − age, now]` into fixed windows aligned to
:00/:30 UTC (`pirep_windows`), each one request with `date=YYYYMMDD_HHMM` (window end) and
`age` (window length, fractional allowed):

| Window | Count | Example at 15:19Z, `age=2` |
|---|---|---|
| open half hour, end may be in the future | 1 | `date=20261211_1530&age=0.5` |
| closed half hours | `2·age − 2` | `…_1500&age=0.5`, `…_1430&age=0.5` |
| one closed hour at the old end | 1 | `…_1400&age=1` |

- `2·age` requests in total (4 for the default 2 h; 12 for `age=6`). Steady state: one request
  per 5 min (the open window); around each :00/:30 rollover up to 3–4.
- A window is *closed* when its end is more than 10 min old (`CLOSED_AFTER_S`); closed windows
  are cached 1 h.
- Records are merged, de-duplicated by `(obsTime, lat, lon, rawOb)` (AWC window ends are
  inclusive on both sides), clipped to `[now − age, now]` and sorted newest first.
- `metadata.window = [start, end]`, `metadata.windows[]` (per window: `window`, `upstream_count`,
  `truncated`, `closed`, `cached`, or `error`), `metadata.truncated` (any window hit 400),
  `metadata.incomplete` (some window failed). If every window fails, the first error is raised.
- Windows are fetched sequentially (a cold load ≈ 4 × one AWC call, about 5 s measured).
- If the closed hour hits 400, the reports lost are its oldest ones.

## HTTP API

| Route | Returns |
|---|---|
| `GET /api/layers` | List of layers: `name`, `title`, `source`, `product`, `var`, `level`, `levels`, `default_level`, `fhrs`, `units`, `range`, `cmap`, `alpha`, `legend`, `attribution`, `edge_mask` (`{"east": 12}` or `null`) |
| `GET /api/layers/{name}/legend` | `{name, title, units, type: "continuous"\|"bins", stops: [{value, color, label?}], transparent_below?}`. 404 for an unknown layer |
| `GET /api/runs/latest?source=gfs\|dafs` | `{source, run, fhrs, from: "manifest"\|"discovery"\|"cache"}`. Default source `gfs`, 404 for an unknown source |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png[?level=FLnnn]` | 256×256 RGBA PNG |
| `GET /api/pireps?bbox=&age=&fl=` | PIREP/AIREP points. `bbox` `minLat,minLon,maxLat,maxLon` (AWC order, default `20,-130,55,-60`, rounded outward to whole degrees, must satisfy −90 ≤ minLat < maxLat ≤ 90, −180 ≤ minLon < maxLon ≤ 180); `age` 1–6 h (default 2); `fl` `FL340`/`340` (0–600), filters after the cache to reports whose FL or reported turbulence/icing layer is within ±2000 ft (`metadata.fl_filter`) |
| `GET /api/advisories?type=sigmet\|isigmet\|gairmet` | US SIGMETs (`airsigmet`; base/top FL from feet), international SIGMETs (`AREAS` → MultiPolygon), G-AIRMETs (`LINE` → LineString, `FZL`/`SFC` levels). Default `sigmet` |
| `GET /config.js` | `web/config.local.js` if present, otherwise a stub (`no-store`) |
| `GET /docs`, `/openapi.json` | FastAPI's generated API docs |
| `GET /` and other paths | Static files from `web/` |

AWC endpoints: 400 for bad parameters (`age` outside 1–6 → 400, a non-integer `age` → 422),
502 when AWC fails without a cached copy, 503 when the own guard is exhausted. No
`Cache-Control` header is set on them yet (*planned* M6).

PIREP feature properties: `kind`, `report_type`, `obs_time`, `fl`, `fl_type`, `aircraft`,
`turb_intensity`/`type`/`freq`/`base`/`top`/`category`, `ice_intensity`/`type`/`base`/`top`/`category`,
`hazard` (`turb`, `ice`, `none`, `other`), `severity` (`none`, `light`, `moderate`, `severe`),
`temp_c`, `wind_dir`, `wind_kt`, `raw`. The server folds `EXTM` into `severe` and `TRC` icing into
`light`; the front-end refines them to *extreme* / *trace* from the raw intensity.

## Layers

| Layer | Source / product | Record | Levels (default) | fhrs | Display |
|---|---|---|---|---|---|
| `t2m` | GFS 0.25° | `TMP` / `2 m above ground` | surface | 0–48 step 3 | −40…40 °C, `RdYlBu_r`, opacity 0.6 |
| `gtg_edr` | DAFS `gtg` | `EDPARM` | FL010–FL450 step 10 (FL340) | 0–18 | bins ≥0.15 light, ≥0.20 moderate, ≥0.44 severe, ≥0.79 extreme; opacity 0.7; east-edge mask 12 cells |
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
data/tiles/<cache_name>/<run>/<fhr>/<level|sfc>/<z>/<x>/<y>.png
```

`<cache_name>` is `Layer.cache_name()`: the layer name, plus `@` and the edge mask when one is
set (`<side initial><cells>` per side, sorted). Today: `t2m`, `ifi_prob`, `ifi_sev`,
`gtg_edr@e12` (`gtg_edr` with `WOGM_GTG_EAST_EDGE_MASK=0`). So tiles rendered with a different
mask are never served. Tiles under the old `data/tiles/gtg_edr/` (before M5c) are orphaned and
can be deleted.

`latest` is resolved to a concrete run before caching, so runs never mix. Nothing is
pruned yet (*planned* M8b). Cached tiles of an expired DAFS run are still served from disk.
Tiles are not invalidated when a layer's colours change, so clear `data/tiles/<cache_name>/` in that case.
AWC responses are cached **in memory only** (lost on restart).

## Configuration

| Setting | Where | Default | Effect |
|---|---|---|---|
| `WOGM_DATA_DIR` | environment variable | `<repo>/data` | Root of GRIB and tile caches |
| `WOGM_GTG_EAST_EDGE_MASK` | environment variable | `12` | GTG east-edge mask in grid cells, 0–200 (0 = off). Read at import |
| `--host`, `--port` | `uvicorn` CLI | `127.0.0.1:8000` | Bind address. Do not bind to a public interface yet |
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
| `TTL_S`, `CLOSED_TTL_S`, `CLOSED_AFTER_S`, `WINDOW_MIN` | `wogm/awc.py` | 300 s, 3600 s, 600 s, 30 min | AWC cache TTLs and PIREP windows |
| `MAX_UPSTREAM_PER_MIN`, `STALE_MAX_S`, `MAX_CACHE_ENTRIES`, `TIMEOUT` | `wogm/awc.py` | 20, 3600 s, 128, 10 s | AWC guard, stale fallback, cache bound |
| `CONUS_BBOX`, `DEFAULT_AGE_H`, `MAX_AGE_H`, `FL_TOLERANCE` | `wogm/awc.py` | `20,-130,55,-60`, 2, 6, 20 (±2000 ft) | `/api/pireps` defaults |
| `REFRESH_MS`, `PIREP_ICON_SIZE` | `web/overlays.js` | 5 min, 16 px | Overlay auto-refresh, icon size |
| `SLIDER_COMMIT_MS` | `web/main.js` | 250 ms | Forecast slider debounce |
| Layer definitions | `wogm/layers.py` `LAYERS` | 4 layers | Source, record, levels, fhrs, colours, legend, opacity, attribution, edge mask |

`.env` is git-ignored, but **no code reads it**. `.env.example` and a `wogm/config.py` with
the `WOGM_*` limits are *planned* (M8a, M8). The OSM basemap URL is hard-coded in
`web/main.js` (configurable basemap *planned* M8).

## Modules

| Module | Key functions |
|---|---|
| `wogm/gfs.py` | `latest_run`, `parse_idx`/`IdxEntry`, `find_entry`, `fetch_field`, `open_field`, `RunNotFound`, `parse_fhrs`, manifest helpers, `local_runs`, CLI `main` |
| `wogm/dafs.py` | `PRODUCTS`, `VAR_ALIASES`, `grib_url`/`idx_url`, `latest_run`, `latest_complete_run`, `fl_to_level_m`, `find_level`, `find_column`, `fetch_field`, `open_field`, `local_runs`, CLI `main` |
| `wogm/awc.py` | `AwcClient` (`get`, cache, guard), `client`, `parse_bbox`, `parse_fl`, `pirep_windows`, `pireps`, `advisories`, normalisers (`pirep_feature`, `airsigmet_feature`, `isigmet_feature`, `gairmet_feature`), `to_feature_collection`, `overlaps_fl`/`filter_fl`, `AwcError`, `AwcRateLimited` |
| `wogm/sources.py` | `Source` (`validate_run`, `latest_run`, `manifest_run`, `local_runs`), `SOURCES` (`gfs`, `dafs`) |
| `wogm/grids.py` | `bilinear`, `nearest`, `sample_latlon`, `ProjectedGrid`, `projected_grid`, `projected_sampler`, `edge_mask_outside`, `sample_projected`, `sample` |
| `wogm/layers.py` | `Layer` (`edge_mask`, `cache_name`, `to_dict`), `LAYERS`, `legend`, `flight_levels`, transforms, `GTG_EAST_EDGE_MASK_CELLS` |
| `wogm/render.py` | `tile_bounds`, `tile_lonlat`, `colorize`, `encode_png`, `empty_png` (unused by the app), `render_tile` |
| `wogm/app.py` | `latest_run_info`, `load_field`, `get_field`, routes above |

## Front-end

Plain ES modules, no build step, no npm.

| File | Role |
|---|---|
| `web/main.js` | Loads `/api/layers`, builds the layer/level selectors, forecast slider, opacity slider and legend; resolves `/api/runs/latest?source=` once per source; URL sync (`history.replaceState`); Leaflet and Google map adapters (tiles + overlay features) |
| `web/overlays.js` | Map-independent overlay controller: toggles, fetch + 5 min auto-refresh + Refresh button, status line, FL filter, PIREP icon/rank/severity mapping, hazard colours, popups built with `textContent` only |
| `web/util.js` | Pure helpers without DOM (unit-tested with Node): run/valid-time formatting, `fhrIndexForValid`, `panelCollapsed`, `parseOpacity`, `debounce` |
| `web/index.html`, `web/style.css` | Panel (collapsible), overlay fieldset, symbol key, legend, disclaimer; narrow-screen layout below 600 px |
| `web/img/pirep-*.svg` | 8 PIREP icons (4 turbulence, 4 icing), stroke = legend bin colour |

Behaviour:

- **Layer switch** keeps the valid time: the new layer's run is resolved first, then
  `fhrIndexForValid` picks the fhr whose run + fhr is nearest to the previous valid time
  (a note appears when there is no exact match). The level is kept if offered, else the
  layer's `default_level`. Opacity resets to the layer's `alpha` unless pinned (`opacity=` in
  the URL, or the user moved the opacity slider). Stale switch responses are ignored.
- **Slider**: `input` updates labels only; tiles and URL update on `change` or after 250 ms
  without input (`SLIDER_COMMIT_MS`). Arrow keys and PageUp/PageDown go through the same debounce.
- **Panel**: `panel=0|1` > `localStorage["wogm.panel"]` > collapsed when `innerWidth < 600`.
  Applied before any async work.
- **Overlays** always request the default `/api/pireps` (CONUS, 2 h), with `fl=` when the
  FL filter is on and the tile layer has a level. Status shows the count plus
  "(AWC limit, newest only)" when `truncated`, "(incomplete, some time windows failed)" and "(stale)".
- **Leaflet** (default): Leaflet 1.9.4 from unpkg with SRI, OSM basemap, `L.geoJSON` per
  overlay (PIREP markers above polygons, severe on top), attribution per source plus AWC,
  `keyboard: false` so the arrow keys step the forecast hour.
- **Google** (optional, UNVERIFIED): dynamic `importLibrary` loader (`v=weekly`),
  `ImageMapType` overlay rebuilt on every selection change, `maxZoom` 7 with a notice above
  it, one `google.maps.Data` layer per overlay with a shared `InfoWindow` (no dashed lines),
  NOAA/AWC attribution as a custom control.

The initial view is CONUS at z4 for DAFS layers and the world at z2 otherwise.

## Known limits (before M8a/M8b)

From the round-2 security review (`harness/EVALUATION.md`), still open:

| Issue | Planned fix |
|---|---|
| Any well-formed past run is downloaded (GFS archive on AWS reaches years back) | M8a: only the newest N runs per source |
| One global lock held during field downloads | M8a: per-key single-flight, upstream budgets, concurrency cap |
| Out-of-domain DAFS tiles still load the field | M8a: grid-intersection short-cut |
| Tile and GRIB disk caches grow without bound | M8b: size caps and pruning |
| No per-client rate limits; anyone can spend the shared 20/min AWC budget | M8b: token buckets per client |
| No gzip, no security headers, `/docs` always on | M8b |
