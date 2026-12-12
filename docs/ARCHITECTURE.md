# Architecture

State as of M6 (commit `d2dcd9b`, 2026-12-11). Two gridded sources (GFS, DAFS), four tile
layers, an AWC proxy for PIREPs and advisories, the M8a/M8b hardening (run window,
single-flight loads, upstream budgets, disk caps, per-client limits, gzip, headers) and the M6
embedding API (TileJSON, opt-in CORS, `Cache-Control`, example pages). Items marked *planned*
do not exist in the code yet. Deployment advice: README,
[Deploying publicly](../README.md#deploying-publicly); embedding: [EMBEDDING](EMBEDDING.md).

## Data flow

```mermaid
flowchart LR
    subgraph NOAA
        AWS["AWS Open Data<br/>noaa-gfs-bdp-pds<br/>(GFS .idx + GRIB2)"]
        FILT["NOMADS<br/>filter_gfs_0p25.pl<br/>(GFS fallback)"]
        DAFS["NOMADS DAFS<br/>dafs.YYYYMMDD/<br/>(GTG / IFI .idx + GRIB2)"]
        AWC["AWC Data API<br/>aviationweather.gov/api/data<br/>pirep · airsigmet · isigmet · gairmet"]
    end
    subgraph wogm["wogm (Python 3.12, one process)"]
        CFG["config.py<br/>WOGM_* settings"]
        BUD["limits.py<br/>NOMADS 60/min · AWS 120/min budgets<br/>(httpx request hook)"]
        SRC["sources.py<br/>run rules · latest-run discovery<br/>allowed_runs (run window)"]
        GFS["gfs.py<br/>fetch_field · open_field (cfgrib)"]
        DF["dafs.py<br/>find_level · fetch_field · open_field (eccodes)"]
        GRIB[("data/gfs/&lt;run&gt;/*.grib2<br/>data/dafs/&lt;run&gt;/*.grib2")]
        LOCKS["limits.py<br/>KeyedLocks (single-flight per field)<br/>DownloadSlots (4)"]
        MEM["in-memory field cache<br/>(LRU, 200 MB)"]
        GRD["grids.py<br/>sample_latlon | sample_projected (pyproj)<br/>+ edge mask · tile_intersects_grid"]
        REND["render.py<br/>tile_lonlat → sample → transform → colorize → PNG"]
        TILES[("data/tiles/&lt;cache_name&gt;/&lt;run&gt;/&lt;fhr&gt;/&lt;level|sfc&gt;/&lt;z&gt;/&lt;x&gt;/&lt;y&gt;.png")]
        PRUNE["cache.py Pruner thread<br/>startup · 10 min · 500 new files<br/>caps 2 GiB tiles / 3 GiB GRIB"]
        AWCC["awc.py AwcClient<br/>in-memory cache · single-flight per request<br/>20 req/min guard · stale fallback<br/>PIREP windows (concurrent)"]
        CL["limits.py ClientLimits<br/>per-client buckets: tiles · cold · AWC API"]
        CORS["OptInCORSMiddleware (outermost)<br/>WOGM_CORS_ORIGINS · GET/HEAD<br/>/tiles /tilejson /api only"]
        MW["middleware<br/>SecurityHeaders (nosniff, Referrer-Policy)<br/>GZip ≥ 1000 B (not PNG)"]
        APP["app.py (FastAPI)<br/>/api/* · /tiles/* · /tilejson/* · /config.js · /docs<br/>static web/ incl. /examples/"]
    end
    subgraph Browser
        JS["web/main.js<br/>layer · level · fhr · opacity · legend · panel"]
        OV["web/overlays.js<br/>toggles · 5 min refresh · FL filter · popups"]
        UT["web/util.js<br/>valid time · debounce · URL helpers"]
        LEAF["Leaflet + OSM<br/>(default)"]
        GOOG["Google Maps ImageMapType + Data<br/>(optional, UNVERIFIED)"]
    end
    subgraph Embedder["Other origin (M6)"]
        EX["web/examples/*.html + common.js<br/>MapLibre · OpenLayers · Leaflet"]
    end
    AWS -- "HEAD idx · GET idx + Range GET" --> GFS
    FILT -- "GET subset" --> GFS
    DAFS -- "HEAD idx · GET idx + Range GET" --> DF
    AWC -- "GET ?format=json" --> AWCC
    CFG --> BUD
    CFG --> CL
    CFG --> PRUNE
    BUD -. "charges every request" .-> GFS
    BUD -. "charges every request" .-> DF
    SRC --> APP
    GFS --> GRIB
    DF --> GRIB
    LOCKS --> GFS
    LOCKS --> DF
    GRIB --> MEM --> GRD --> REND --> TILES
    REND --> APP
    TILES --> APP
    PRUNE -. "deletes" .-> TILES
    PRUNE -. "deletes" .-> GRIB
    AWCC -- "GeoJSON" --> APP
    CL --> APP
    APP --> MW --> CORS
    CORS -- "PNG tiles + JSON" --> JS
    CORS -- "GeoJSON" --> OV
    CORS -- "TileJSON · tiles · GeoJSON · legend<br/>(CORS headers if origin listed)" --> EX
    UT --> JS
    OV --> JS
    JS --> LEAF
    JS --> GOOG
```

### One tile request

`GET /tiles/gtg_edr/latest/1/4/3/5.png?level=FL340`

0. **Client bucket** (M8b). The client address (`app.client_id`, see
   [Per-client limits](#per-client-limits-m8b)) is charged one token in the tile bucket
   **before** anything else, so invalid requests and cache hits count too. Empty → 429.
1. **Validate** (`app.tile`). Unknown layer → 400. A `run` that is neither
   `latest` nor `YYYYMMDDHH` → 400. `z > 7` or `x`/`y` outside `0..2^z-1` → 404.
   `fhr` not in `layer.fhrs` → 404 (for example IFI f000).
   `?level=` on a surface layer → 400. A level not in `layer.levels` → 404 (case-insensitive).
   A level layer without `?level=` uses its `default_level`. An explicit run not on the
   source's cycle (GFS every 6 h, DAFS every hour) → 400.
2. **Resolve the latest run** through the layer's source (`sources.SOURCES[layer.source]`):
   - GFS: the newest `data/gfs/<run>/manifest.json` whose run is younger than 48 h, else
     discovery (HEAD of the AWS f000 idx, stepping back 6 h, up to 8 cycles).
   - DAFS: discovery only (`dafs.latest_complete_run`), the newest hourly cycle whose
     GTG f018 **and** IFI f018 idx exist on NOMADS (up to 8 h back).
   - Discovery is single-flight per source (M8a) and cached for 10 min (`LATEST_TTL_S`).
     If it fails, the newest run in the local cache is used. If there is none → 503
     (with `Retry-After` when the cause was an exhausted upstream budget).
3. **Run window** (M8a). `Source.allowed_runs(latest)` = `latest` and the `N − 1` cycles
   before it (`WOGM_KEEP_RUNS_GFS` 4, `WOGM_KEEP_RUNS_DAFS` 6). An explicit run outside → 404
   `run … outside the served window (4 newest GFS 0.25° runs: …)`, before any download or
   cache read, so cached tiles of expired runs are no longer served.
4. **Tile cache.** If the PNG under `data/tiles/<layer.cache_name()>/…` can be read, it is
   returned. Any `OSError` (missing, just pruned, unreadable) → render it.
5. **Domain check** (M8a). `grids.tile_intersects_grid(layer_grid(layer), z, x, y)` tests the
   tile against the known DAFS grid constants (`grids.KNOWN_GRIDS`: `dafs_conus`, `dafs_ak`):
   every grid point of the outer ring inside the tile's lon/lat box, plus the tile centre and
   corners in grid-index space. No overlap → a cached all-transparent 200 PNG, **no field
   load, nothing written to disk**. GFS (global) always passes.
6. **Field** (`get_field` → `load_field`). Memory-cache key `(source, product, run, fhr, var, level)`.
   - Hit: returned under the short `_lock` (dict access only, never held during I/O).
   - Miss: take the field's own `KeyedLocks` lock (concurrent requests for the same field wait
     for one load; other fields are not blocked), re-check, then charge the requesting
     client's **cold bucket** (`on_load`, only the request that actually loads; waiters are
     not charged), then take one of `WOGM_MAX_CONCURRENT_DOWNLOADS` slots (wait ≤ 15 s, else
     503 `Retry-After: 5`).
   - GFS: `gfs.fetch_field` → AWS idx + Range GET of one record, NOMADS filter fallback
     (timeout 20 s per operation); `gfs.open_field` reads it with cfgrib.
   - DAFS: `dafs.fetch_field` → NOMADS idx; `find_level` picks the record within 1 m of
     `FL × 100 × 0.3048` m; one Range GET (timeout 30 s; refuses a full-file 200, checks
     `GRIB` … `7777`). `dafs.open_field` reads it with eccodes into a float32 `(y, x)` array
     with `GRIB_*` attrs. A warning is logged if the grid differs from `KNOWN_GRIDS`.
   - Every outgoing HTTP request of `gfs`/`dafs` (idx, Range GET, HEAD probes, also the CLIs)
     is charged by an httpx request hook to the NOMADS or AWS budget. Exhausted →
     `UpstreamBusy` → 503 + `Retry-After` (seconds until the oldest hit leaves the 60 s
     window). With AWS exhausted, GFS answers 503; it does not fall back to NOMADS.
   - A GRIB file that vanishes (pruned) between the check and the read is fetched once more.
   - `RunNotFound` → 404. Other load errors → 502.
   - The memory cache evicts least-recently-used fields above 200 MB (`FIELD_CACHE_BYTES`).
7. **Render** (`render.render_tile`). `tile_lonlat` gives the 256×256 pixel-centre lon/lat
   (Web Mercator). `grids.sample` dispatches on the DataArray:
   - **lat/lon** (GFS): bilinear, periodic in longitude, latitude clipped to ±85.0511.
   - **projected** (DAFS): a pyproj `lcc` (CONUS) or `stere` (AK) projection built from the
     GRIB keys on a sphere R = 6371229 m (cached per thread). lon/lat → x/y → fractional
     indices; bilinear (or nearest for `resample="nearest"`). NaN outside `[0, N−1]`.
   - **Edge mask** (projected grids, `layer.edge_mask()`): samples whose bilinear stencil
     reaches into a masked strip are NaN (`grids.edge_mask_outside`). Only `gtg_edr` (east, 12 cells).
   - `layer.transform`, then `colorize`: continuous colormap or flat bin colours. NaN, values
     below the first bin or `transparent_below`, and values above `valid_max` are transparent.
8. **Respond.** The PNG is written atomically (`*.part` + rename) to the tile cache, best
   effort: a failed write is logged and the tile is still served. Each new tile or field load
   is counted for the pruner. Headers: `Cache-Control: public, max-age=600` (`latest`) or
   `86400` (explicit run), `X-WOGM-Run: <run>`, plus the security headers below.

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
`WOGM_GTG_EAST_EDGE_MASK` (0 = off, max 200; now parsed in `wogm/config.py`). IFI was not
examined; the planned GTG-N layer showed no band and will keep 0.

## Limits and concurrency (`wogm/limits.py`)

All state is **per process**. Run one uvicorn worker; with several, each has its own budgets,
buckets, slots, field cache and pruner.

| Mechanism | Scope | Default | Over the limit |
|---|---|---|---|
| `KeyedLocks` single-flight | per field key (tiles), per source (latest-run discovery), per `(endpoint, params)` (AWC) | – | waiters share one load |
| `UpstreamBudget` NOMADS | every request to `ncep.noaa.gov` / `*.ncep.noaa.gov` (DAFS, GFS fallback, probes) | 60 per sliding 60 s | 503 + `Retry-After`; refused hits are not charged |
| `UpstreamBudget` AWS | every request to `*.amazonaws.com` (GFS) | 120 per sliding 60 s | 503 + `Retry-After` |
| `DownloadSlots` | concurrent field loads (download + decode) | 4, wait ≤ 15 s | 503 + `Retry-After: 5` |
| AWC guard (`awc.py`, older) | upstream AWC requests | 20 per sliding minute | stale copy, else 503 (no `Retry-After`) |
| `ClientLimits.tiles` | per client, every `/tiles` request | bucket 600, refill 1200/min | 429 + `Retry-After` |
| `ClientLimits.cold` | per client, field loads it triggers | 30/min (bucket 30) | 429 + `Retry-After` |
| `ClientLimits.api` | per client, `/api/pireps` + `/api/advisories` | 30/min (bucket 30) | 429 + `Retry-After` |

Budgets and buckets use injectable clocks (`time.monotonic` by default) so tests are
deterministic.

### Per-client limits (M8b)

- **Token bucket** (`ClientLimiter`): `burst` tokens, refilled at `per_min / 60` per second,
  capped at `burst`. A refused request is not charged; `Retry-After` = seconds until enough
  tokens are back (at least 1). At most 10 000 clients are tracked (LRU; a dropped client
  starts with a full bucket).
- **Client address** (`limits.client_ip`): `request.client.host` by default. With
  `WOGM_TRUST_PROXY=N` (1–5), the N-th `X-Forwarded-For` entry **from the right**, i.e. the
  address the outermost of N trusted proxies saw. Entries further left are client-written and
  ignored. Fewer than N entries, or a non-IP entry → TCP peer.
- uvicorn's own proxy-header handling (enabled by default, trusting `127.0.0.1,::1`) already
  replaces `request.client.host` for requests from a local proxy, before `wogm` sees it.
- `/tilejson` (M6) charges the **tile** bucket, before validation.
- Not limited per client: `/api/layers`, legends, `/api/runs/latest`, `/config.js`, `/docs`,
  `/redoc`, `/openapi.json`, static files (`/`, `/examples/*`, `/img/*`, JS/CSS) and CORS
  preflights (answered by the middleware before any route).

## Middleware and headers (M8b, M6)

Order, outermost first: `OptInCORSMiddleware` → `SecurityHeadersMiddleware` →
`GZipMiddleware` → routes. CORS is outermost so 404/429/503 responses carry CORS headers too.

| Item | Detail |
|---|---|
| `OptInCORSMiddleware` (M6, pure ASGI) | Reads `config.settings.cors_origins` per request. Empty (default) or a path outside `CORS_PATH_PREFIXES` (`/tiles/`, `/tilejson/`, `/api/`) → passes through untouched. Otherwise delegates to Starlette's `CORSMiddleware` with `allow_methods=GET,HEAD`, `allow_headers=()` (safelisted only), `allow_credentials=False`, `expose_headers=X-WOGM-Run, Retry-After`, `max_age=600`. A preflight for another method or a non-safelisted header → 400. Details: [EMBEDDING](EMBEDDING.md#cors-opt-in) |
| `SecurityHeadersMiddleware` (pure ASGI) | `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin` on every HTTP response, incl. static files and errors (set only if not already present) |
| `GZipMiddleware(minimum_size=1000, compresslevel=6)` | Starlette's; compresses JSON/JS/CSS/HTML ≥ 1000 bytes when the client sends `Accept-Encoding: gzip`; skips `image/png` by content type |
| API docs | `/docs`, `/redoc`, `/openapi.json` are app routes (FastAPI's built-ins are disabled) that answer 404 when `WOGM_DOCS=0` |
| CSP, HSTS | Not set. CSP later with hosting (the MapLibre example then needs `blob:` for scripts/workers); HSTS belongs in the TLS proxy |

## AWC client (`wogm/awc.py`)

| Mechanism | Detail |
|---|---|
| Endpoints | Allow-list `pirep`, `airsigmet`, `isigmet`, `gairmet` under `https://aviationweather.gov/api/data`, always `format=json` |
| Cache | In memory, per `(endpoint, sorted params)`. TTL 300 s (`TTL_S`); closed PIREP windows 3600 s (`CLOSED_TTL_S`). At most 128 entries (`MAX_CACHE_ENTRIES`), oldest dropped |
| Single-flight | One `KeyedLocks` lock per `(endpoint, params)` around lookup + upstream fetch (M8a; was one lock per endpoint), so identical concurrent misses collapse to one request and different windows run in parallel |
| Guard | Own sliding window of 20 upstream requests/min (`MAX_UPSTREAM_PER_MIN`, AWC allows 100), check-and-charge atomic under the client lock. Over budget → stale copy, else `AwcRateLimited` → HTTP 503 |
| Per-client | `/api/pireps` and `/api/advisories` charge the client's AWC bucket before calling `awc` (30/min → 429) |
| Errors | Timeout 10 s. HTTP ≠ 200/204, invalid JSON or a non-list payload → stale copy up to 1 h (`STALE_MAX_S`), else HTTP 502. 204 → empty list |
| User-Agent | `wogm/0.1 (aviation weather tile viewer)` (generic, no personal data) |
| Output | GeoJSON `FeatureCollection` with a foreign member `metadata` (`source`, `endpoint`, `count`, `upstream_count`, `truncated`, `cached`, `stale`, `age_s`, `fetched_at`) |
| Logging | `INFO wogm.awc: AWC upstream GET …` vs `AWC cache hit …` in the uvicorn log |

### PIREP windows (M5c, concurrent since M8a)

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
- The windows are fetched **concurrently** (`PIREP_FETCH_WORKERS = 4`), each through the
  cached, guarded `AwcClient.get`. Cold load measured 0.64 s (was 5.4 s sequential).
- A window is *closed* when its end is more than 10 min old (`CLOSED_AFTER_S`); closed windows
  are cached 1 h.
- Records are merged, de-duplicated by `(obsTime, lat, lon, rawOb)` (AWC window ends are
  inclusive on both sides), clipped to `[now − age, now]` and sorted newest first.
- `metadata.window = [start, end]`, `metadata.windows[]` (per window: `window`, `upstream_count`,
  `truncated`, `closed`, `cached`, or `error`), `metadata.truncated` (any window hit 400),
  `metadata.incomplete` (some window failed; logged as a warning). If every window fails, the first error is raised.
- If the closed hour hits 400, the reports lost are its oldest ones.

## HTTP API

| Route | Returns |
|---|---|
| `GET /api/layers` | List of layers: `name`, `title`, `source`, `product`, `var`, `level`, `levels`, `default_level`, `fhrs`, `units`, `range`, `cmap`, `alpha`, `legend`, `attribution`, `edge_mask` (`{"east": 12}` or `null`) |
| `GET /api/layers/{name}/legend` | `{name, title, units, type: "continuous"\|"bins", stops: [{value, color, label?}], transparent_below?}`. 404 for an unknown layer |
| `GET /api/runs/latest?source=gfs\|dafs` | `{source, run, fhrs, from: "manifest"\|"discovery"\|"cache"}`. Default source `gfs`, 404 for an unknown source |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png[?level=FLnnn]` | 256×256 RGBA PNG |
| `GET /tilejson/{layer}.json?level=&fhr=&run=latest` | TileJSON 3.0.0 (M6): one absolute tile URL with the resolved run, `bounds`, `center` (regional), `wogm:*` fields; `X-WOGM-Run`. Defaults: layer default level, first fhr. Fields and errors: [EMBEDDING](EMBEDDING.md#tilejson) |
| `GET /api/pireps?bbox=&age=&fl=` | PIREP/AIREP points. `bbox` `minLat,minLon,maxLat,maxLon` (AWC order, default `20,-130,55,-60`, rounded outward to whole degrees, must satisfy −90 ≤ minLat < maxLat ≤ 90, −180 ≤ minLon < maxLon ≤ 180); `age` 1–6 h (default 2); `fl` `FL340`/`340` (0–600), filters after the cache to reports whose FL or reported turbulence/icing layer is within ±2000 ft (`metadata.fl_filter`) |
| `GET /api/advisories?type=sigmet\|isigmet\|gairmet` | US SIGMETs (`airsigmet`; base/top FL from feet), international SIGMETs (`AREAS` → MultiPolygon), G-AIRMETs (`LINE` → LineString, `FZL`/`SFC` levels). Default `sigmet` |
| `GET /config.js` | `web/config.local.js` if present, otherwise a stub (`no-store`) |
| `GET /docs`, `/redoc`, `/openapi.json` | FastAPI's generated API docs; 404 with `WOGM_DOCS=0` |
| `GET /` and other paths | Static files from `web/`, incl. the embedding examples at `/examples/*.html` |

### Status codes

| Code | Meaning | Raised by |
|---|---|---|
| 400 | Malformed request | Unknown tile layer (`/tiles`); malformed `Host` header on `/tilejson` without `WOGM_PUBLIC_URL`; CORS preflight for a method other than GET/HEAD or a non-safelisted header; bad `run` format or cycle; `level` on a surface layer; bad `bbox`/`fl`; `age` outside 1–6; unknown advisory `type` |
| 404 | Not available here | Unknown layer (`/tilejson`); tile `z/x/y` out of range; `fhr`/level not offered; run outside the served window; run missing upstream (`RunNotFound`); unknown legend layer or source; docs routes with `WOGM_DOCS=0` |
| 422 | FastAPI validation | Non-integer path/query values (e.g. `age=1.5`) |
| 429 | This client is over its limit | `limits.ClientLimited` (tile bucket incl. `/tilejson`, cold-tile or AWC API bucket); `Retry-After`; nothing was sent upstream |
| 502 | Upstream failed | Field download/decode error; AWC error without a stale copy |
| 503 | Server-wide shortage | `limits.UpstreamBusy` (NOMADS/AWS budget, download slot): `Retry-After`. AWC guard exhausted without a stale copy, or latest run unknown with nothing cached: **no** `Retry-After` |

The 429/503 bodies are `{"detail": "rate limit: … retry in N s"}` and
`{"detail": "upstream busy: … retry in N s"}`.

### Cache-Control (M6)

| Response | `Cache-Control` | Constant |
|---|---|---|
| `/tiles/…` `latest` / explicit run | `public, max-age=600` / `86400` | inline in `app.tile` |
| `/tilejson/…` `latest` / explicit run | `public, max-age=300` / `3600` | `CACHE_TILEJSON_LATEST`, `CACHE_TILEJSON_RUN` |
| `/api/layers`, `/api/layers/{name}/legend` | `public, max-age=3600` | `CACHE_METADATA` |
| `/api/pireps`, `/api/advisories` (success only) | `public, max-age=300` | `CACHE_AWC` |
| `/config.js` | `no-store` | – |
| `/api/runs/latest`, static files, docs, every error | none | – |

A `latest` TileJSON names a concrete run, which stays in the served window for hours, so 5 min
is safe.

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
| `run` | Cycle `YYYYMMDDHH` or `latest` | GFS: HH ∈ 00/06/12/18, newest 4 cycles. DAFS: any hour, newest 6 cycles (and within NOMADS retention, ~2 days) |
| `fhr` | Forecast hour, integer without padding | per layer, see above |
| `z/x/y` | **XYZ** (Google/OSM) addressing, y = 0 at the north edge | z 0–7 |
| `level` | Query parameter, flight level `FLnnn` | only for layers with `levels`; omitted → `default_level` |

- The front-end requests tiles with the explicit run id from `/api/runs/latest`
  (one run per page load per source). `latest` URLs still work.
- `/tilejson/{layer}.json` (M6) returns the same template with the run already resolved,
  e.g. `http://127.0.0.1:8000/tiles/gtg_edr/2026121122/1/{z}/{x}/{y}.png?level=FL340`. Its base
  is `WOGM_PUBLIC_URL`, else the request scheme + validated `Host` header + ASGI `root_path`.
- The legacy system used **TMS** rows (y flipped: `2^z - 1 - y`) and file names
  like `<product>_tile_x_<x>_y_<y>_z_<z>.png`. The new scheme does not.
- Leaflet upscales the overlay beyond z7 (`maxNativeZoom: 7`; basemap to z12). The Google
  front-end wraps `x` across the antimeridian and hides the overlay above z7.

## Disk caches and pruning

All under `WOGM_DATA_DIR` (default `<repo>/data`, git-ignored):

```
data/gfs/<run>/<VAR>_<levelslug>_f<FFF>.grib2          e.g. data/gfs/2026121012/TMP_2m_f024.grib2
data/gfs/<run>/manifest.json                           {run, fhrs, fields}, written by the GFS CLI
data/dafs/<run>/<product>_<VAR>_FL<nnn>_f<FFF>.grib2   e.g. data/dafs/2026121018/gtg_EDPARM_FL340_f001.grib2
data/tiles/<cache_name>/<run>/<fhr>/<level|sfc>/<z>/<x>/<y>.png
```

`<cache_name>` is `Layer.cache_name()`: the layer name, plus `@` and the edge mask when one is
set (`<side initial><cells>`). Today: `t2m`, `ifi_prob`, `ifi_sev`, `gtg_edr@e12`
(`gtg_edr` with `WOGM_GTG_EAST_EDGE_MASK=0`). `latest` is resolved to a concrete run before
caching. Tiles are not invalidated when a layer's colours change; clear
`data/tiles/<cache_name>/` in that case. AWC responses are cached **in memory only**.

### Pruning (`wogm/cache.py`, M8b)

| Cache | Files | Cap |
|---|---|---|
| tiles | everything under `data/tiles/` | `WOGM_TILE_CACHE_MB` (2048) |
| GRIB | everything under `data/gfs/` and `data/dafs/` together | `WOGM_GRIB_CACHE_MB` (3072) |

Sizes are allocated bytes (`st_blocks × 512`; on Windows the size rounded up to 4 KiB), so the
cap also holds for `du`. Other directories under the data dir are not counted or touched.

**When.** `cache.Pruner`, a daemon thread started and stopped by the FastAPI lifespan: once at
startup, then every 600 s or after 500 `note_new_file()` calls (each tile write and field
load), whichever comes first. It never runs on a request thread or under a field lock. A
cache can exceed its cap between passes. CLI: `python -m wogm.cache prune|du`.

**Order.** Only if a cache is above 90 % of its cap; each phase stops as soon as it is at or below 90 %:

1. Files of runs **outside the served window** (per source; newest run = the newer of the
   server's discovered latest run and the newest run id on disk; run dirs more than one cycle
   in the future are ignored, so a stray dir cannot expire everything), plus tile dirs of
   **stale variants** of known layers (e.g. pre-mask `gtg_edr/`), oldest mtime first.
2. All remaining files, oldest mtime first, except `manifest.json`.

Unknown tile dirs are pruned by age only (phase 2). The CLI has no discovered run, so its
window is anchored on the newest run on disk.

**Safety.**

- Every delete is re-checked with `resolve()` to lie inside the data dir; `..` escapes are refused.
- Symlinks and Windows junctions are never followed or deleted; a cache root that is itself a
  link is skipped (reported as `skipped:` by the CLI).
- `*.part` files (in-progress downloads and tile writes) younger than 1 h are kept.
- Files that vanish or are locked (Windows) are skipped and retried next pass.
- Empty dirs are removed only if this pass emptied them or they are older than 60 s.
- Readers tolerate pruning: a tile read error re-renders, a GRIB `FileNotFoundError` re-fetches once.

## Configuration

Environment variables (all `WOGM_*`, read once at import; invalid values stop the server):
see the complete table in the README, [Configuration](../README.md#configuration). Summary:
`WOGM_DATA_DIR` (`wogm/gfs.py`); in `wogm/config.py`: `WOGM_KEEP_RUNS_GFS|DAFS|GTGN`,
`WOGM_NOMADS_PER_MIN`, `WOGM_AWS_PER_MIN`, `WOGM_MAX_CONCURRENT_DOWNLOADS`,
`WOGM_GTG_EAST_EDGE_MASK`, `WOGM_TILE_CACHE_MB`, `WOGM_GRIB_CACHE_MB`,
`WOGM_TILE_RATE_PER_MIN`, `WOGM_TILE_BURST`, `WOGM_COLD_TILE_PER_MIN`,
`WOGM_API_RATE_PER_MIN`, `WOGM_TRUST_PROXY`, `WOGM_DOCS`, `WOGM_CORS_ORIGINS` (M6,
`parse_cors_origins`), `WOGM_PUBLIC_URL` (M6, `parse_public_url`). No `.env` file is read
(`.env.example` *planned* M8). Tests override `config.settings` with `Settings(...)` or
`config.from_env({...})`, so code reads `config.settings.<name>` at call time.

Other settings (code constants and the browser config):

| Setting | Where | Default | Effect |
|---|---|---|---|
| `download_wait_s`, `prune_interval_s`, `prune_every_files`, `max_tracked_clients` | `wogm/config.py` `Settings` (no env var) | 15 s, 600 s, 500, 10 000 | Slot wait before 503; pruner cadence; LRU bound of client buckets |
| `--host`, `--port`, `--workers` | `uvicorn` CLI | `127.0.0.1:8000`, 1 | Bind address; keep one worker |
| `MAP_PROVIDER` | `web/config.local.js` | `""` → Google if a key is set, else Leaflet | Basemap |
| `MAPS_API_KEY` | `web/config.local.js` | `""` | Google Maps key (Google mode only) |
| `MAP_ID` | `web/config.local.js` | `""` | Optional Google Map ID |
| `MAX_ZOOM = 7` | `wogm/app.py` (and `web/main.js`) | 7 | Highest zoom rendered |
| `LATEST_TTL_S = 600` | `wogm/app.py` | 600 s | Latest-run discovery cache per source |
| `FIELD_CACHE_BYTES` | `wogm/app.py` | 200 MiB | In-memory field cache bound |
| `GZIP_MIN_BYTES`, `SECURITY_HEADERS` | `wogm/app.py` | 1000, nosniff + Referrer-Policy | Middleware |
| `CORS_PATH_PREFIXES`, `CORS_METHODS`, `CORS_EXPOSE_HEADERS`, `CORS_MAX_AGE_S` | `wogm/app.py` | `/tiles/`, `/tilejson/`, `/api/`; GET, HEAD; `X-WOGM-Run`, `Retry-After`; 600 s | CORS scope when `WOGM_CORS_ORIGINS` is set |
| `CACHE_AWC`, `CACHE_METADATA`, `CACHE_TILEJSON_LATEST`, `CACHE_TILEJSON_RUN` | `wogm/app.py` | 300, 3600, 300, 3600 s | `Cache-Control` of JSON responses |
| `DEFAULTS`, `FALLBACK_API`, `OSM` | `web/examples/common.js` | `gtg_edr` FL340 f1; `http://127.0.0.1:8000`; OSM tiles | Example pages (basemap dev-only) |
| `PRUNE_TARGET`, `PART_GRACE_S`, `DIR_GRACE_S` | `wogm/cache.py` | 0.9, 3600 s, 60 s | Pruning target and grace periods |
| `MANIFEST_MAX_AGE` | `wogm/sources.py` | 48 h | GFS manifests of older runs are ignored |
| `GFS_FHRS`, `DAFS_GTG_FHRS`, `DAFS_IFI_FHRS` | `wogm/sources.py` | 0–48:3, 0–18, 1–18 | Forecast hours |
| `AWS_BASE`, `NOMADS_FILTER`, `USER_AGENT`, `TIMEOUT` | `wogm/gfs.py` | see [DATA_SOURCES](DATA_SOURCES.md), 20 s | GFS endpoints |
| `NOMADS_BASE`, `PRODUCTS`, `VAR_ALIASES`, `USER_AGENT`, `TIMEOUT` | `wogm/dafs.py` | see [DATA_SOURCES](DATA_SOURCES.md), 30 s | DAFS endpoints, products (incl. `grid` id), idx names |
| `TTL_S`, `CLOSED_TTL_S`, `CLOSED_AFTER_S`, `WINDOW_MIN` | `wogm/awc.py` | 300 s, 3600 s, 600 s, 30 min | AWC cache TTLs and PIREP windows |
| `MAX_UPSTREAM_PER_MIN`, `STALE_MAX_S`, `MAX_CACHE_ENTRIES`, `TIMEOUT`, `PIREP_FETCH_WORKERS` | `wogm/awc.py` | 20, 3600 s, 128, 10 s, 4 | AWC guard, stale fallback, cache bound, parallel windows |
| `CONUS_BBOX`, `DEFAULT_AGE_H`, `MAX_AGE_H`, `FL_TOLERANCE` | `wogm/awc.py` | `20,-130,55,-60`, 2, 6, 20 (±2000 ft) | `/api/pireps` defaults |
| `REFRESH_MS`, `PIREP_ICON_SIZE` | `web/overlays.js` | 5 min, 16 px | Overlay auto-refresh, icon size |
| `SLIDER_COMMIT_MS` | `web/main.js` | 250 ms | Forecast slider debounce |
| Layer definitions | `wogm/layers.py` `LAYERS` | 4 layers | Source, record, levels, fhrs, colours, legend, opacity, attribution, edge mask |

The OSM basemap URL is hard-coded in `web/main.js` and `web/examples/common.js` (configurable
basemap *planned* M8).

### GFS manifest caveat

`latest_run_info` prefers a local `data/gfs/<run>/manifest.json` (written by
`python -m wogm.gfs fetch`) while that run is younger than 48 h, before asking upstream. A
pre-fetched manifest therefore **pins GFS "latest"** to its run, and the run window is counted
back from it: newer upstream GFS runs answer 404 until the manifest ages out (seen in M8a:
manifest run `2026121012` made newer runs fall outside the window). Delete the manifest to
return to discovery. Preferring discovery when it is newer is a follow-up for M8.

## Modules

| Module | Key functions |
|---|---|
| `wogm/config.py` | `Settings` (frozen, `keep_runs(source)`), `env_int`, `env_bool`, `valid_host`, `parse_cors_origins`, `parse_public_url`, `from_env`, `describe` (startup log lines), `settings` |
| `wogm/limits.py` | `KeyedLocks`, `UpstreamBudget`, `UpstreamBusy`, `DownloadSlots`, `ClientLimiter`, `ClientLimits`, `ClientLimited`, `client_ip`, `NOMADS`/`AWS`/`DOWNLOADS`/`CLIENTS`, `reset`, `budget_for_host`, `charge_request`, `EVENT_HOOKS` |
| `wogm/cache.py` | `scan_tiles`, `scan_grib`, `cache_sizes`, `windows`, `prune_tiles`, `prune_grib`, `prune`, `PruneResult`, `Pruner`, CLI `main` (`prune`, `du`) |
| `wogm/gfs.py` | `DATA_DIR`, `latest_run`, `parse_idx`/`IdxEntry`, `find_entry`, `fetch_field`, `open_field`, `RunNotFound`, `parse_fhrs`, manifest helpers, `local_runs`, CLI `main` |
| `wogm/dafs.py` | `PRODUCTS`, `VAR_ALIASES`, `grib_url`/`idx_url`, `latest_run`, `latest_complete_run`, `fl_to_level_m`, `find_level`, `find_column`, `fetch_field`, `open_field`, `local_runs`, CLI `main` |
| `wogm/awc.py` | `AwcClient` (`get`, cache, guard, single-flight), `client`, `parse_bbox`, `parse_fl`, `pirep_windows`, `pireps`, `advisories`, normalisers, `to_feature_collection`, `overlaps_fl`/`filter_fl`, `AwcError`, `AwcRateLimited` |
| `wogm/sources.py` | `Source` (`validate_run`, `allowed_runs`, `latest_run`, `manifest_run`, `local_runs`), `SOURCES` (`gfs`, `dafs`) |
| `wogm/grids.py` | `bilinear`, `nearest`, `sample_latlon`, `ProjectedGrid`, `projected_grid`, `projected_sampler`, `edge_mask_outside`, `sample_projected`, `sample`, `KNOWN_GRIDS`, `grid_border_lonlat` (TileJSON bounds), `tile_intersects_grid`, `matches_known_grid` |
| `wogm/layers.py` | `Layer` (`edge_mask`, `cache_name`, `to_dict`), `LAYERS`, `legend`, `flight_levels`, transforms, `GTG_EAST_EDGE_MASK_CELLS` |
| `wogm/render.py` | `tile_bounds`, `tile_lonlat`, `colorize`, `encode_png`, `empty_png` (out-of-domain tiles), `render_tile` |
| `wogm/app.py` | `SecurityHeadersMiddleware`, `OptInCORSMiddleware`, `client_id`, `latest_run_info`, `load_field`, `get_field`, `transparent_png`, `layer_grid`, `TileTarget`, `resolve_target` (shared `/tiles` + `/tilejson` validation and run window), `public_base_url`, `layer_bounds`, `tilejson_doc`, `pruner`, routes above |

## Front-end

Plain ES modules, no build step, no npm.

| File | Role |
|---|---|
| `web/main.js` | Loads `/api/layers`, builds the layer/level selectors, forecast slider, opacity slider and legend; resolves `/api/runs/latest?source=` once per source; URL sync (`history.replaceState`); Leaflet and Google map adapters (tiles + overlay features) |
| `web/overlays.js` | Map-independent overlay controller: toggles, fetch + 5 min auto-refresh + Refresh button, status line, FL filter, PIREP icon/rank/severity mapping, hazard colours, popups built with `textContent` only |
| `web/util.js` | Pure helpers without DOM (unit-tested with Node): run/valid-time formatting, `fhrIndexForValid`, `panelCollapsed`, `parseOpacity`, `debounce` |
| `web/index.html`, `web/style.css` | Panel (collapsible), overlay fieldset, symbol key, legend, disclaimer; narrow-screen layout below 600 px |
| `web/img/pirep-*.svg` | 8 PIREP icons (4 turbulence, 4 icing), stroke = legend bin colour |
| `web/examples/` | Stand-alone embedding pages (M6), not used by the main front-end: `maplibre.html`, `openlayers.html`, `leaflet.html`, shared `common.js`. See [EMBEDDING](EMBEDDING.md#example-pages-webexamples) |

Behaviour:

- **Layer switch** keeps the valid time: the new layer's run is resolved first, then
  `fhrIndexForValid` picks the fhr whose run + fhr is nearest to the previous valid time
  (a note appears when there is no exact match). The level is kept if offered, else the
  layer's `default_level`. Opacity resets to the layer's `alpha` unless pinned (`opacity=` in
  the URL, or the user moved the opacity slider). Stale switch responses are ignored.
- **Slider**: `input` updates labels only; tiles and URL update on `change` or after 250 ms
  without input (`SLIDER_COMMIT_MS`). Arrow keys and PageUp/PageDown go through the same debounce.
- **Panel**: `panel=0|1` > `localStorage["wogm.panel"]` > collapsed when `innerWidth < 600`.
- **Overlays** always request the default `/api/pireps` (CONUS, 2 h), with `fl=` when the
  FL filter is on and the tile layer has a level. Status shows the count plus
  "(a time window hit the AWC 400 cap; its oldest reports are missing)" when `truncated`,
  "(incomplete, some time windows failed)" and "(stale)".
- **Rate limits**: a tile answered with 429 stays missing; Leaflet does not retry it, and
  requests Leaflet cancels still cost tokens. With the default tile limits a 4K page load,
  fast zoom/pan and hour-by-hour slider stepping produced no 429 (WORKLOG M8b).
- **Leaflet** (default): Leaflet 1.9.4 from unpkg with SRI, OSM basemap, `L.geoJSON` per
  overlay (PIREP markers above polygons, severe on top), attribution per source plus AWC,
  `keyboard: false` so the arrow keys step the forecast hour.
- **Google** (optional, UNVERIFIED): dynamic `importLibrary` loader (`v=weekly`),
  `ImageMapType` overlay rebuilt on every selection change, `maxZoom` 7 with a notice above
  it, one `google.maps.Data` layer per overlay with a shared `InfoWindow` (no dashed lines),
  NOAA/AWC attribution as a custom control.

The initial view is CONUS at z4 for DAFS layers and the world at z2 otherwise.

## Remaining limits

The round-2 security findings on the run window, global download lock, out-of-domain loads,
unbounded disk use, missing per-client limits, gzip, headers and `/docs` are addressed by
M8a/M8b (above). Still open:

| Issue | Status |
|---|---|
| No TLS, no auth | Use a TLS reverse proxy; auth not planned |
| All limits, caches and the pruner are per process | Run one worker; a shared (Redis) limiter is out of scope |
| No Content-Security-Policy | Later, with the hosting setup |
| `<img>` tiles can be hot-linked by any site | CORS cannot prevent it; per-client limits apply. No API keys (out of scope) |
| A `latest` TileJSON kept open for hours points at a run that leaves the window (tiles 404) | Clients should re-read the TileJSON |
| OSM basemap unsuitable for real traffic | Configurable basemap *planned* M8 |
| Leaflet does not retry tiles after 429 | Front-end follow-up (WORKLOG M8b) |
| GFS manifest can pin "latest" for up to 48 h | See [GFS manifest caveat](#gfs-manifest-caveat) |
| FastAPI's thread pool can fill with requests waiting for one cold field or a download slot | Open (WORKLOG M8a). Mitigated by the per-client buckets, the upstream timeouts (20/30 s) and the 15 s slot wait |
