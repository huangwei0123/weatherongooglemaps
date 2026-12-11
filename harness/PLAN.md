# Re-activation plan (round 3, 2026-12-10)

## Summary
- DONE and committed: M1/M1a (`ce4c8e1`), M2 (`2aa685e`), M2b (`f3d8934`), M3 (`43d3af9`), M4a (`0cbf84e`), M5 (`df83194`), M5b (`be3a936`), M5c (`157e9a1`); docs current through M5c (`139d6e6`), round-2 evaluation `a0a1949`. 186 offline tests pass at M5c (227 after M8a); CI verified green on Ubuntu + Windows (run 48817014940); Google mode stays UNVERIFIED (no key).
- M8a DONE (`0764e34`, CI green). M8b DONE (259 tests). Tile limit defaults set by user decision 2026-12-11 to `WOGM_TILE_BURST=600`, `WOGM_TILE_RATE_PER_MIN=1200` (plan values 120/600 measured 429s on 4K load, fast zoom/pan, slider stepping; see WORKLOG M8b).
- Pitch narrowed per the evaluation: **open, self-hosted NOAA 3 km turbulence and icing tiles (DAFS GTG, IFI, GTG-N) plus open PIREP verification of those products.** No new generic overlays; the global GFS diagnostic is proposed for dropping (Jetcalm already does it openly).
- Order: M5b (UI fixes) → M5c (PIREP window, GTG edge mask) → M8a (single-flight + download bounds) → M8b (cache cap, per-client limits, gzip) → M6 (embeddable API) → M4b (GTG-N) → M7 (DAFS/GTG-N vs PIREP verification) → M4 (FL winds/temp) → M8 (ingest loop, container).
- GTG-N verified read-only today: 51 EDPARM levels on the exact DAFS CONUS grid, no `.idx`, HTTP Range and multipart ranges work, so a header walk of about 15 KB indexes a file. AWC `pirep?date=` works and reaches at least 9 days back.
- Six user decisions, all with defaults that apply if the user says nothing: push for CI, hosting intent, drop the GFS diagnostic, CORS default, M8a limits, and the order/splits.

## Inventory

Re-checked 2026-12-10 against `reactivate/M5` @ `a0a1949` (clean).

