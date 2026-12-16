# Changelog

One entry per completed milestone (source: `harness/WORKLOG.md`). Newest first.

## [Unreleased]

Planned (round-3 plan), in this order: **M4b** GTG-N 15-minute nowcast layer · **M7**
open verification of DAFS GTG/IFI (and GTG-N) against PIREPs · **M4** GFS flight-level wind
and temperature · **M8** scheduled ingest, configurable basemap, container. Optional
**M7x**: global GFS GTG-style diagnostic as a labelled comparison product.

- Docs for M6: new `docs/EMBEDDING.md` (TileJSON fields/defaults/errors, CORS scope and
  which libraries need it, `WOGM_PUBLIC_URL`, `Cache-Control` table, the example pages,
  SRI pins and how to update them); README features, HTTP API, "Embed in another site",
  "Deploying publicly" (`WOGM_PUBLIC_URL` in the recommended setup, hot-linking note,
  updated list of routes without per-client limits); `docs/ARCHITECTURE.md` (data flow,
  middleware, routes, Cache-Control, modules); `docs/DEVELOPMENT.md` (test counts, M6 tests);
  `docs/DATA_SOURCES.md` (MapLibre, OpenLayers licences); `docs/img/embed-maplibre.png`.

## M6: Embeddable tile API (TileJSON, opt-in CORS, examples) (2026-12-11), commit `d2dcd9b`

- `GET /tilejson/{layer}.json?level=&fhr=&run=latest`: TileJSON 3.0.0 with one absolute tile
  URL for the **resolved** run, `minzoom` 0 / `maxzoom` 7, `bounds` from the grid outline
  (DAFS) or the Web Mercator world (GFS), `center` for regional layers, attribution with "Not
  for operational use", and `wogm:layer`, `wogm:run`, `wogm:fhr`, `wogm:level`, `wogm:valid`,
  `wogm:units`, `wogm:legend`. Defaults: the layer's default level and first forecast hour.
  Shares validation and the M8a run window with `/tiles` (unknown layer → 404 here, 400 on
  `/tiles`) and charges the per-client tile bucket. `X-WOGM-Run` header.
- Opt-in CORS (`WOGM_CORS_ORIGINS`, default off): only `/tiles/`, `/tilejson/`, `/api/`;
  GET/HEAD; no credentials; exposes `X-WOGM-Run`, `Retry-After`; outermost, so errors and 429s
  carry CORS headers. Origins are normalised and strictly validated at startup; the effective
  setting is logged.
- `WOGM_PUBLIC_URL` (not in the plan): fixed base for absolute URLs; without it the `Host`
  header is validated (400 if malformed).
- `Cache-Control`: PIREPs/advisories 5 min (success only), layers/legends 1 h, TileJSON 5 min
  (`latest`) or 1 h (explicit run).
- `web/examples/`: `maplibre.html` (MapLibre GL JS 6.22.0; ES modules fetched with
  `integrity` and run from `blob:` URLs), `openlayers.html` (ol 10.11.0), `leaflet.html`
  (Leaflet 1.9.4), shared `common.js`; `?api=`, `?layer=&level=&fhr=`; attributions
  HTML-escaped; all third-party files pinned with sha384 SRI.
- `wogm/grids.py`: `grid_border_lonlat` made public (TileJSON bounds).
- Tests: +56 pytest cases (CORS, Cache-Control, TileJSON, Host validation, settings parsing,
  SRI pinning) and 8 Node tests. Local Windows 315 passed + 3 skipped; CI run 48897927833
  green (ubuntu 316 passed, windows 318 passed); Node 16 tests.
- Verified in headless Chrome, page on `:8002`, API on `:8000`: with CORS all three pages show
  GTG FL340 tiles, 3 SIGMET polygons and the legend with no CORS errors; without CORS MapLibre
  shows no wogm tiles (WebGL fetches need CORS), Leaflet/OpenLayers still show tiles but no
  SIGMETs or legend.

## Docs (2026-12-11), commit `20cfaaf`

- Docs brought up to date with M8a/M8b: README "Deploying publicly" (replaces the
  "do not expose" warning), complete `WOGM_*` settings table, status codes, disk-cache
  pruning; `docs/ARCHITECTURE.md` limits/caches/middleware; `docs/DEVELOPMENT.md` new tests.

## M8b: Disk-cache cap, per-client rate limits, gzip, security headers (2026-12-11), commit `2813222`

- New `wogm/cache.py`: size scan of `data/tiles` and `data/gfs` + `data/dafs` (allocated
  bytes) and pruning to 90 % of the cap: first runs outside the served window and stale layer
  variants (pre-mask `gtg_edr/`), then the oldest files. Background `Pruner` thread
  (startup, every 10 min or 500 new files). CLI `python -m wogm.cache prune|du`.
  Deletes only regular files inside the data dir; never follows or deletes symlinks/junctions;
  keeps young `*.part` files and `manifest.json`.
- `wogm/limits.py`: per-client token buckets (`ClientLimiter`, LRU-bounded at 10 000 clients)
  for all tiles, cold field loads and the AWC endpoints → **429** + `Retry-After` (distinct
  from the 503 for a busy upstream). `client_ip`: `X-Forwarded-For` only with
  `WOGM_TRUST_PROXY=N` (hop count 0–5, N-th entry from the right).
- `wogm/app.py`: `GZipMiddleware` (≥ 1000 bytes, level 6, PNG excluded),
  `X-Content-Type-Options: nosniff` and `Referrer-Policy: strict-origin-when-cross-origin` on
  every response, `/docs` `/redoc` `/openapi.json` hidden with `WOGM_DOCS=0`; cached-tile
  reads and GRIB loads tolerate pruning; tile cache writes are best effort.
- New settings: `WOGM_TILE_CACHE_MB` (2048), `WOGM_GRIB_CACHE_MB` (3072),
  `WOGM_TILE_RATE_PER_MIN` (1200), `WOGM_TILE_BURST` (600), `WOGM_COLD_TILE_PER_MIN` (30),
  `WOGM_API_RATE_PER_MIN` (30), `WOGM_TRUST_PROXY` (0), `WOGM_DOCS` (1). The tile defaults
  were raised by user decision from the planned 120 burst / 600 per min, which produced 429s
  on a 4K page load, fast zoom/pan and hourly slider stepping; 600/1200 measured none.
- Tests: 259 passed + 3 skipped on Windows (symlink cases need a privilege), 260 on Linux;
  CI run 48875730752 green (ubuntu 260 passed, windows 262 passed).
- Verified: prune of a 10.7 MB tile copy with a 1 MB cap → 0.9 MB; gzip on
  `/api/advisories`; 40 SIGMET calls → 30 × 200, 10 × 429, one upstream GET.

## M8a: Single-flight downloads and bounded upstream traffic (2026-12-11), commit `0764e34`

- New `wogm/config.py`: frozen `Settings` from `WOGM_*` env vars with bounds
  (`WOGM_KEEP_RUNS_GFS` 4, `_DAFS` 6, `_GTGN` 8, `WOGM_NOMADS_PER_MIN` 60,
  `WOGM_AWS_PER_MIN` 120, `WOGM_MAX_CONCURRENT_DOWNLOADS` 4; `WOGM_GTG_EAST_EDGE_MASK`
  moved here). `WOGM_DATA_DIR` stays in `wogm/gfs.py`.
- New `wogm/limits.py`: per-key single-flight locks, sliding-window NOMADS/AWS budgets charged
  per HTTP request by an httpx hook, bounded download slots (wait 15 s). Exhaustion → **503**
  + `Retry-After`.
- `wogm/app.py`: no global lock during I/O (a warm tile during a cold download ~0.03 s, was
  ~0.6 s); explicit runs outside the newest N cycles → **404** "outside the served window"
  before any download; tiles outside the DAFS grid → transparent PNG without a field load
  (`grids.tile_intersects_grid`, `KNOWN_GRIDS`), not written to disk.
- `wogm/awc.py`: single-flight per (endpoint, params); PIREP windows fetched concurrently
  (cold load 0.64 s, was 5.4 s), still 4 upstream requests.
- Upstream timeouts lowered: GFS 30 → 20 s, DAFS 60 → 30 s.
- `web/overlays.js`: truncation status now reads "(a time window hit the AWC 400 cap; its
  oldest reports are missing)".