| Component | Tech | Deps | Runs today? | Action |
|---|---|---|---|---|
| `wogm/` (gfs, dafs, sources, grids, layers, render, awc, config, limits, cache, app) | Python 3.12, uv, FastAPI 0.166 / Starlette 1.10, xarray/cfgrib/eccodes, pyproj 3.8, numpy, matplotlib, Pillow, httpx | AWS `noaa-gfs-bdp-pds`, NOMADS (GFS fallback, DAFS), AWC Data API | **Yes**: 262 tests at M8b (CI green on Ubuntu + Windows), ruff clean, fresh clone OK (evaluator, rows 1–13) | Extend: M6, M4b, M7, M4, M8 |
| `web/` (index.html, main.js, overlays.js, style.css, img/*.svg) | ES modules; Leaflet 1.9.4 + OSM default; Google `importLibrary` optional | OSM tiles (dev only), Google Maps JS (optional key) | **Yes (Leaflet)**, interactively verified (rows 14–21); Google mode UNVERIFIED | Fix UX (M5b), add examples (M6) |
| `tests/` (8 files, conftest blocks network) | pytest, idx/AWC fixtures | none (offline) | Yes | Extend per milestone |
| `.github/workflows/ci.yml` | uv + ruff + pytest, Ubuntu + Windows | GitHub Actions | **Verified green** on Ubuntu + Windows (run 48817014940, since 157e9a1) | Keep |
| `docs/`, `README.md`, `CHANGELOG.md` | Markdown | – | Current through M5c (`139d6e6`) | Documenter, after M8a |
| `legacy/` (GTG Fortran, PIREP NCL, SIGWX, tile-on-demand, old front-ends) | Python 2, NCL, Fortran, C, G-WAN, jQuery 1.x | dead hosts, NCL, gfortran | No | Keep archived; `gtg.f90` only matters if the GFS diagnostic is kept (decision 3) |
| `googlemap.key` (local, git-ignored) | text | key deleted by the user 2026-12-09 | n/a | User may delete the local file |
| Local toolchain | uv 0.13.13, Git Bash + PowerShell, Node 26, Chrome 158 (headless/CDP), Docker 29 | no NCL/gfortran | n/a | Keep |

## Dependency health

† = re-checked by the planner on 2026-12-10 (UTC 2026-12-11 00:40–01:00). Other rows: round-2 evaluator, same day.

| Dependency | Status | Replacement / use | Source URL |
|---|---|---|---|
| † **NOMADS GTG-N nowcast** `gtgn.YYYYMMDD/HH/gtgn.tHHMMz.3km.grib2` | **Alive.** Every 15 min (00/15/30/45), posted about 1–2 min after the nominal time, 28–29 MB. Dirs listed: `gtgn.20261210` (from `00/`) and `gtgn.20261211` → retention about 1 day (from the listing; no policy found). **No `.idx`** (404) and no grib filter (`gribfilter.php?ds=gtgn` → "Not a valid data set"). `Accept-Ranges: bytes`; single and multipart Range → 206; about 30 ms per range on a kept-alive connection. Contents of `t2300z` (walked by 51 × 300-byte ranges, 15.3 KB total): **51 messages, all discipline 0, cat 19, num 30 (EDPARM)**, PDT 4.0, `forecastTime 0`, `heightAboveSea` 30, 304, 609 … 15240 m (the same level list as DAFS GTG), 357–652 KB each. One full record (FL340, 584,948 B) decoded with eccodes: `lambert` 1799×1059, 3000 m, LaD/Latin1/Latin2 38.5, LoV 262.5, first point 21.138124 N / 237.28048 E, `jScansPositively 1`, shapeOfTheEarth 6, bitmap present, missing 9999, `tablesVersion 2` (eccodes name `unknown`), centre 7, process 83. Values 0.01–0.43; 10 % ≥ 0.15, 2 % ≥ 0.20; 3.3 % missing. No eastern-edge band (col −1: 0 % ≥ 0.15) | `wogm/gtgn.py` with a cached header-walk index (M4b); reuse the DAFS projected sampler unchanged | https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/ , https://testbed.aviationweather.gov/gtgn/ |
| † NOMADS access policy | 120 hits/min per IP, summed over nomads/ftp hosts (NCEP notice for 2021-04-20; whether it is still the exact number was not confirmed) | Process-wide NOMADS budget of 60 hits/min (M8a) | https://www.weather.gov/media/notification/pdf2/scn21-32nomad_changes.pdf |
| NOMADS DAFS GTG v4 / IFI v2 | Alive (`dafs.20261209`, `dafs.20261210`; about 2 days). Unchanged from round 2: idx byte ranges, about 1 MB per record, IFI f001–f018 | In use (M4a) | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ |
| † AWC Data API `pirep` | Alive. **`date=YYYYMMDD_HHMM` + `age=1` returns the hour ending at `date`** (`20261210_2300` → 268 reports, obsTime 22:00–23:00Z, below the 400 cap). `date=20261209_1200` → 200, `20261201_1200` → 200, `20261110_1200` → 204, so history reaches at least 9 days but not 30. API page: 100 req/min, CORS not permitted | Window splitting for the 400 cap (M5c); historic PIREPs for verification (M7) | https://aviationweather.gov/data/api/ |
| † AWC bulk `aircraftreports.cache.csv.gz` | Alive, 57,653 B, updated each minute. Time span covered not checked | Alternative to window splitting (not chosen) | https://aviationweather.gov/data/cache/aircraftreports.cache.csv.gz |
| AWC `airsigmet`, `isigmet`, `gairmet` | Alive (in use, M5) | – | https://aviationweather.gov/data/api/ |
| NOAA ArcGIS `awc_aviation_weather` MapServer | Alive; WMS + CORS GeoJSON for PIREP/SIGMET/G-AIRMET; no GTG/IFI | Reason not to add more generic overlays | https://mapservices.weather.noaa.gov/vector/rest/services/aviation/awc_aviation_weather/MapServer |
| † Jetcalm (`JuicyPasta/jetcalm-data`, MIT) | Alive (repo 200). Global 0.5° GFS/WAFS turbulence + automated PIREP verification | Benchmark method for M7; reason to drop the global GFS diagnostic | https://github.com/JuicyPasta/jetcalm-data |
| † TileJSON 3.0.0 spec | Alive | `/tilejson/{layer}.json` (M6) | https://github.com/mapbox/tilejson-spec/tree/master/3.0.0 |
| † FastAPI `CORSMiddleware`, `GZipMiddleware` (Starlette 1.10.0 locked) | Alive; built in, so no new dependency | M6 (CORS), M8b (GZip) | https://fastapi.tiangolo.com/tutorial/cors/ , https://fastapi.tiangolo.com/advanced/middleware/ |
| † MapLibre GL JS | Alive, npm `latest` 6.22.0 | M6 example (pin version + SRI) | https://maplibre.org/maplibre-gl-js/docs/ |
| † OpenLayers (`ol`) | Alive, npm `latest` 10.11.0 | M6 example (pin version + SRI) | https://openlayers.org/ |
| Leaflet | 1.9.4 stable; 2.0 beta. Stay on 1.9.4 | – | https://www.npmjs.com/package/leaflet |
| OSM standard tiles | Alive; policy forbids heavy use | Configurable basemap (M8) | https://operations.osmfoundation.org/policies/tiles/ |
| AWS `noaa-gfs-bdp-pds`, NOMADS GFS | Alive (in use); AWS holds a multi-year archive, which is why runs must be windowed (M8a) | – | https://registry.opendata.aws/noaa-gfs-bdp-pds/ |
| Google Maps JS (`importLibrary`, `ImageMapType`, `Data`) | Alive; `Data` has no dashed strokes | Optional mode (UNVERIFIED) | https://developers.google.com/maps/documentation/javascript/load-maps-js-api |
| Legacy stack (NCL, G-WAN, C shm, jQuery 1.11, Knockout, Bootstrap 3, YQL, ADDS, NCEP FTP, universalweather/wdtinc hosts) | Gone, deprecated or unreachable (rounds 1–2) | Replaced (M1–M5) | see round-2 plan / `docs/LEGACY.md` |

## Target architecture

Unchanged and proven through M5: Python 3.12 renders XYZ PNG tiles on demand from byte-range-fetched GRIB records. FastAPI serves tiles, JSON and GeoJSON. A plain ES-module front-end uses Leaflet + OSM by default and Google Maps optionally. Round-3 additions:

```
wogm/
  config.py   NEW (M8a): Settings read once from WOGM_* env vars (defaults below); no .env loader yet (M8)
  limits.py   NEW (M8a/M8b): single-flight key locks, upstream budgets/semaphore, run window, per-client token buckets
  cache.py    NEW (M8b): disk-cache accounting and pruning (tiles, GRIB records)
  gtgn.py     NEW (M4b): GTG-N URLs, latest 15-min time, GRIB header-walk index (cached JSON), record fetch
  verify.py   NEW (M7): PIREP <-> DAFS/GTG-N matching, contingency tables, CLI
  app.py      + /tilejson/{layer}.json, opt-in CORS, GZip, 429/503 with Retry-After
web/examples/ NEW (M6): maplibre.html, openlayers.html, leaflet.html (stand-alone, served from any origin)
```

Rationale:
- **Hardening before embedding.** CORS and TileJSON invite third-party use. The global lock (row 23) and the unbounded run/download surface (security findings 1–4) have to be fixed first, even for a LAN demo.
- **No new runtime dependencies** for M6/M8a/M8b: Starlette middleware plus small in-process token buckets are enough for one process. A Redis-backed limiter only makes sense with multiple workers, which is out of scope.
- **GTG-N without an idx:** walk section 0 (total length) and section 4 (category/number/level) of each message with 300-byte ranges. That is 51 requests (about 15 KB, 1.5–2 s on one connection) per 15-min file, done once and cached as `data/gtgn/<YYYYMMDDHHMM>/index.json`. A record is then one Range GET (about 0.6 MB), the same as for DAFS. Rejected: downloading whole files (29 MB × 96 per day ≈ 2.8 GB per day).
- **Verification uses what exists.** DAFS records at PIREP locations, `pirep?date=` hourly windows, and the M5 FL matcher. It is benchmarked against Jetcalm's published method, not re-implemented as a global GFS product.

Alternatives (options, not decisions): MapLibre as the default viewer instead of Leaflet; TiTiler/COG if hosting grows; a multi-worker deployment with a shared limiter.

## Decisions needed from the user

1. **Push to GitHub to activate CI?** Pushing `reactivate/M5` (or merging the stack into `main`) makes the existing Ubuntu + Windows workflow run for the first time. Default: nothing is pushed, and CI stays UNVERIFIED.
2. **Public-hosting intent and target.** Default: local-only (127.0.0.1), as answered on 2026-12-09. If you plan a public or LAN deployment, say where (a VPS behind a reverse proxy, a home server, or a container platform). That decides whether M8b trusts `X-Forwarded-For`, how strict the defaults in decision 5 should be, and whether M8 needs a non-OSM basemap before launch.
3. **Global GFS GTG-style diagnostic (old M7 core): drop or keep optional?** Recommended: **drop it**. Jetcalm (MIT) already publishes a global GFS/WAFS turbulence product with automated PIREP verification. Our edge is the 3 km NOAA products. If you keep it, it becomes an optional milestone M7x after M4 (it needs M4's isobaric ingest) and is labelled as a comparison product. Default: dropped (not scheduled; `legacy/gfs/gtg.f90` stays archived).
4. **CORS default.** Recommended: **off by default**, enabled with `WOGM_CORS_ORIGINS` (a comma list, or `*`). Alternative: `*` for `GET /tiles` and `/tilejson` by default, which is easier for embedders but invites hot-linking to your server. Default: off (opt-in).
5. **M8a/M8b limits.** The proposed defaults are below, and each one is an env var. Accept them or change any number: latest **4 GFS runs** (24 h), **6 DAFS runs** (6 h) and **8 GTG-N times** (2 h) accepted as explicit `run`; **NOMADS budget 60 hits/min**, AWS 120/min, **4 concurrent upstream downloads**; disk caps of **2 GiB tiles** and **3 GiB GRIB**; per client **600 tile requests/min (burst 120)**, **30 cold (download-triggering) tiles/min** and **30 AWC-proxy requests/min**; GZip for responses of 1 KB or more. Default: as listed.
6. **Order and splits.** The planner split the evaluator's M5b into M5b (front-end) + M5c (server-side), split M8a into M8a + M8b, and moved M4b before M7 (reasons under Milestones). Default: as planned.

Non-blocking: delete the local `googlemap.key`; optionally put a referrer-restricted Maps key in `web/config.local.js` so Google mode can be verified (otherwise it stays UNVERIFIED).

### Answers already given (kept in force)
- 2026-12-09: old key deleted, no history rewrite; all code is the user's own; Leaflet + OSM default, Google optional; local-only hosting; GFS global, f000–f048 3-hourly, max zoom 7; legacy code in `legacy/`.
- 2026-12-10: MIT licence (Huang Wei); M4a before M4; round-2 plan approved; CLAUDE.md edits applied by the orchestrator; stacked branches `reactivate/M<n>`; no Maps key.
- 2026-12-10 (round-3 answers): (1) **Push to GitHub** to activate CI (user request; orchestrator pushes the branch stack). (2) **Public hosting: yes** (supersedes "local-only"); target platform not yet specified, so M8a/M8b must be safe behind a reverse proxy and on a bare host, with `X-Forwarded-For` trusted only when configured, and M8 needs a non-OSM basemap option before launch. (3) **Keep the global GFS GTG-style diagnostic as an optional extra** (M7x after M4, labelled as a comparison product). (4) **CORS off by default**, opt-in via `WOGM_CORS_ORIGINS`. (5) M8a/M8b limits: planner defaults. (6) Order and splits: as planned.

## Milestones

Conventions: Python 3.12 via `uv`; downloads only under the git-ignored `data/` (scratch checks in the OS temp dir); no commits, merges or pushes unless the user asks; each milestone on its own stacked branch `reactivate/M<n>`; the WORKLOG records every acceptance result as PASS / FAIL / UNVERIFIED; tests stay offline (network monkeypatched; `tests/conftest.py` already blocks AWC).
**Windows shell notes:** the criteria are written for **Git Bash**. In **PowerShell**, use `curl.exe` and `-o NUL`, and start the server in a second terminal or with `Start-Process uv -ArgumentList 'run','uvicorn','wogm.app:app','--port','8000'`. Compare files with `git hash-object`. The server is `uv run uvicorn wogm.app:app --port 8000` (use 8001 if 8000 is busy, and say so). Browser checks use headless Chrome (`--headless=new`, fresh `--user-data-dir` in the scratchpad) or a CDP script kept **outside the repo**. Stop only processes you started, by PID.
**Every milestone** also requires: `uv run ruff check .`, `uv run ruff format --check .` and `uv run pytest -q` pass, and the test count does not drop.

### Done
| Milestone | Status | Commit |
|---|---|---|
| M1 — GFS 2 m temperature tiles on a web map, served locally | DONE (Google visual UNVERIFIED) | `ce4c8e1` (docs + eval `e07fcfc`) |
| M1a — Free map mode (Leaflet + OSM) | DONE | `ce4c8e1` |
| M2 — Archive legacy, hygiene, MIT licence, provider-neutral wording | DONE | `2aa685e` |
| M2b — ruff, CI workflow, httpx2, 404 for missing GFS runs | DONE (CI run UNVERIFIED until push) | `f3d8934` |
| M3 — Forecast-hour slider, legend, per-layer metadata, level-aware tiles | DONE (Google UNVERIFIED) | `43d3af9` |
| M4a — NOAA DAFS GTG v4 turbulence and IFI icing tiles (CONUS) | DONE (stretch items not done) | `0cbf84e` (docs `0edd59c`) |
| M5 — AWC PIREPs and SIGMET / G-AIRMET overlays | DONE (Google UNVERIFIED) | `df83194` (eval `a0a1949`) |
| M5b — Overlay and slider UX fixes (front-end) | DONE | `be3a936` (docs `139d6e6`) |
| M5c — PIREP window splitting, GTG east-edge mask | DONE ("> 400" UNVERIFIED in quiet hours) | `157e9a1` (docs `139d6e6`) |
| M8a — Single-flight downloads, bounded upstream traffic | DONE | `0764e34` |
| M8b — Disk-cache cap, per-client rate limits, gzip, basic headers | DONE (tile defaults 600 burst / 1200 per min by user decision; CI green run 48875730752) | `2813222` |
| M6 — Embeddable tile API (TileJSON, opt-in CORS, examples) | DONE (cross-origin proof in headless Chrome) | uncommitted |

Details live in `harness/WORKLOG.md`. Retired numbers: M6-old (merged into M5). The old M7 global GFS diagnostic is replaced by the new M7 below (decision 3).

**Order rationale.** UI fixes and the M5 docs gap come first, because they are cheap and visible and they cut the slider's download storm. Hardening comes before M6, because embedding invites traffic. M8a/M8b are split because concurrency/download bounds and cache/client limits are each testable on their own. **M4b moves before M7** for three reasons: the spike above made it small and concrete; GTG-N (forecastTime 0, every 15 min) is the most natural product to match against live PIREPs, so M7 can score it alongside DAFS; and M8a's run window and M6's TileJSON then cover it automatically.

### M5b — Overlay and slider UX fixes (front-end) — DONE (generator, 2026-12-10; documenter task pending)
- Goal: PIREP symbols use the same colour per category as the GTG/IFI legends, the panel can be collapsed, layer switches keep the valid time, and dragging the slider no longer downloads every intermediate hour.
- Tasks:
  - [x] `web/img/pirep-turb-{light,moderate,severe}.svg` (+ new `pirep-turb-extreme.svg`): strokes take the `gtg_edr` bin colours from `wogm/layers.py` (`#7cc8f0`, `#f2d024`, `#f07818`, `#c01c6c`), with a thin dark outline for contrast. `web/img/pirep-ice-{light,moderate,severe}.svg` (+ `pirep-ice-trace.svg`): the `ifi_sev` colours (`#c7e3f7`, `#7fb3e8`, `#2f6fd6`, `#6a1fb0`). Shrink the icons from 22 to 16 px, with a hollow centre so the field shows through. Map PIREP "EXTM" to extreme and "TRC" icing to trace in `web/overlays.js`.
  - [x] `web/overlays.js`, `web/index.html`: the panel's symbol key uses the new icons, and the legend text says "same colour = same category as the tile legend".
  - [x] `web/index.html`, `web/style.css`, `web/main.js`: a collapse/expand button for the panel (state kept in `localStorage` and the `panel=0|1` URL parameter). Collapsed by default when `innerWidth < 600`. Move the disclaimer so it does not overlap the attribution on narrow screens.
  - [x] `web/main.js`: on a layer switch, pick the fhr of the new layer whose valid time (run + fhr) is nearest to the current valid time, and show "Run … · Valid …" for both. On a layer switch, also reset the opacity to the new layer's `alpha` (unless the user set `opacity=` in the URL), and pick the new layer's `default_level` when the current level is not offered or when coming from a layer without levels.
  - [x] `web/main.js`: on slider `input`, update only the label. Update the tile URL on `change`, or after 250 ms without input.
  - [x] `web/overlays.js`: drop `flfilter=1` from the URL when the FL filter is disabled.
  - [x] Create `tests/test_web_assets.py` (offline): parse each PIREP SVG's stroke colour and assert it equals the matching `gtg_edr`/`ifi_sev` bin colour from `wogm.layers`. Assert that every icon referenced in `web/overlays.js` exists.
  - [x] Documenter (phase 3 of this round): README/CHANGELOG/`docs/` for M5 and M5b. That means `/api/pireps` (`bbox`, `age`, `fl`) and `/api/advisories` (`type`), the URL parameters `overlays=`, `flfilter=`, `panel=` and `opacity=`, `.gitattributes`, the current test count, and removing "Planned" for M5 and the row "slider/keys not exercised".
- Acceptance criteria:
  - `uv run pytest -q tests/test_web_assets.py` passes.
  - CDP drag f001 → f013 on `/?layer=gtg_edr&level=FL340&fhr=1` with an empty `data/dafs/`: afterwards `ls data/dafs/*/ | grep -c FL340` is ≤ 2 (f001 + f013). Without CDP, mark UNVERIFIED.
  - CDP: on gtg_edr f001 (DAFS run R), switch to t2m. The valid label shows the GFS fhr nearest to R+1 h (not f000), and the opacity equals t2m's `alpha` (60 %). Switching back to gtg_edr from t2m selects FL340.
  - Headless screenshot at 390×844 of `/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps&panel=0`, saved to `data/m5b_phone.png`. The panel is collapsed to a button, and the attribution is readable.
  - `git grep -n "Planned" -- README.md | grep -i "M5"` prints nothing (after the documenter phase).
- Out of scope: server changes (M5c), new overlays, a per-hazard G-AIRMET filter.

### M5c — PIREP window splitting and GTG edge mask (server) — DONE (generator, 2026-12-11; "> 400" UNVERIFIED in quiet hours; see WORKLOG)
- Goal: a 2 h CONUS PIREP request is no longer cut at the newest 400 reports, and the DAFS GTG eastern-boundary band no longer shows.
- Tasks:
  - [x] `wogm/awc.py`: `pireps(bbox, age)` fetches `age × 2` half-hour windows with `date=YYYYMMDD_HHMM` (window end, rounded down to :00/:30) and `age` matching the window (verified: `age=1&date=…` returns exactly the hour ending at `date`). If AWC rejects fractional `age`, use 1 h windows. Merge the windows and de-duplicate them by `(obsTime, lat, lon, rawOb)`. Closed windows (end older than 10 min) are cached for 1 h, the open one for 5 min. Keep the 20 upstream/min guard. `metadata.window` = `[start, end]`. Set `truncated` per window, true if any window hit 400.
  - [x] `wogm/layers.py`, `wogm/render.py` (or `wogm/grids.py`): add `Layer.edge_mask_cells` (default 0). For `gtg_edr`, set it to 10 on the **east edge only**, applied in grid index space before sampling (NaN → transparent). Document it in a comment citing the round-2 evaluation (45 % ≥ light in col −1 vs 1–4 % inside, at f001 FL340). GTG-N (M4b) showed no such band, so its default stays 0.
  - [x] `tests/test_awc.py`: window URLs for `age=2`, merge + de-duplicate across windows, closed-window TTL, `metadata.window`, partial truncation. Use recorded fixtures only.
  - [x] `tests/test_render.py` or `tests/test_grids.py`: a synthetic LCC field of ones with `edge_mask_cells=10` gives NaN in the last 10 columns and values elsewhere.
- Acceptance criteria:
  - `curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"` returns `metadata.window` spanning 2 h, and `metadata.count` > 400 on a busy US afternoon. In quiet hours, record the count and mark the "> 400" part UNVERIFIED.
  - The server log shows ≤ 4 `AWC upstream GET …pirep` lines for two identical requests within 5 min.
  - `uv run python -c` script (in the WORKLOG): render a z4 tile containing the east edge (for example `z4 x5 y5`) at `gtg_edr` FL340 f001. The alpha of the easternmost 10 grid columns (projected back) is 0.
- Out of scope: the bulk CSV cache; PIREP age selector in the UI.

### M8a — Single-flight downloads and bounded upstream traffic — DONE (generator, 2026-12-11; see WORKLOG)
- Goal: one slow download no longer blocks other tiles, and no request can make the server download data outside a small window of recent runs or outside the product's domain.
- Tasks:
  - [x] Create `wogm/config.py`: a frozen `Settings` read from env vars at import, overridable in tests: `WOGM_KEEP_RUNS_GFS=4`, `WOGM_KEEP_RUNS_DAFS=6`, `WOGM_KEEP_RUNS_GTGN=8`, `WOGM_NOMADS_PER_MIN=60`, `WOGM_AWS_PER_MIN=120`, `WOGM_MAX_CONCURRENT_DOWNLOADS=4`.
  - [x] Create `wogm/limits.py`: (a) `KeyedLocks` single-flight: one lock per field key, created and removed under a short global mutex; the in-memory LRU is only touched under that mutex, never during I/O. (b) `UpstreamBudget(host, per_min)`, a sliding window; when exhausted, raise `UpstreamBusy(retry_after)`. (c) A global `threading.BoundedSemaphore(MAX_CONCURRENT_DOWNLOADS)`.
  - [x] `wogm/app.py` `get_field`: use `KeyedLocks`, the budget (NOMADS for DAFS/GTG-N and the GFS fallback, AWS for GFS) and the semaphore. Map `UpstreamBusy` → **503** with a `Retry-After` header. Keep `FIELD_CACHE_BYTES`.
  - [x] `wogm/sources.py`: `Source.allowed_runs(latest)` returns the newest N cycle ids by cycle step (6 h GFS, 1 h DAFS). `app.tile` returns **404** "run outside the served window" for explicit runs not in that set, **before** any download. `latest` is always allowed.
  - [x] `wogm/grids.py`: `tile_intersects_grid(attrs_or_grid_id, z, x, y)`, computed from the known grid constants (DAFS CONUS, AK; no field needed). Project the tile's border points (for example 16 per edge) to the grid and test the overlap with `[0, Nx−1] × [0, Ny−1]`. `app.tile` returns the cached transparent PNG for non-intersecting tiles **without calling `get_field`**.
  - [x] Lower the per-operation upstream timeouts to 20 s (GFS) and 30 s (DAFS) in `wogm/gfs.py` / `wogm/dafs.py` (currently 30 / 60 s), unless the WORKLOG shows the old values are needed.
  - [x] Tests: `tests/test_limits.py` (two threads on different keys run concurrently: a slow monkeypatched `load_field` for key A does not delay key B, asserted with a < 0.1 s bound and an event; the same key collapses to one load; the budget raises after N calls in a fake clock; the semaphore caps concurrency). `tests/test_app.py`: an explicit GFS run older than 4 cycles → 404 and `load_field` not called; the DAFS tile `2/4/8/8` → 200 transparent, `load_field` not called; `UpstreamBusy` → 503 + `Retry-After`. `tests/test_grids.py`: intersect true for `4/3/5`, false for `2/4/8/8` and `4/8/8`.
- Acceptance criteria:
  - With the server running: start a cold `gtg_edr` FL300 tile request in the background, and 0.15 s later request a new tile of an already-loaded field. The second request takes < 0.1 s (`curl -w "%{time_total}"`; 3 repetitions in the WORKLOG).
  - `rm -rf data/dafs; curl -s -o /dev/null -w "%{http_code}\n" "http://127.0.0.1:8000/tiles/gtg_edr/latest/2/4/8/8.png?level=FL300"` prints `200`, and `ls data/dafs 2>/dev/null | wc -l` prints `0` (or the dir only holds the latest-run discovery, with no `.grib2`: `find data/dafs -name '*.grib2' | wc -l` → `0`).
  - `curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8000/tiles/t2m/2024060100/0/0/0/0.png` prints `404`, and `ls data/gfs | grep -c 2024060100` prints `0`.
- Out of scope: per-client limits, disk caps, gzip (M8b); multi-process coordination.

### M8b — Disk-cache cap, per-client rate limits, gzip, basic headers — DONE (generator, 2026-12-11; see WORKLOG)
- Goal: the disk cache stays under a configured size, a single client cannot exhaust the shared budgets, and JSON is compressed.
- Tasks:
  - [x] `wogm/config.py`: add `WOGM_TILE_CACHE_MB=2048`, `WOGM_GRIB_CACHE_MB=3072`, `WOGM_TILE_RATE_PER_MIN=1200`, `WOGM_TILE_BURST=600` (user decision 2026-12-11; planned 600/120), `WOGM_COLD_TILE_PER_MIN=30`, `WOGM_API_RATE_PER_MIN=30`, `WOGM_TRUST_PROXY=0`, `WOGM_DOCS=1`.
  - [x] Create `wogm/cache.py`: a size scan of `data/tiles` and the GRIB dirs, and `prune(dir, cap_bytes)`. It first deletes runs outside the M8a window, then the oldest files by mtime, until 90 % of the cap. It runs at startup, then after every 500 new files or every 10 min, whichever comes first (in a background thread; never inside a request's lock). Add a CLI `python -m wogm.cache prune`.
  - [x] `wogm/limits.py`: `ClientLimiter` token buckets keyed by client IP (`request.client.host`; `X-Forwarded-For` first hop only if `WOGM_TRUST_PROXY=1`), at most 10,000 tracked clients (LRU). Three buckets: tiles, cold tiles (charged only when a field is not cached), and AWC endpoints. Over the limit → **429** with `Retry-After`.
  - [x] `wogm/app.py`: `GZipMiddleware(minimum_size=1000)`. PNGs are skipped by content type (check that Starlette does not compress `image/png`, or exclude it). Headers on all responses: `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`. `docs_url`/`openapi_url` are disabled when `WOGM_DOCS=0`.
  - [x] Tests: `tests/test_cache.py` (synthetic files in `tmp_path`: out-of-window runs deleted first, then oldest first, ends ≤ 90 % of the cap); `tests/test_limits.py` (bucket refill with a fake clock; 429 after the burst; separate clients independent; proxy header ignored unless trusted); `tests/test_app.py` (`/api/pireps` with `Accept-Encoding: gzip` → `content-encoding: gzip`; tile PNG not gzipped; `WOGM_DOCS=0` → `/docs` 404).
- Acceptance criteria:
  - `WOGM_TILE_CACHE_MB=1 uv run python -m wogm.cache prune` on a `data/tiles` larger than 1 MB leaves `du -sm data/tiles` ≤ 1.
  - `curl -s -H "Accept-Encoding: gzip" -D - -o /dev/null "http://127.0.0.1:8000/api/advisories?type=isigmet" | grep -i content-encoding` prints `content-encoding: gzip`.
  - `for i in $(seq 1 40); do curl -s -o /dev/null -w "%{http_code}\n" "http://127.0.0.1:8000/api/advisories?type=sigmet"; done | sort | uniq -c` shows some `429` lines (30/min default) and no upstream GETs beyond the first in the server log.
- Out of scope: auth, TLS, CSP for the Google/unpkg scripts (later, with hosting), Redis.

### M6 — Embeddable tile API for developers
- Status: **DONE** (2026-12-11, uncommitted on `reactivate/M6`; 315 tests). All criteria PASS; see WORKLOG M6.
- Goal: a developer can embed `gtg_edr`/`ifi_*` tiles and the GeoJSON overlays from another origin in MapLibre GL, OpenLayers or Leaflet, using documented URL templates and TileJSON.
- Tasks:
  - [x] `wogm/config.py` + `wogm/app.py`: `WOGM_CORS_ORIGINS` (empty = no CORS headers, the default per decision 4; a comma list or `*`). Use `CORSMiddleware` with `allow_methods=["GET"]`, no credentials, and expose `X-WOGM-Run` and `Retry-After`.
  - [x] `wogm/app.py`: `Cache-Control: public, max-age=300` on `/api/pireps` and `/api/advisories`; `max-age=3600` on `/api/layers` and the legends.
  - [x] `wogm/app.py`: `GET /tilejson/{layer}.json?level=&fhr=&run=latest` returns a TileJSON 3.0.0 document: `tilejson: "3.0.0"`, `name`, `description`, `attribution` (NOAA/NWS DAFS or GFS + "Not for operational use"), `tiles` (an absolute URL built from the request base URL with the **resolved** run id and level/fhr), `minzoom 0`, `maxzoom 7`, `bounds` (DAFS CONUS bbox from the grid corners; GFS `[-180,-85.0511,180,85.0511]`), `scheme: "xyz"`, and the extension fields `wogm:run`, `wogm:valid`, `wogm:legend` (the legend URL). Return 404 for unknown layers, levels and fhrs (reuse the tile validation).
  - [x] Create `web/examples/maplibre.html` (MapLibre GL 6.22.0 from a CDN with SRI; raster source from the TileJSON URL; a GeoJSON source from `/api/advisories?type=sigmet`), `web/examples/openlayers.html` (ol 10.11.0, XYZ source + GeoJSON vector layer) and `web/examples/leaflet.html`. Each reads the API base from `?api=http://127.0.0.1:8000`.
  - [x] Tests: `tests/test_app.py`: CORS absent by default; with `WOGM_CORS_ORIGINS=http://127.0.0.1:8002` an `Origin` request gets `access-control-allow-origin` on `/tiles`, `/tilejson`, `/api/pireps`; the TileJSON has the required keys, `tiles[0]` contains the resolved 10-digit run and `level=FL340`, the bounds for DAFS lie within the CONUS corners; 404 cases.
- Acceptance criteria:
  - `curl -s "http://127.0.0.1:8000/tilejson/gtg_edr.json?level=FL340&fhr=1"` returns JSON with `"tilejson":"3.0.0"` and one `tiles` URL. `curl -s -o /dev/null -w "%{http_code}\n"` on that URL (with `{z}/{x}/{y}` → `4/3/5`) prints `200`.
  - Start the API with `WOGM_CORS_ORIGINS=http://127.0.0.1:8002`, plus `uv run python -m http.server 8002 -d web/examples`. Take a headless Chrome screenshot of `http://127.0.0.1:8002/maplibre.html?api=http://127.0.0.1:8000` into `data/m6_maplibre.png`: GTG FL340 tiles and SIGMET polygons are visible, and there are no CORS errors in the console (CDP). Do the same for `openlayers.html` (`data/m6_ol.png`). Otherwise mark UNVERIFIED.
  - Without `WOGM_CORS_ORIGINS`, the same MapLibre page logs a CORS error (proving the opt-in works).
- Out of scope: vector tiles, WMS, API keys, a hosted demo.

### M4b — GTG-N 15-minute turbulence nowcast layer (CONUS)
- Goal: a `gtgn_edr` layer shows the latest NOAA GTG-N nowcast (EDR, FL010–FL450) as XYZ tiles, with its 15-minute valid time.
- Verified facts (planner probe, 2026-12-10/11 UTC; see Dependency health): URL `https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/gtgn.YYYYMMDD/HH/gtgn.tHHMMz.3km.grib2`, MM ∈ {00,15,30,45}; no idx; Range works; 51 messages, all 0-19-30 at `heightAboveSea` levels identical to DAFS GTG (FL340 → 10363 m); grid identical to DAFS CONUS; `forecastTime 0`.
- Tasks:
  - [ ] Create `wogm/gtgn.py`: `grib_url(t)`, `latest_time(now)` (HEAD back in 15-min steps for up to 2 h, starting at now − 2 min), `parse_time_id("YYYYMMDDHHMM")`, `walk_index(url, client) -> list[IdxEntry]` (sequential 300-byte Range GETs on one kept-alive client. Parse section 0 `total length` (bytes 8–15) and section 4 `parameterCategory`/`parameterNumber`/level type/scale/value. Stop at the file length from the first `Content-Range`. Check that every message starts with `GRIB` and edition 2. Count each request against the M8a NOMADS budget), cache it as `data/gtgn/<time>/index.json`, `fetch_field(t, fl)` (find the level within 1 m, then one Range GET, atomic write to `data/gtgn/<time>/gtgn_EDPARM_FL<nnn>.grib2`). Reuse `dafs.open_field` (projection attrs) and `dafs.find_level` where possible. Add a CLI `python -m wogm.gtgn fetch --latest --fl 340`.
  - [ ] `wogm/sources.py`: a `gtgn` source with 15-min cycles, 12-digit run ids, `fhrs = (0,)`, and `allowed_runs` = latest 8 (M8a). `wogm/app.py`: accept `\d{10}|\d{12}` per source (GTG-N 12 only), and route `source == "gtgn"` in `load_field`.
  - [ ] `wogm/layers.py`: `gtgn_edr` (source gtgn, var EDPARM, levels FL010–FL450, default FL340, same bins/colours as `gtg_edr`, alpha 0.7, attribution "NOAA/NWS AWC GTG-N nowcast").
  - [ ] `web/main.js`: for single-fhr layers, hide the slider and show "Nowcast valid HH:MM UTC". Refresh `latest` every 15 min while the layer is shown.
  - [ ] Tests (offline): `tests/fixtures/gtgn_headers.bin` (the first 300 bytes of 3 real messages plus one fake non-GRIB block, recorded from the probe file `gtgn.t2300z` of 2026-12-10, about 1 KB), `tests/test_gtgn.py` (walk with a mocked transport serving those headers at the right offsets → 3 entries with correct offsets/lengths/levels; a non-GRIB block raises; URL/time-id building; latest-time stepping), `tests/test_app.py` (`gtgn_edr` in `/api/layers`; a 12-digit run is accepted only for gtgn; a 10-digit run on gtgn → 400).
- Acceptance criteria:
  - `uv run python -m wogm.gtgn fetch --latest --fl 340` prints a 12-digit time and writes `data/gtgn/<time>/index.json` (51 entries) and `gtgn_EDPARM_FL340.grib2` of 0.3–1 MB. The WORKLOG records the total bytes (≈ 15 KB index + one record) and the elapsed time.
  - `curl -s -o data/gtgn.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/gtgn_edr/latest/0/4/3/5.png?level=FL340"` prints `200 image/png`. The alpha max is > 0 in non-quiet weather (the probe field had 10 % ≥ 0.15 at FL340); otherwise try FL300–FL400 before calling it UNVERIFIED.
  - `curl -s http://127.0.0.1:8000/api/layers` lists `gtgn_edr` with `"fhrs":[0]` and 45 levels.
  - Headless screenshot of `/?layer=gtgn_edr&level=FL340&overlays=pireps&flfilter=1` saved to `data/m4b.png`. Otherwise UNVERIFIED.
- Out of scope: GTG-N history/animation beyond the latest 8 times; the GTG-N components (if any appear later).

### M7 — Open verification of DAFS GTG/IFI (and GTG-N) against PIREPs
- Goal: a CLI writes daily, honest contingency scores of the official 3 km products against PIREPs, and a small page shows them. Jetcalm's published method serves as the benchmark.
- Tasks:
  - [ ] Spike first (record it in the WORKLOG): read Jetcalm's `docs/verification.md` and its scoring code (https://github.com/JuicyPasta/jetcalm-data). Note its matching window, thresholds and the "agreement" definition, so our numbers can be compared or explained.
  - [ ] Create `wogm/verify.py`: `collect_pireps(date)` (24 × `pirep?date=…&age=1` CONUS calls through `AwcClient`, cached to `data/verify/pireps/<date>.json`; reaches ≥ 9 days back, verified), `match(pireps, product)`: valid hour = nearest hour (DAFS: the f001 field of run valid−1 h; GTG-N: the nearest 15-min time), level = nearest 1000 ft (GTG) / 500 ft → FL in 1000-ft steps (IFI), value = max over the 3×3 cells around the PIREP. Count only PIREPs with a reported turbulence/icing intensity, including NEG as a "no" event. `score(matches)`: 2×2 tables at the light (EDR ≥ 0.15 vs PIREP ≥ LGT) and moderate (≥ 0.20 vs ≥ MOD) thresholds; POD, FAR, CSI, PSS (Peirce skill score), n. IFI uses severity ≥ light/moderate vs icing PIREP. Budget: at most `--max-records 200` DAFS records per run, choosing the (valid hour, level) pairs with the most PIREPs. This keeps one day under NOMADS limits (200 hits, ~200 MB).
  - [ ] CLI: `python -m wogm.verify --date YYYYMMDD [--products gtg,ifi,gtgn] [--max-records 200]` writes `data/verify/<date>.json` (`{date, products: {gtg: {light: {...}, moderate: {...}, n}, ...}, method, limits}`).
  - [ ] `wogm/app.py`: `GET /api/verify` (list of dates) and `/api/verify/{date}`. Create `web/verify.html` (a static table of scores per day and product, with the method text and the "not for operational use" note).
  - [ ] Tests: `tests/test_verify.py`, offline: contingency maths on hand-made tables; 3×3 max; level and hour matching; NEG handling; the record budget picks the densest pairs; a JSON schema round-trip.
- Acceptance criteria:
  - `uv run python -m wogm.verify --date <yesterday UTC, inside the DAFS retention> --products gtg,ifi --max-records 50` exits 0 and writes `data/verify/<date>.json` with `n > 0` for GTG and `pod`, `far`, `csi` and `pss` for both thresholds. The WORKLOG reports the numbers and the NOMADS hits used (≤ 50 + idx). There is **no skill pass threshold**.
  - `curl -s http://127.0.0.1:8000/api/verify` lists that date. A headless screenshot of `/verify.html` saved to `data/m7.png` shows the table.
  - The WORKLOG has a short comparison paragraph against Jetcalm's method (what is comparable and what is not).
- Out of scope: a global GFS diagnostic (decision 3); long archives (DAFS ~2 days, GTG-N ~1 day: run it daily via M8); calibration.

### M4 — Flight-level wind speed and temperature from GFS (context layer, lowest priority)
- Goal: global GFS wind speed (kt) and temperature at FL100/180/240/300/340/390 as context under the hazard layers.
- Tasks:
  - [ ] `wogm/gfs.py`: fetch `UGRD`/`VGRD`/`TMP` at `"<p> mb"` (700/500/400/300/250/200) via idx.
  - [ ] `wogm/layers.py`: `wspd_fl` (from U/V, m/s → kt), `t_fl` (°C). FL → hPa from the ICAO standard atmosphere (cite it in a comment).
  - [ ] `wogm/app.py`: derived two-variable fields in `load_field` (U and V fetched through the M8a single-flight/budget path).
  - [ ] Tests: wind speed from U/V; FL → hPa; layer metadata.
- Acceptance criteria: `curl -s -o data/w.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/wspd_fl/latest/0/2/1/1.png?level=FL340"` prints `200 image/png`; `/api/layers` lists `wspd_fl` and `t_fl` with 6 levels.
- Out of scope: barbs, streamlines, HGT.

### M8 — Scheduled ingest, configurable basemap, container (remaining hardening)
- Goal: one command or container keeps the latest GFS/DAFS/GTG-N data fresh, runs the daily verification, and works with a basemap other than OSM.
- Tasks:
  - [ ] Create `wogm/ingest.py --once|--loop`: poll for new cycles per source; prefetch configured fields (default: GTG FL300–FL390 f001–f006, IFI FL100 f001–f006, GTG-N FL340, t2m f000–f048) inside the M8a budgets; optionally pre-render z0–z3; call `cache.prune`; run `verify --date yesterday` once per day.
  - [ ] Configurable basemap: `BASEMAP_URL`/`BASEMAP_ATTRIBUTION` in `web/config.example.js` and the `/config.js` stub; document hosted/self-hosted options (OSM policy).
  - [ ] Create `Dockerfile` (python:3.12-slim + uv, non-root, `--host 0.0.0.0` only inside the container), `compose.yaml`, `.env.example` (all `WOGM_*` settings with the defaults from decision 5).
- Acceptance criteria: `docker build -t wogm .` succeeds; `docker run --rm wogm uv run pytest -q` passes; `uv run python -m wogm.ingest --once` leaves at most `WOGM_KEEP_RUNS_*` runs per source under `data/`; the WORKLOG records the NOMADS hits for one `--once` pass (must be ≤ the budget).
- Out of scope: cloud deployment, TLS, auth (unless decision 2 changes the hosting target).

## Risks
- **NOMADS limits and retention.** The policy is 120 hits/min per IP (2021 notice), DAFS keeps about 2 days and GTG-N about 1 day, with no AWS mirror found. A GTG-N index walk costs 51 hits per 15-min file. Mitigation: the M8a budget of 60/min, cached indexes, only the latest N runs, and daily verification snapshots.
- **GTG-N format drift.** It has no idx, `tablesVersion 2`, and the record order was observed in one file only. Mitigation: walk-and-validate (GRIB magic, edition, cat/num), selection by level value rather than position, and loud failure on grid-key changes (shared with DAFS).
- **Verification honesty.** PIREPs are sparse, biased to routes and to "events", and NEG reports are under-reported. The scores are indicative only, with no pass threshold, and the method and limits are published next to the numbers.
- **Over-tight defaults.** The M8b per-client limits could throttle a legitimate fast slider user. Mitigation: the M5b debounce lands first, and all limits are env-configurable (decision 5).
- **Jetcalm and commercial overlap.** Turbulence-only competitors exist. The differentiators stay icing (IFI), 3 km CONUS, GTG-N tiles and open verification. Re-check the market in each evaluation.
- **CORS hot-linking.** It is off by default (decision 4), and M8b limits apply per client.
- **Google mode and CI stay unverified** until a key or a push is provided (decision 1).
- **OSM tile policy** applies to any non-local use until M8 makes the basemap configurable.
- **Not authoritative.** The "Not for operational use" note stays on every page, layer and verification output.

### Could not verify (this round)
- The GTG-N retention policy (only the listing was seen: about 1 day). Whether the record order and count (51) are stable across files: only `t2300z` 2026-12-10 was walked. Whether GTG-N exists on AWS.
- Whether the NOMADS 120 hits/min limit is still current (the notice dates from 2021) and what blocking it triggers.
- ~~Whether AWC `pirep` accepts fractional `age`~~: verified in M5c (2026-12-11), `age=0.5` with `date` works and is in use. The exact PIREP history depth (≥ 9 days and < 30 days observed; 204 for 2026-11-10).
- The time span of `aircraftreports.cache.csv.gz`.
- Whether the DAFS GTG eastern-edge band is persistent: it was seen by the evaluator in 2 runs/levels and is absent in the one GTG-N field checked.
- ~~MapLibre's CORS behaviour for raster tiles~~: shown in M6 (WebGL raster tiles fail without CORS; Leaflet/OpenLayers `<img>` tiles do not). Google Maps mode, and the CI run.
- Jetcalm's exact verification method (the M7 spike reads it).