- Tests: 227 (was 186).
- Known caveat: a pre-fetched GFS manifest younger than 48 h pins "latest" and so narrows the
  run window (newer upstream runs → 404 until it ages out).

## Docs (2026-12-11), commit `139d6e6`

README, CHANGELOG and `docs/` brought up to date through M5c (PIREP windows, GTG east-edge
mask, `eccodeslib` on Linux/macOS, URL parameters, 186 tests).

## M5c: PIREP window splitting, GTG east-edge mask, Linux ecCodes for CI (2026-12-11), commit `157e9a1`

- `wogm/awc.py`: `/api/pireps` now fetches fixed, :00/:30-aligned windows instead of one
  request: the open half hour (end may lie in the future), `2·age − 2` closed half hours and
  one closed hour at the old end, so `2·age` upstream requests (4 for the default 2 h).
  Merge, de-duplicate by `(obsTime, lat, lon, rawOb)`, clip to `[now − age, now]`.
  Closed windows (ended > 10 min ago) are cached 1 h, the open one 5 min.
  New `metadata.window`, `metadata.windows[]` (per-window count / truncated / closed /
  cached / error) and `metadata.incomplete`; `truncated` is true if any window hit 400.
  A failed window is logged and skipped. Cache bound 64 → 128 entries.
- `wogm/layers.py`, `wogm/grids.py`, `wogm/render.py`: `Layer.edge_mask_cells` /
  `edge_mask_sides`; `gtg_edr` masks **12 cells on the east edge** (configurable with
  `WOGM_GTG_EAST_EDGE_MASK`, 0–200), applied in grid-index space; `edge_mask` in `/api/layers`.
- `wogm/app.py`: the tile cache dir is `Layer.cache_name()` (`data/tiles/gtg_edr@e12/…`),
  so tiles rendered with another mask are never reused. Old `data/tiles/gtg_edr/` is orphaned.
- `web/overlays.js`: status shows "(incomplete, some time windows failed)".
- `pyproject.toml` / `uv.lock`: `eccodeslib==2.50.0.34` on non-Windows platforms (the Linux/macOS
  `eccodes` wheel is pure Python); fixes `Cannot find the ecCodes library` on the Ubuntu runner.
- Tests: 186 (was 173).
- Verified: a 2 h request covers the full window (362 reports in 4 windows, 4 upstream GETs
  for two identical requests); masked tile columns have alpha 0. **Not verified:** a count
  above 400 (only quiet hours tested). GitHub CI run 48817014940 on this commit: green on
  `ubuntu-latest` and `windows-latest` (186 passed each, ruff clean).

## M5b: Overlay and slider UX fixes; round-3 plan; CI action pin (2026-12-10), commit `be3a936`

- PIREP icons redrawn: 16 px, hollow, stroke colour = the matching `gtg_edr` / `ifi_sev` legend
  bin colour, new `pirep-turb-extreme.svg` and `pirep-ice-trace.svg`. The front-end maps
  turbulence `EXTM` → extreme and icing `TRC` → trace. Symbol key with 8 icons and
  "same colour = same category as the tile legend".
- Collapsible panel (`panel=0|1`, `localStorage`, collapsed by default below 600 px); disclaimer
  moved on narrow screens so it no longer overlaps the attribution.
- Layer switch keeps the valid time (nearest fhr of the new run), shows "Run … · Valid …",
  resets opacity to the layer's `alpha` unless pinned (`opacity=` or the opacity slider), and
  falls back to the layer's `default_level`.
- Forecast slider debounced: labels on `input`, tiles on `change` or after 250 ms idle.
  A drag f001 → f013 downloads 2 DAFS fields instead of 13.
- `flfilter=1` is written to the URL only while the filter applies.
- New `web/util.js` (pure helpers), Node unit tests `tests/web/*.test.mjs` (8) run by
  `tests/test_web_js.py` when Node 22+ is present; `tests/test_web_assets.py` checks icon colours
  against `wogm.layers`.
- CI: `astral-sh/setup-uv` pinned to `v10.4.2`, `actions/setup-node@v7.2.0` with Node 24.
- `harness/PLAN.md`: round-3 plan (M5b, M5c, M8a, M8b, M6, M4b, M7, M4, M8).
- Tests: 173 (was 160) + 8 Node tests.

## Round-2 evaluation (2026-12-10), commit `a0a1949`

Not a milestone. `harness/EVALUATION.md`: market re-check (no open GTG/IFI tile service found;
Jetcalm and NOAA's ArcGIS services overlap other parts), interactive UI check, and a security
review for public hosting (unbounded downloads and tile cache, global download lock). It led to
M5b, M5c and the M8a/M8b hardening milestones.

## M5: AWC PIREPs and SIGMET / G-AIRMET overlays (2026-12-10), commit `df83194`

- New `wogm/awc.py`: AWC Data API client with a generic User-Agent, 10 s timeout, cache per
  (endpoint, params) with a 5 min TTL, one in-flight upstream request per endpoint, own guard
  of 20 upstream requests/min, stale copy up to 1 h on errors. Normalises PIREPs, US SIGMETs,
  international SIGMETs and G-AIRMETs to GeoJSON with a `metadata` member.
- New endpoints `GET /api/pireps?bbox=&age=&fl=` and `GET /api/advisories?type=`.
  400 for bad parameters, 502 for AWC errors without a cache, 503 when the own budget is spent.
- New `web/overlays.js`: four overlay toggles, 5 min auto-refresh, status line, FL filter
  (±2000 ft of the tile layer's level), text-only popups, URL parameters `overlays=` and
  `flfilter=1`. Leaflet and Google (`google.maps.Data`, UNVERIFIED) adapters in `web/main.js`.
- Self-made PIREP SVG icons in `web/img/`.
- `.gitattributes`: `* text=auto eol=lf`, binaries marked; 38 legacy files renormalised to LF.
- Tests: 160 (was 123), incl. recorded AWC fixtures; `tests/conftest.py` blocks AWC network access.

## Docs (2026-12-10), commit `0edd59c`

README, CHANGELOG and `docs/` brought up to date through M4a.

## M4a: NOAA DAFS GTG v4 turbulence and IFI icing tiles over CONUS (2026-12-10), commit `0cbf84e`

- New `wogm/dafs.py`: NOMADS DAFS ingest by `.idx` byte range (one record,
  about 1 MB; a Range-ignoring full-file response is refused), flight-level → metres
  matching within 1 m, eccodes reader that attaches the GRIB grid keys, CLI
  `python -m wogm.dafs fetch`. A missing idx (404) raises `RunNotFound` → HTTP 404.
- New `wogm/grids.py`: lat/lon sampler (moved from `render.py`) and a projected
  sampler built with pyproj from GRIB keys (Lambert conformal CONUS; polar
  stereographic AK). Bilinear or nearest, NaN outside the grid.
- New layers: `gtg_edr` (EDPARM, FL010–FL450, AWC GFA medium-aircraft bins
  0.15/0.20/0.44/0.79), `ifi_prob` (ICPRB as %, < 5 % transparent), `ifi_sev`
  (codes 1–4 trace/light/moderate/severe, nearest-neighbour).
- `dafs` source: hourly cycles; `latest` = newest cycle with GTG and IFI f018.
- App: DAFS routing, field cache bounded by bytes (200 MB, LRU); out-of-domain
  tiles are transparent 200 PNGs and are cached.
- Front-end: layer selector, in-place layer switching, attribution per source
  ("NOAA/NWS DAFS (GTG v4, IFI v2)"), CONUS initial view for DAFS layers, binned legends with labels.
- New dependency `pyproj==3.8.0`.
- Tests: 123 (was 70), incl. real DAFS idx fixtures and grid corner checks.
- Verified: live fetch of a 1.06 MB record, in-domain/out-of-domain tiles,
  IFI f000 → 404, headless screenshots aligned with coastlines. Google mode UNVERIFIED.
  Not done (stretch): Alaska IFI layer, GTG CAT/MWT/CIT components, column-max EDR, SLD.

## M3: Forecast-hour slider, legend, per-layer metadata (2026-12-10), commit `43d3af9`

- `gfs.py`: `fetch --fhrs 0-48:3`, run manifest `data/gfs/<run>/manifest.json`.
- New `wogm/sources.py`: per-source run rules and latest-run discovery.
- `/api/runs/latest?source=` (manifest < 48 h → discovery → local cache),
  `/api/layers/{name}/legend`, optional `?level=` on tiles (400 on surface
  layers, 404 for unknown levels), cache path gains a level segment (`sfc` for surface).
- `t2m` serves f000–f048 every 3 h.
- Front-end: forecast slider with UTC valid time, opacity, legend, arrow keys,
  `?layer=&fhr=&level=` URL parameters, footer "Not for operational use. Data: NOAA."
- Google mode: NOAA attribution control; overlay capped at z7 with an on-page notice.
- Tests: 70 (was 41).

## M2b: Tooling and small API fixes (2026-12-10), commit `f3d8934`

- ruff 0.17.6 (`E,F,I,UP,B`, line length 110, `legacy/` excluded); code reformatted (line wraps only).
- `.github/workflows/ci.yml`: ruff + pytest on `ubuntu-latest` and `windows-latest`
  (CI run UNVERIFIED until pushed).
- Test client uses `httpx2` (Starlette deprecation warning gone).
- A GFS run missing on both AWS and NOMADS raises `RunNotFound` → HTTP 404
  (other upstream errors stay 502).
- Tests: 41 (was 33).

## M2: Archive legacy code, MIT licence, provider-neutral wording (2026-12-10), commit `2aa685e`

- All 2015 code moved to `legacy/` with `git mv` (307 files, history kept);
  macOS `._*` files and one `.orig` backup deleted. New `legacy/README.md` maps
  each legacy part to its replacement.
- `LICENSE`: MIT, `Copyright (c) 2015-2026 Huang Wei`; `pyproject.toml` declares it.
- Provider-neutral wording in `pyproject.toml`, the FastAPI description, the page
  title and code comments. The `/config.js` stub gains `MAP_PROVIDER`.
- `.gitignore`: `**/weatherongooglemap-*.json`, `._*`, `.DS_Store`.
- `docs/img/screenshot.png` added (Leaflet + OSM headless screenshot).

## M1a: Free map mode (Leaflet + OpenStreetMap) (2026-12-09), commit `ce4c8e1`

- Added `MAP_PROVIDER` (`"leaflet"` | `"google"`). The default is Google when
  `MAPS_API_KEY` is set, otherwise Leaflet 1.9.4 (unpkg, SRI-pinned) with the OSM basemap.
- The GFS overlay uses `maxNativeZoom: 7` (upscaled beyond) and the layer opacity,
  with NOAA GFS + OSM attribution.
- `web/style.css`: the panel and message sit above Leaflet panes.
- The `/config.js` stub warning now mentions the free basemap.
- Verified: 33 tests pass. A headless Chrome screenshot shows the overlay aligned with
  OSM coastlines. **Google mode is still unverified in a browser.**

## M1: GFS 2 m temperature tiles served locally (2026-12-09), commit `ce4c8e1`

- New Python 3.12 package `wogm` (uv, exact pins, `uv.lock`):
  - `gfs.py`: latest-run discovery on AWS, `.idx` parsing, single-record Range
    download with NOMADS fallback, cfgrib reader, CLI `python -m wogm.gfs fetch`.
  - `layers.py`: layer registry with `t2m` (K → °C, −40..40, `RdYlBu_r`, opacity 0.6).
  - `render.py`: XYZ Web Mercator tile math, bilinear sampling with dateline
    wrap, RGBA PNG output (NaN transparent).
  - `app.py`: FastAPI with `/api/layers`, `/api/runs/latest`,
    `/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` (disk cache), `/config.js`, static `web/`.
- New front-end in `web/` (ES module, Google dynamic `importLibrary` loader,
  `ImageMapType` overlay, key from git-ignored `web/config.local.js`).
- Tests: 33 offline pytest tests with a real idx fixture.
- `googlemap.key` untracked and git-ignored. `.gitignore` covers `.env`,
  `web/config.local.js`, `data/` and Python caches.
- Old Flask stub moved: `app.py` → `legacy/app.py`.
- Verified: fetch writes `data/gfs/<run>/TMP_2m_f000.grib2` (~0.9 MB), and the tile endpoint
  returns `200 image/png` at 256×256 RGBA. The browser check was deferred (no key) and then
  done for Leaflet in M1a.
