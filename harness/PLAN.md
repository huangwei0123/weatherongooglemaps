# Re-activation plan (round 2, 2026-12-10)

## Summary
- M1 (GFS 2 m temperature XYZ tiles from FastAPI) and M1a (free Leaflet + OSM map, now the default; Google Maps optional) are DONE and committed (`ce4c8e1`, docs and evaluation in `e07fcfc`). The evaluator confirmed 15/18 checks. Open items: a missing README image, stale wording, and Google mode, which is still UNVERIFIED.
- New scope, per the evaluation: **open, self-hosted aviation-hazard tiles from public NOAA data**, for developers, self-hosters and aviation-weather hobbyists or researchers. Not a consumer map and not a briefing tool ("not for operational use").
- Next: M2 (archive, hygiene, MIT `LICENSE`, provider-neutral wording), M2b (ruff, CI, small API fixes), M3 (time slider and legend), **M4a (NOAA DAFS GTG v4 turbulence + IFI icing tiles, CONUS; grid verified)**, M5 (PIREP + SIGMET/G-AIRMET, merged), M4 (FL winds/temperature), M7 (global GTG-style diagnostics benchmarked against DAFS), M8 (hardening).
- Progress (2026-12-10): M2, M2b, M3, M4a and M5 are DONE (see the milestone headings and `harness/WORKLOG.md`); 160 offline tests pass. Next: M4.
- DAFS was verified read-only on 2026-12-10. It is a 3 km Lambert conformal grid (HRRR CONUS: 1799×1059, sphere R = 6371229 m). pyproj 3.8.0 reproduces the GRIB lat/lon to 1e-11 grid cells. Records are fetched by `.idx` byte range at about 1 MB per level.
- The old key was deleted by the user (no rotation pending). Ownership is confirmed (all code is the user's own). Only three items need the user: CLAUDE.md edits, branch strategy, and an optional Maps key for verification.

## Inventory

Status re-checked 2026-12-10 against `reactivate/M1` @ `e07fcfc`.

| Component | Tech | Deps | Runs today? | Action |
|---|---|---|---|---|
| **New: `wogm/` (gfs.py, dafs.py, sources.py, grids.py, layers.py, render.py, awc.py, app.py)** | Python 3.12, uv, FastAPI, xarray/cfgrib/eccodes, pyproj, numpy, matplotlib, Pillow, httpx | AWS `noaa-gfs-bdp-pds` (primary), NOMADS filter (fallback), NOMADS DAFS, AWC Data API | **Yes**: 160 tests pass after M5 (33 at the evaluator build check, 2026-12-09); tiles render | Extend (M4, M7, M8) |
| **New: `web/` (index.html, main.js, style.css, config.example.js)** | ES module; Leaflet 1.9.4 (unpkg, SRI) + OSM by default; Google `importLibrary` + `ImageMapType` optional | OSM tile server (dev use only), Google Maps JS (optional key) | **Yes (Leaflet)**; Google mode UNVERIFIED (no key) | Extend (M3+) |
| **New: `tests/`** | pytest, synthetic fields, `tests/fixtures/sample.idx` | none (offline) | Yes | Extend |
| GFS ingest: `gfs/get_gfs_data.py/.sh`, `gen_nc.sh`, `convert*.ncl`, `gen_netcdf_file.ncl` | Python 2, bash, NCL | dead NCEP FTP host, old path layout | No | Archive (replaced by `wogm/gfs.py`) |
| GTG turbulence: `gfs/gtg.f90`, `gtg.stub`, `gen_so.sh`, `gtg.so` (Mach-O), `gtg_utils.ncl`, `gtg_scale_utils.ncl`, `turbulence.ncl` | Fortran 90 via NCL WRAPIT | NCL, gfortran (absent) | No | Archive. Reference for the M7 numpy port |
| PIREP + verification: `gfs/get_pirep.sh`, `decode_pirep.ncl`, `plot_pirep.ncl`, `turb_verification.ncl`, `turb_score.ncl`, `score_turb.sh`, `scatter_turb.sh` | bash, NCL | ADDS `httpparam` (403, retired) | No | Archive. Replaced by M5 (AWC Data API) and M7 (scoring port) |
| Tile pre-generation: `gfs/plot_a_tile.ncl`, `tile_scalar.ncl`, `tile_vector.ncl`, `pregen4domain.ncl`, `run_pregen_in_pool.py`, `queue4pregen.py`, `delete_image.py`, `update_json_files.py` | NCL, Python 2 | NCL; TMS tile naming | No | Archive (replaced by on-demand XYZ + M8 pre-render) |
| Tile-on-demand: `tod/` (NCL + `tod/shmNsem/*.c`), `sigwx.ngwx/tod/` | NCL, C SysV IPC, G-WAN | G-WAN, NCL | No | Archive (replaced by FastAPI) |
| SIGWX pipeline: `sigwx.ngwx/` | bash, NCL, G-WAN, git-fat placeholders | `wdtinc.com`, `*.universalweather.*` (unreachable) | No | Archive. Public re-implementation in M5 (SIGMET/G-AIRMET) and M4a (GTG/IFI) |
| SIGWX prototype: `sigwx/` (html, src, 2015 sample data) | HTML/JS, Maps `signed_in` | proprietary-format sample | No | Archive |
| Front-ends `uvmap/`, `weather-map-tool/` (+ `.zip`) | jQuery 1.11, Knockout 3.2, Bootstrap 3 | `HeatmapLayer` (gone), `FusionTablesLayer` (gone), YQL (gone), internal hosts | No | Archive. Reuse UX ideas only |
| Root prototype: `index.html`, `main.html`, `cntr.html`, `jsf/`, `src/`, `helpers.js`, `t.html`, `tbl.html`, `loging.html`, `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info` | HTML/JS, NCL | Maps `v=3.exp&signed_in=true`, local tile paths | No | Archive |
| `legacy/app.py` | Flask stub (broken) | – | No | Already archived (M1) |
| Scratch: `test/`, `tst/`, `tmp/` | JS/HTML | – | n/a | Archive |
| Junk: 8 tracked `._*` files, `sigwx/sigwx.html.orig` | macOS metadata / backup | – | n/a | Delete (M2). `*-orig` files move with `sigwx.ngwx/` |
| `googlemap.key` (local, untracked, git-ignored) | text | old key **deleted by the user** 2026-12-09 | n/a | User may delete the local file (non-blocking) |
| `LICENSE` | – | – | **Missing** | Add MIT (M2) |
| Local toolchain | uv 0.13.13, CPython 3.12 via uv, Git Bash + PowerShell, Docker 29, Chrome and Edge (headless screenshots) | no NCL, no gfortran | n/a | Keep uv + Python 3.12 |

## Dependency health

Rows marked † were re-checked on 2026-12-10. The other rows are from 2026-12-09 (round 1 and the evaluator).

| Dependency | Status | Replacement | Source URL |
|---|---|---|---|
| † NOAA DAFS GTG v4 (`dafs.tHHz.gtg.3km.conus.fFFF.grib2`) | **Alive.** Flat daily dir `dafs.YYYYMMDD/` (no `HH/` subdir). Hourly cycles, f000–f018. About 157 MB per file, 205 records: `EDPARM`/`CATEDR`/`MWTURB`/CIT (`parmcat=19 parm=50`) × 51 levels (30 m, then 304 m … 15240 m MSL = every 1000 ft to FL500), plus `MXEDPRM` (column max). Only 2 days are listed on NOMADS (20261209, 20261210). HTTP Range works | Ingest by `.idx` byte range (about 1 MB per record) | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ , https://www.weather.gov/media/notification/pdf_2025/scn25-80_DAFS.pdf |
| † NOAA DAFS IFI v2 (`dafs.tHHz.ifi.3km.conus|ak.fFFF.grib2`) | **Alive.** CONUS hourly, AK 3-hourly. **f001–f018 only (no f000)**. About 30 MB per file, 180 records: `ICPRB` (0-19-233, probability 0–1), `SIPD` (0-19-217, SLD potential, observed −0.1…1), icing severity (0-19-37 `ICESEV`, codes 0–4 per table 4.228: none/trace/light/moderate/severe) × 60 levels (152.4 m … 9144 m = every 500 ft FL005–FL300) | same | https://www.nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/grib2_table4-2-0-19.shtml , https://www.nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/grib2_table4-228.shtml |
| † DAFS grid definition | **Verified** with eccodes on single byte-range records. CONUS: `lambert`, Nx=1799, Ny=1059, Dx=Dy=3000 m, LaD=Latin1=Latin2=38.5, LoV=262.5, first point 21.138123 N / 237.280472 E, `jScansPositively=1`, sphere R=6371229 m (shapeOfTheEarth=6). AK IFI: `polar_stereographic`, 1299×919, 3 km, LaD=60, orientation 225, first point 41.612949 N / 185.117126 E. `tablesVersion=2`, so eccodes 2.50.1/cfgrib names most fields `unknown` (only `sipd` is named). Fields must be selected by `parameterCategory`/`parameterNumber` or idx string | pyproj CRS from GRIB keys (verified: max index error 4e-12 cells) | (local check, see "Could not verify" for limits) |
| † DAFS on AWS Open Data | **Not found** (guessed bucket `noaa-dafs-pds` returned 404; no listing searched). NOMADS is the only verified source | NOMADS, with small range requests and caching | – |
| † pyproj (new dependency for M4a) | Alive. 3.8.0, `requires_python >=3.12`, `cp312-win_amd64` wheel present | – | https://pypi.org/project/pyproj/ |
| † AWC Data API `pirep`, `airsigmet`, `isigmet`, `gairmet` (`format=json`) | Alive (HTTP 200 for all four, re-checked 2026-12-10 in M5). `pirep` **requires `bbox`** (or stations; HTTP 400 otherwise) and returns at most 400 reports (a 2 h CONUS window hits the cap). `isigmet` `coords` may be a list of rings (`geom: AREAS`); `gairmet` lat/lon are strings. 100 req/min, custom User-Agent, 204 = no data | – | https://aviationweather.gov/data/api/ |
| † AWC GFA turbulence legend (EDR thresholds) | Alive. Medium-aircraft EDR×100: light 15, moderate 20, severe 44, extreme 79 | Use as the GTG colour bins | https://aviationweather.gov/gfa/help/?page=turb |
| † Leaflet | Alive. `latest` 1.9.4 (2023-05-18); 2.0.0-beta.6 tagged `beta`. Stay on 1.9.4 | – | https://www.npmjs.com/package/leaflet |
| † OSM standard tile server | Alive. Usage policy forbids heavy or production use | Hosted (MapTiler/Stadia) or self-hosted basemap before any public deployment (M8) | https://operations.osmfoundation.org/policies/tiles/ |
| † ruff, httpx2 | Alive. ruff 0.17.6. httpx2 2.18.1 exists on PyPI (Starlette's TestClient deprecation asks for it) | add to the dev group (M2b) | https://pypi.org/project/ruff/ , https://pypi.org/project/httpx2/ |
| NOMADS GFS dir + `filter_gfs_0p25.pl` | Alive | – | https://nomads.ncep.noaa.gov/pub/data/nccf/com/gfs/prod/ |
| AWS `noaa-gfs-bdp-pds` | Alive (primary; used by M1) | – | https://registry.opendata.aws/noaa-gfs-bdp-pds/ |
| GFS `pgrb2.0p50`/`1p00` | Alive, proposed for removal with GFSv17 (date not verified) | `0p25` only (already the case) | https://www.weather.gov/media/notification/pdf_2026/pns26-30_CommentsGFSv17_ProductRemoval.pdf |
| NCEP FTP `www.ftp.ncep.noaa.gov` | Gone (no response) | NOMADS / AWS | https://nomads.ncep.noaa.gov |
| ADDS `dataserver_current/httpparam` | Gone (308 → 403) | AWC Data API | https://aviationweather.gov/data/api/ |
| Google Maps JS `v=3.exp`, `signed_in`, `sensor` | Deprecated/ignored | `importLibrary` bootstrap, `v=weekly` (done in M1) | https://developers.google.com/maps/documentation/javascript/load-maps-js-api |
| Maps `HeatmapLayer` / `FusionTablesLayer` / `Marker` | Decommissioned May 2026 / gone 2019 / deprecated | server tiles / GeoJSON / `AdvancedMarkerElement` (not needed with Leaflet default) | https://developers.google.com/maps/deprecations |
| Maps `ImageMapType` | Alive (used in Google mode) | – | https://developers.google.com/maps/documentation/javascript/examples/maptype-image-overlay |
| Google Maps billing | Alive. Per-SKU free monthly caps since 2025-03-01 | Leaflet + OSM default (done) | https://developers.google.com/maps/billing-and-pricing/march-2025 |
| NCL / WRAPIT | Maintenance mode since 2019 | numpy/xarray (done for t2m; M7 for GTG) | https://www.ncl.ucar.edu/Document/Pivot_to_Python/ |
| G-WAN; C shm server | Dead / obsolete | FastAPI (done) | https://alternativeto.net/software/trustleap-g-wan-web-server/about |
| jQuery 1.11, jQuery UI, Knockout 3.2, Bootstrap 3 | Gone / superseded / dormant / EOL 2019 | plain ES modules + CSS (done) | https://blog.jquery.com/ , https://github.com/knockout/knockout/releases , https://blog.getbootstrap.com/2019/07/24/lts-plan/ |
| Yahoo YQL | Gone (2019) | direct server-side calls | https://en.wikipedia.org/wiki/Yahoo_Query_Language |
| `*.universalweather.*`, `wdtinc.com`, `nathe.co.ke` | Unreachable | public NOAA/AWC sources; self-made SVG icons | (internal / third party) |
| WAFS gridded hazards (global turbulence/icing) | Display alive. Grids need an approved WIFS account; no anonymous NOMADS/AWS source found | M7 GFS-derived diagnostics | https://aviationweather.gov/wifs/faq.html |

## Target architecture

**Unchanged in principle and proven by M1/M1a.** Python 3.12 + xarray/cfgrib/numpy renders XYZ PNG tiles on demand with a disk cache. FastAPI serves tiles and JSON. A plain ES-module front-end defaults to **Leaflet + OSM (no key)**, with Google Maps `ImageMapType` optional via `MAP_PROVIDER`. Round-2 refinements:

```
wogm/
  gfs.py        GFS 0.25° (AWS idx range, NOMADS fallback); 6-hourly runs
  dafs.py       NEW (M4a): DAFS GTG/IFI via NOMADS idx range; hourly runs; select by idx var+level
  sources.py    NEW (M3/M4a): per-source run-id rules (GFS 6-h, DAFS 1-h), latest-run discovery, fhr lists
  grids.py      NEW (M4a): GridSampler protocol -> LatLonSampler (current render.sample) and ProjectedSampler (pyproj CRS from GRIB keys; tile lon/lat -> x/y -> fractional i/j -> bilinear; NaN outside)
  layers.py     Layer gets: source, levels (FL list or None), fhrs, colour bins/legend, units
  render.py     tile math + colorize + PNG (sampler-agnostic)
  app.py        /api/layers, /api/runs/latest?source=, /api/layers/{name}/legend, /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png?level=FL340
  awc.py        M5: AWC Data API client (pirep, airsigmet, isigmet, gairmet) -> GeoJSON, TTL cache
  turbulence.py M7: numpy port of legacy GTG-style diagnostics
web/            Leaflet default, Google optional; layer/level/fhr controls driven by /api/layers
legacy/         everything archived with git mv (M2)
```

Rationale for the refinements:
- **Level as a query parameter** (`?level=FL340`), not a path segment. Existing URLs stay valid, the parameter is optional for surface layers, and it shows up in the OpenAPI page. The cache path adds a level directory (`data/tiles/<layer>/<run>/<fhr>/<level|sfc>/<z>/<x>/<y>.png`).
- **Projected sampler via pyproj** instead of a hand-written LCC formula. It covers both CONUS Lambert and AK polar stereographic from GRIB keys, has verified exactness, and ships Windows wheels. Tiles outside the domain return a 200 fully transparent PNG, which keeps every map library happy.
- **Select DAFS records by idx strings, not cfgrib names**, because `tablesVersion=2` makes eccodes report `unknown`. Each record is fetched alone (one field per file), so `open_field` simply takes the single data variable.
- **FL → height:** GTG levels are `int(ft × 0.3048)` m (FL340 → `10363 m above mean sea level`). IFI levels keep one decimal (FL005 → `152.4 m`, FL100 → `3048 m`). Match on |level_m − ft × 0.3048| < 1 m, not on exact strings.

Alternatives (options, not decisions): MapLibre GL instead of Leaflet (vector basemaps); TiTiler/COG if hosting grows; ingesting the whole GTG file per fhr for animation speed (157 MB/fhr, not worth it locally).

## Decisions needed from the user

1. **CLAUDE.md edits.** Agents may not change `CLAUDE.md`. Please apply these edits yourself, or explicitly tell the generator it may apply them in M2. (a) The repo table: root `app.py` is now `legacy/app.py`, and after M2 all legacy dirs live under `legacy/`; add the new `wogm/`, `web/`, `tests/`, `docs/` rows. (b) "keys go in an untracked `.env` / `config.local.js`" → "keys go only in the git-ignored `web/config.local.js` (no `.env` is used yet)". (c) The default map is Leaflet + OSM, with Google Maps optional. (d) Licence: MIT.
2. **Branch strategy for round 2.** Default (used unless you say otherwise): create `reactivate/M2` from `reactivate/M1` and stack later milestones the same way. The alternative is to merge `reactivate/M1` into `main` first. Nothing is committed, merged or pushed without your request.
3. **Optional: a Google Maps key for verifying Google mode in M3.** If you put a referrer-restricted key in the git-ignored `web/config.local.js`, the generator can check Google mode in a browser. Otherwise Google mode stays marked UNVERIFIED (default).

Non-blocking user actions: delete the local, git-ignored `googlemap.key` (the key is already deleted on Google's side).

### Answers already given (kept in force)
- 2026-12-09: the old key was deleted by the user (no rotation pending, no history rewrite). All code is the user's own and may be ported; it stays in the public repo. Default map is the free Leaflet + OSM; Google Maps optional via `MAP_PROVIDER`. Local-only hosting. Global coverage for GFS layers, f000–f048 every 3 h, max zoom 7. Legacy code goes in `legacy/` inside this repo.
- 2026-12-10: **MIT licence** (copyright holder "Huang Wei"). **M4a (DAFS GTG v4 + IFI) comes before M4 (FL winds/temperature).**
- 2026-12-10 (round-2 answers): round-2 plan **approved**. (1) CLAUDE.md edits applied by the orchestrator at the user's request. (2) Branch strategy: stacked; `reactivate/M2` from `reactivate/M1`, and so on. (3) No Google Maps key; Google mode stays UNVERIFIED. Start M2.

### Planner decisions this round (no user input needed)
- **M5 and M6 are merged** into one milestone (M5: AWC PIREP + SIGMET/G-AIRMET). They share one API client, cache, GeoJSON normalisation and toggle UI. The number M6 is retired.
- **M7 is re-scoped** to "global GTG-style diagnostics from GFS, benchmarked against DAFS GTG v4 and scored against PIREPs". This replaces the unverifiable Fortran-equivalence criterion. It runs after M4, because it reuses M4's isobaric-level ingest.
- **Order (numbers are historical, not sequence):** M2 → M2b → M3 → M4a → M5 → M4 → M7 → M8.
- **Scope of M4a:** CONUS GTG (EDPARM, the combined per-level max EDR) and CONUS IFI (probability and severity). Alaska IFI, the CAT/MWT/CIT components and SLD are stretch tasks. DAFS is regional by nature, and that does not conflict with "global" for the GFS layers.
- **The M3 slider is layer-driven** (fhrs come from `/api/layers`), so GFS 3-hourly and DAFS hourly layers share one UI.
- Every layer and the page footer carry a "Not for operational use" notice (in M3).
- The LICENSE year line defaults to `Copyright (c) 2015-2026 Huang Wei` (the code dates from 2015). You can change it at review time.

## Milestones

Conventions: Python 3.12 via `uv`; all downloads go under the git-ignored `data/` (scratch checks under the OS temp dir); secrets only in git-ignored files; no commits, merges or pushes unless the user asks; the WORKLOG records every acceptance result as PASS / FAIL / UNVERIFIED.
**Windows shell notes for all acceptance criteria:** run them in **Git Bash** as written, or in **PowerShell** with these substitutions: `curl` → `curl.exe` (PowerShell 5 aliases `curl`), `cmd &` → run the server in a second terminal (or `Start-Process uv -ArgumentList 'run','uvicorn','wogm.app:app','--port','8000'`). Compare file bytes with `git hash-object <file>`, which works in both shells, instead of `sha256sum`. The server is `uv run uvicorn wogm.app:app --port 8000`. If port 8000 is busy, use 8001 and say so in the WORKLOG.

### M1 — GFS 2 m temperature tiles on a web map, served locally — **DONE** (`ce4c8e1`)
- Goal: open `http://127.0.0.1:8000/` and see a GFS 0.25° f000 2 m temperature overlay from the latest run.
- Result: all CLI/HTTP/test criteria PASS (WORKLOG M1; evaluator build check steps 1–13). Visual check PASS in Leaflet mode (M1a). Google-mode visual check is UNVERIFIED (no key) and moves to M3.

### M1a — Free map mode (Leaflet + OpenStreetMap) — **DONE** (`ce4c8e1`)
- Goal: a keyless default basemap.
- Result: Leaflet 1.9.4 (SRI-pinned) + OSM is the default when no key is set. A headless Chrome screenshot showed the overlay aligned with coastlines (WORKLOG M1a; evaluator step 14).

### M2 — Archive legacy code, repo hygiene, MIT licence, provider-neutral wording — **DONE** (reactivate/M2)
- Goal: the repo root contains only the new system plus `legacy/`, carries an MIT `LICENSE`, and no file describes the project as Google-only.
- Tasks:
  - [x] Branch per Decision 2 (default `git switch -c reactivate/M2` from `reactivate/M1`).
  - [x] `git mv` into `legacy/`: `gfs/`, `tod/`, `sigwx/`, `sigwx.ngwx/`, `uvmap/`, `weather-map-tool/`, `weather-map-tool.zip`, `jsf/`, `src/`, `test/`, `tst/`, `tmp/`, `index.html`, `main.html`, `cntr.html`, `helpers.js`, `t.html`, `tbl.html`, `loging.html`, `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info`.
  - [x] `git rm` the junk: `._index.html`, `._main.html`, `sigwx/._sigwx.html`, `sigwx/._weatherongooglemap-edf0ada8eb8a.json`, `sigwx.ngwx/sigwx/._slice_sigwx.sh`, `weather-map-tool/._WeatherMapTool.html`, `weather-map-tool/test/._index.html`, `weather-map-tool/test/._sigwx.html`, `sigwx/sigwx.html.orig` (remove them before or after the move, but only once). The `*-orig` files in `sigwx.ngwx/test-bin/` move with their dir.
  - [x] `.gitignore`: change `sigwx/weatherongooglemap-edf0ada8eb8a.json` to `**/weatherongooglemap-*.json`; add `._*` and `.DS_Store`.
  - [x] Create `legacy/README.md`: map each legacy dir to its replacement (`wogm/gfs.py`, `wogm/app.py`, M4a/M5/M7, or "none"). Note the git-fat placeholders (`utilities.so`, `toolsUI-4.6.jar`), the macOS-only `gtg.so`, and that nothing invokes git-fat (`legacy/sigwx.ngwx/.gitfat` is kept inert).
  - [x] Create `LICENSE`: standard MIT text, `Copyright (c) 2015-2026 Huang Wei`. Add `license = "MIT"` and `license-files = ["LICENSE"]` to `pyproject.toml` (keep the version pins unchanged).
  - [x] Provider-neutral wording. `pyproject.toml` `description` → `"Self-hosted aviation-weather map tiles from public NOAA data (FastAPI; Leaflet/OSM by default, Google Maps optional)"`. `wogm/app.py` FastAPI `description` → the same idea. `web/index.html` `<title>` → `wogm: weather tiles`. Rewrite the `web/main.js` line 1 comment and the `wogm/__init__.py` docstring to match.
  - [x] `wogm/app.py` `/config.js` stub: add `MAP_PROVIDER: ""` to the stub object. `web/config.example.js` already has it.
  - [x] README image: with the server running, create `docs/img/screenshot.png` with headless Chrome, e.g. `"/c/Program Files/Google/Chrome/Application/chrome.exe" --headless=new --disable-gpu --user-data-dir="$TEMP/wogm-chrome" --window-size=1400,900 --virtual-time-budget=20000 --screenshot="$PWD/docs/img/screenshot.png" http://127.0.0.1:8000/`. Check the image visually; it must show the OSM attribution. Remove the "Placeholder" comment from `README.md`. If the screenshot cannot be produced, remove the image embed instead and record that.
  - [x] Fix paths broken by the moves in `README.md` and `docs/LEGACY.md` (links to root legacy files → `legacy/...`). The documenter phase does the full doc refresh.
  - [x] `harness/WORKLOG.md`: append an "M2" entry. In it, note that the M1 "USER: rotate the key" item is resolved (key deleted 2026-12-09) and that M1/M1a are committed in `ce4c8e1`. Do not rewrite the old entries.
  - [x] Only if the user authorised it (Decision 1): apply the listed `CLAUDE.md` edits (applied by the orchestrator at the user's request, 2026-12-10).
- Acceptance criteria:
  - Root contents (Git Bash): `git ls-files --cached --others --exclude-standard | cut -d/ -f1 | sort -u` prints exactly: `.claude .gitignore .python-version CHANGELOG.md CLAUDE.md LICENSE README.md docs harness legacy pyproject.toml tests uv.lock web wogm` (one per line). PowerShell equivalent: `git ls-files --cached --others --exclude-standard | % { ($_ -split '/')[0] } | Sort-Object -Unique`. This includes untracked non-ignored files, so no staging is needed, and it ignores `data/` and `googlemap.key`. After M2b the list also includes `.github`.
  - `git status --porcelain` shows the moves as renames. In particular, `git status --porcelain -- gfs/gtg.f90 legacy/gfs/gtg.f90` prints `R  gfs/gtg.f90 -> legacy/gfs/gtg.f90`. The deletions show as `D`, and the other legacy paths have no content changes: `git diff --cached -M --name-status | cut -c1-4 | sort | uniq -c` shows only `R100` lines plus the 9 junk `D` lines (do not add a `-- legacy` pathspec: it hides the source paths from rename detection). (`git log --follow -- legacy/gfs/gtg.f90` showing `3d93b3b` only works after the user commits; record it as "deferred to commit".)
  - `git ls-files | grep -E '(^|/)\._|\.orig$'` prints nothing.
  - `git grep -n -i "google maps front-end\|for google maps\|weather on google maps" -- pyproject.toml wogm web` prints nothing (exit 1).
  - `LICENSE` exists, and its first line is `MIT License`. `uv run python -c "import tomllib;print(tomllib.load(open('pyproject.toml','rb'))['project']['license'])"` prints `MIT`.
  - `uv run python -c "from PIL import Image; print(Image.open('docs/img/screenshot.png').size)"` prints `(1400, 900)`, and `git grep -n "Placeholder" -- README.md` prints nothing. If the embed was removed instead, `git grep -n "docs/img/screenshot.png" -- README.md` prints nothing.
  - `curl -s http://127.0.0.1:8000/config.js` (no `config.local.js` present) contains `MAP_PROVIDER`.
  - `uv sync` exits 0, and `uv run pytest -q` passes (33 or more tests).
- Out of scope: editing legacy code; history rewrite; docs refresh beyond broken links (documenter phase).

### M2b — Tooling and small API fixes — **DONE** (reactivate/M2b; CI run UNVERIFIED until push)
- Goal: lint and CI exist, the test warning is gone, and a missing GFS run returns 404.
- Tasks:
  - [x] `pyproject.toml`: add `ruff==0.17.6` and `httpx2==2.18.1` to the dev group (check that Starlette's TestClient picks up `httpx2`; if it does not, keep `httpx` and note why). Add `[tool.ruff]` (line-length 110, target py312, rules `E,F,I,UP,B`). Run `uv lock`.
  - [x] Fix the ruff findings in `wogm/` and `tests/` (formatting-only changes are OK; no behaviour changes).
  - [x] Create `.github/workflows/ci.yml`: on push and pull request, `astral-sh/setup-uv`, `uv sync --locked`, `uv run ruff check .`, `uv run pytest -q`, on `ubuntu-latest` and `windows-latest`.
  - [x] `wogm/gfs.py` / `wogm/app.py`: when both AWS and NOMADS answer 404 for an explicit run, raise a `RunNotFound` and map it to **404** (keep 502 for other upstream errors). Add a test in `tests/test_app.py` with a monkeypatched fetch.
- Acceptance criteria:
  - `uv run ruff check .` exits 0.
  - `uv run pytest -q` passes, with no `StarletteDeprecationWarning` in the summary (or the WORKLOG explains why it stays).
  - With the server running, `curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8000/tiles/t2m/2030010100/0/0/0/0.png` prints `404` (PowerShell: `curl.exe ... -o NUL`).
  - `.github/workflows/ci.yml` exists. The CI run itself is **UNVERIFIED** until the user pushes.
- Out of scope: pre-commit hooks, type checking.

### M3 — Forecast-hour slider, legend, per-layer metadata, Google-mode parity — **DONE** (reactivate/M3; Google mode UNVERIFIED, no key)
- Goal: a slider steps through f000–f048 (every 3 h) of the latest GFS run, with the UTC valid time, a colour legend and a "Not for operational use" note. The controls are driven by `/api/layers`, so M4a's hourly DAFS layers plug in unchanged.
- Tasks:
  - [x] `wogm/gfs.py`: `fetch --fhrs 0-48:3`, and write a manifest `data/gfs/<run>/manifest.json` (`{run, fhrs, fields}`).
  - [x] Create `wogm/sources.py`: a `Source` with `name`, `validate_run(run_id)` (GFS: hour % 6 == 0; DAFS later: any hour), `latest_run()`, and `fhrs`. Move the GFS run validation out of `gfs.parse_run_id`'s hard error, or keep it and call it via the source.
  - [x] `wogm/layers.py`: add `source`, `fhrs`, `levels` (None for surface), and legend data (`bins` or a continuous range) to `Layer.to_dict()`.
  - [x] `wogm/app.py`: `FHRS` comes from the layer (t2m: 0–48 step 3). Make `/api/runs/latest?source=gfs` read the manifest (falling back to discovery). Add `/api/layers/{name}/legend` (JSON colour stops; PNG optional). Accept an optional `?level=` (validated against `layer.levels`; 400 if given for a surface layer, 404 for an unknown level), and add a level segment to the cache path.
  - [x] `web/main.js`, `web/index.html`, `web/style.css`: add an `<input type=range>` over the layer's fhrs, a valid-time label (`run + fhr`, UTC), an opacity control, a legend from the legend endpoint, keyboard arrows, a footer note "Not for operational use. Data: NOAA." Support the URL parameters `?layer=&fhr=&level=` (needed for headless screenshots).
  - [x] Google mode: add a NOAA attribution control (a custom control div), and handle z > 7 consistently with Leaflet. Either request the parent z7 tile and scale it in `getTileUrl` (not possible for `ImageMapType`), or keep the overlay at `maxZoom` 7 and state in the README that the Google overlay hides above z7. Pick the second unless the first proves simple; document either way.
  - [x] Tests: manifest round-trip (`tests/test_gfs.py`); the legend endpoint, `fhr` outside the list → 404, and `level` on a surface layer → 400 (`tests/test_app.py`).
- Acceptance criteria:
  - After `uv run python -m wogm.gfs fetch --latest --fhrs 0-48:3 --var TMP --level "2 m above ground"`, `curl -s http://127.0.0.1:8000/api/runs/latest?source=gfs` lists 17 fhrs.
  - `curl -s -o data/f00.png http://127.0.0.1:8000/tiles/t2m/latest/0/2/1/1.png` and `.../latest/24/2/1/1.png -o data/f24.png` both give 200, and `git hash-object data/f00.png data/f24.png` prints two different hashes.
  - `curl -s http://127.0.0.1:8000/api/layers/t2m/legend` returns JSON with at least 2 colour stops.
  - `uv run pytest -q` and `uv run ruff check .` pass.
  - Visual: headless Chrome screenshots of `http://127.0.0.1:8000/?layer=t2m&fhr=0` and `...&fhr=24` saved to `data/m3_f00.png` and `data/m3_f24.png`. They must differ, show the legend, the valid-time label and the footer note. Otherwise mark UNVERIFIED.
  - Google mode: browser check if the user supplied a key (Decision 3); otherwise **UNVERIFIED** (code review only).
- Out of scope: run picker, animation playback (optional stretch), multiple GFS fields.

### M4a — NOAA DAFS GTG v4 turbulence and IFI icing tiles (CONUS) — **DONE** (reactivate/M4a; stretch items not done)
- Goal: select "Turbulence (GTG, EDR)" or "Icing probability / severity (IFI)", a flight level and an hourly forecast, and see the 3 km NOAA DAFS grid as XYZ tiles over CONUS. Tiles outside the domain are transparent.
- Verified facts this milestone relies on (2026-12-10, see Dependency health): URL `https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/dafs.YYYYMMDD/dafs.tHHz.{gtg.3km.conus|ifi.3km.conus|ifi.3km.ak}.fFFF.grib2[.idx]` (no `HH/` subdir). Hourly cycles. GTG f000–f018, IFI f001–f018. Retention is about 2 days. idx var strings: `EDPARM`, `CATEDR`, `MWTURB`, `var discipline=0 master_table=2 parmcat=19 parm=50` (CIT), `MXEDPRM` (`entire atmosphere`), `ICPRB`, `SIPD`, `var discipline=0 master_table=2 parmcat=19 parm=37` (icing severity). Level strings: `"<m> m above mean sea level"`. CONUS grid: Lambert conformal, as listed above.
- Tasks:
  - [x] `pyproject.toml`: add `pyproj==3.8.0`, then run `uv lock`.
  - [x] Create `wogm/dafs.py`. Provide `idx_url(run, product, fhr)`, `grib_url(...)`, `latest_run(product, fhr)` (HEAD the idx, stepping back 1 h up to 6 h), `fl_to_level_m(fl)` and `find_level(entries, var, fl)` (match within 1 m of `fl*100*0.3048`), and `fetch_field(run, product, fhr, var, fl) -> Path` (reuse `gfs.parse_idx`, a Range GET of one record, atomic write to `data/dafs/<run>/<product>_<var-slug>_FL<nnn>_f<FFF>.grib2`). Add a CLI `python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340`. Use a generic User-Agent and a 1 MB-ish request per tile field. Never download whole files.
  - [x] `wogm/dafs.py` `open_field(path)`: open with cfgrib (`indexpath=""`), take the single data variable (its name will be `unknown`), mask missing values to NaN, and attach the projection from the GRIB keys (`gridType`, `LaDInDegrees`, `LoVInDegrees`, `Latin1/2InDegrees`, `orientationOfTheGridInDegrees`, first-point lat/lon, `DxInMetres`/`DyInMetres`, `Nx`/`Ny`, R = 6371229 for shapeOfTheEarth 6) as attrs. cfgrib exposes them as `GRIB_*` attrs; otherwise read them with eccodes.
  - [x] Create `wogm/grids.py`. Write `projected_sampler(attrs) -> callable(lon, lat) -> (fi, fj)`, using pyproj `+proj=lcc +lat_1 +lat_2 +lat_0=LaD +lon_0=LoV +R=6371229` or `+proj=stere +lat_0=90 +lat_ts=LaD +lon_0=orientation +R=6371229`. Origin = forward(first point); fi = (x − x0)/Dx; fj = (y − y0)/Dy (`jScansPositively=1`). Add bilinear interpolation on (fj, fi) and NaN outside `[0, N−1]`. Move the current `render.sample` behind a `latlon` branch, so `render_tile` picks the sampler from the DataArray attrs.
  - [x] `wogm/sources.py`: add a `dafs` source (hourly runs, product-specific fhrs: gtg 0–18, ifi 1–18).
  - [x] `wogm/layers.py`: add `gtg_edr`. Source dafs/gtg, var `EDPARM`, levels FL010–FL450 in steps of 10 (UI default FL340), units `m^(2/3) s^-1`, discrete bins `[0.15, 0.20, 0.44, 0.79]` (AWC GFA medium-aircraft thresholds, cited in a comment), values below 0.15 transparent. Add `ifi_prob`: dafs/ifi, `ICPRB`, FL010–FL300 in steps of 10 (UI default FL100), 0–1 shown as %, values < 0.05 transparent. Add `ifi_sev`: dafs/ifi, parm=37, codes 1–4 = trace/light/moderate/severe (table 4.228), 0 transparent, categorical colours.
  - [x] `wogm/app.py`: route DAFS layers through the dafs source. `fhr` is validated per layer. A tile fully outside the grid returns 200 with a transparent PNG, and the empty tile is cached too. Bound the in-memory field cache by bytes (one 3 km field is about 7.6 MB as float32; cap at about 200 MB).
  - [x] `web/main.js`: a layer selector (t2m / GTG / IFI prob / IFI severity) and a level selector populated from `layer.levels`. The fhr slider uses `layer.fhrs` and the DAFS run label. Show the attribution "NOAA/NWS DAFS (GTG v4, IFI v2)" for DAFS layers.
  - [x] Tests (offline). `tests/fixtures/dafs_gtg_sample.idx`: about 6 real lines copied from `dafs.t00z.gtg.3km.conus.f003.grib2.idx`, including an `EDPARM` FL340 line, a `parm=50` line and the last line. Do the same for `tests/fixtures/dafs_ifi_sample.idx`. `tests/test_dafs.py`: idx parsing with var strings that contain spaces; FL → level matching for both rounding styles (`10363` and `3048`/`152.4`); URL building (flat dir); fhr validation (IFI f000 rejected). `tests/test_grids.py`: (a) the projected sampler maps the four verified CONUS corners to grid indices (0,0), (1798,0), (0,1058), (1798,1058) within 1e-6. Corners (lat, lon east): (21.138123, 237.280472), (21.140547, 287.710282), (47.838623, 225.904520), (47.842195, 299.082807). Do the same for the AK corners (41.612949, 185.117126), (51.725560, 231.526897), (55.605448, 156.436843), (76.337657, 244.224263) at (0,0), (1298,0), (0,918), (1298,918). (b) A synthetic LCC field whose value is its own latitude, sampled at tile pixel centres, reproduces latitude within 0.05°. (c) Points over Europe return NaN.
- Acceptance criteria:
  - `uv sync` exits 0; `uv run python -c "import pyproj; print(pyproj.__version__)"` prints `3.8.0`.
  - `uv run pytest -q` and `uv run ruff check .` pass.
  - `uv run python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340` prints a 10-digit run (any hour) and writes `data/dafs/<run>/gtg_EDPARM_FL340_f001.grib2` of 0.3–3 MB. It does not download the full 157 MB file: the WORKLOG records the byte count.
  - With the server running, `curl -s -o data/gtg_in.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340"` prints `200 image/png`. Then `uv run python -c "from PIL import Image; print(Image.open('data/gtg_in.png').getextrema()[3])"` prints an alpha range whose max is > 0 (z4/3/5 covers 112.5–90° W, 41–56° N; its southern part overlaps the CONUS grid). Turbulence may be below the 0.15 threshold everywhere in quiet weather. If the max alpha is 0, repeat with `gtg_edr` at FL100–FL450 or `ifi_prob` before calling it FAIL.
  - `curl -s -o data/gtg_out.png -w "%{http_code}\n" "http://127.0.0.1:8000/tiles/gtg_edr/latest/1/4/8/8.png?level=FL340"` prints `200`, and its alpha extrema are `(0, 0)` (outside CONUS).
  - `curl -s -o NUL -w "%{http_code}\n" "http://127.0.0.1:8000/tiles/ifi_prob/latest/0/4/3/5.png?level=FL100"` prints `404` (IFI has no f000). Use `-o /dev/null` in Git Bash.
  - `curl -s http://127.0.0.1:8000/api/layers` lists `gtg_edr`, `ifi_prob` and `ifi_sev` with `source`, `levels` and `fhrs`.
  - Visual: a headless Chrome screenshot of `http://127.0.0.1:8000/?layer=ifi_prob&level=FL100&fhr=1`, saved to `data/m4a.png`. The overlay is confined to the CONUS domain and aligned with the US coastlines and Great Lakes. Otherwise mark UNVERIFIED.
- Stretch (optional, separate WORKLOG lines): `ifi_ak_prob` (polar stereographic; tests already cover the sampler); `gtg_cat`/`gtg_mwt`/`gtg_cit` components; `gtg_colmax` (`MXEDPRM`, no level); SLD hatch.
- Out of scope: archiving DAFS beyond NOMADS retention; GTG nowcast; WAFS.

### M5 — AWC PIREPs and SIGMET / G-AIRMET overlays (merged former M5 + M6) — **DONE** (reactivate/M5; Google mode UNVERIFIED, no key)
- Goal: toggle live PIREPs (turbulence/icing icons, colour by intensity) and current SIGMET, international SIGMET and G-AIRMET polygons on top of the tile layers. This is the public replacement for the legacy PIREP scripts and the proprietary SIGWX feed.
- Tasks:
  - [x] Create `wogm/awc.py`: one client for `https://aviationweather.gov/api/data/{pirep,airsigmet,isigmet,gairmet}?format=json` (generic User-Agent, 10 s timeout). Cache per (endpoint, params) server-side with a TTL of 5 min, so at most 1 upstream request per minute per endpoint. Normalise each response to a GeoJSON `FeatureCollection`. PIREP properties: time, FL, turbulence/icing intensity and type, aircraft, raw text. Advisory properties: hazard, severity, base/top FL, valid times. Truncation warning when the API returns 400 entries.
  - [x] `wogm/app.py`: `GET /api/pireps?bbox=&age=` (defaults: CONUS bbox, 2 h) and `GET /api/advisories?type=sigmet|isigmet|gairmet`.
  - [x] Create `web/img/pirep-turb-*.svg` and `pirep-ice-*.svg`, self-made (light/moderate/severe).
  - [x] `web/main.js`: Leaflet `L.geoJSON` layers with popups; Google mode uses `map.data` with an InfoWindow. Add toggles and a manual refresh; auto-refresh every 5 min. When a GTG/IFI layer at FL*n* is shown, optionally filter PIREPs to ±2000 ft of FL*n* (the "verification overlay").
  - [x] Tests: `tests/fixtures/awc_pirep_sample.json`, `awc_airsigmet_sample.json`, `awc_isigmet_sample.json` and `awc_gairmet_sample.json`, recorded once (record the fetch date in a header comment of the test; no live network in tests). `tests/test_awc.py` covers normalisation, the cache TTL (monkeypatched clock) and the FL filter.
- Acceptance criteria:
  - `uv run pytest -q` and `uv run ruff check .` pass.
  - `curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"` and `curl -s "http://127.0.0.1:8000/api/advisories?type=isigmet"` both return JSON with `"type":"FeatureCollection"`. The feature count may be 0 at quiet times; record it.
  - Calling the same endpoint twice within 5 min makes only one upstream request. The test proves this, and the server log shows it.
  - Visual: a headless screenshot with PIREPs + `gtg_edr` FL340 saved to `data/m5.png`, otherwise UNVERIFIED.
- Out of scope: verification statistics (M7); WAFS SIGWX charts (no anonymous source verified).

### M4 — Flight-level wind speed and temperature from GFS (deprioritised)
- Goal: GFS wind speed (kt) and temperature at FL100/180/240/300/340/390 (≈700/500/400/300/250/200 hPa) as global layers, reusing the M3/M4a level selector.
- Tasks:
  - [ ] `wogm/gfs.py`: fetch `UGRD`/`VGRD`/`TMP`/`HGT` at `"<p> mb"` levels via idx (HGT is needed by M7).
  - [ ] `wogm/layers.py`: `wspd_fl` (from U/V, m/s → kt), `t_fl` (°C). The FL → hPa table comes from `legacy/gfs/convert_variable.ncl` / `tod_utils.ncl` `get_fl_pressure` where applicable; cite the line in a comment. Otherwise use the ICAO standard atmosphere.
  - [ ] Support two-variable layers in `app.get_field` (a derived field from U and V).
  - [ ] Tests: wind speed from U/V and the FL → hPa mapping.
- Acceptance criteria: `uv run pytest -q` passes. `curl -s -o data/w.png -w "%{http_code} %{content_type}\n" "http://127.0.0.1:8000/tiles/wspd_fl/latest/0/2/1/1.png?level=FL340"` prints `200 image/png`. `/api/layers` lists `wspd_fl` and `t_fl` with levels.
- Out of scope: wind barbs and streamlines.

### M7 — Global GTG-style diagnostics from GFS, benchmarked against DAFS GTG v4 and PIREPs (re-scoped)
- Goal: port the owner's legacy GTG diagnostics to numpy and serve a global `gfs_turb` index layer. Measure its skill over CONUS against DAFS GTG v4 EDR and PIREPs, instead of asserting Fortran equivalence.
- Tasks:
  - [ ] Create `wogm/turbulence.py`: one function per selected subroutine of `legacy/gfs/gtg.f90` (vertical wind shear, deformation, Ellrod TI1/TI2, Richardson number, DTF; named after the Fortran), with periodic-longitude finite differences on the 0.25° grid. Combine them into an index scaled to EDR-like units (method documented; the scaling follows `legacy/gfs/gtg_scale_utils.ncl`).
  - [ ] `wogm/layers.py`: `gfs_turb` with FL levels and the same EDR bins as `gtg_edr`.
  - [ ] Create `wogm/verify.py` and the CLI `python -m wogm.verify --valid YYYYMMDDHH --fl 340`. Regrid DAFS EDPARM to the GFS 0.25° grid over CONUS (block mean), then compute the Pearson correlation and POD/FAR at EDR ≥ 0.20 between `gfs_turb` and DAFS. Score both against AWC PIREPs within ±1 h and ±2000 ft (ported from `legacy/gfs/turb_verification.ncl` / `turb_score.ncl`). Write `data/verify/<valid>_FL<nnn>.json`.
  - [ ] Tests: analytic fields in `tests/test_turbulence.py` (solid-body rotation gives zero deformation; linear shear gives a known VWS; a uniform field gives zero gradients) and contingency-table maths in `tests/test_verify.py`.
- Acceptance criteria: `uv run pytest -q` passes. `/tiles/gfs_turb/latest/6/2/1/1.png?level=FL340` returns 200 `image/png`. `uv run python -m wogm.verify --valid <a valid time within NOMADS DAFS retention> --fl 340` writes the JSON with `corr`, `pod`, `far`, `n_pireps`. The WORKLOG reports the numbers honestly; there is no pass threshold on skill this round.
- Out of scope: calibrating weights against PIREPs; Fortran numerical equivalence (no gfortran; `gtg.so` is macOS-only); a long-period archive (DAFS keeps about 2 days on NOMADS, so the benchmark is a snapshot).

### M8 — Scheduled ingest, cache bounds, exposure hardening, container
- Goal: one command or container keeps the latest GFS/DAFS data fresh, with a bounded disk cache, and the server is safe to expose beyond localhost.
- Tasks: `wogm/ingest.py --once|--loop` (poll for new GFS/DAFS cycles, fetch configured fields, optionally pre-render z0–z3, prune runs older than N and tiles above a size cap). Restrict explicit `run` values to runs in the manifest or the last N days (404 otherwise). Make the basemap URL configurable, with docs for a hosted or self-hosted basemap (OSM policy). Keep the "Not for operational use" disclaimer in the README and on the page (already done in M3). Write `Dockerfile` (python:3.12-slim + uv), `compose.yaml` and `.env.example` (data dir, cache caps, basemap URL).
- Acceptance criteria: `docker build -t wogm .` succeeds; `docker run --rm wogm uv run pytest -q` passes; `uv run python -m wogm.ingest --once --keep 2` leaves at most 2 runs per source under `data/gfs/` and `data/dafs/`; `curl -s -o NUL -w "%{http_code}\n" http://127.0.0.1:8000/tiles/t2m/2026010100/0/0/0/0.png` prints `404` (old run outside the window).
- Out of scope: cloud deployment, TLS, auth (hosting stays local-only per the user's answer).

## Risks
- **DAFS retention and availability.** NOMADS lists only about 2 days, and no AWS mirror was found, so DAFS layers need NOMADS online. Historic DAFS tiles disappear after about 2 days, and M7 benchmarks are snapshots. Mitigation: per-record range requests, a disk cache, and keeping verification JSON outputs.
- **DAFS format drift.** The fields use `tablesVersion=2`, so eccodes labels them `unknown`. DAFS v1.0 is new (SCN 25-80; an update notice exists), and its HRRR basis may change if NOAA replaces HRRR (not verified). Mitigation: select by idx strings plus parameter numbers, keep idx fixtures, and assert the grid keys at load (fail loudly when Nx/Ny/LoV change).
- **NOMADS throttling.** Heavy clients get blocked. Each tile field is about 1 MB, and fields are cached per (run, fhr, level). Never fetch full 157 MB files.
- **Memory and latency for 3 km fields.** About 7.6 MB per field; a byte-bounded cache is required (M4a). First-tile latency includes the download (about 1 s measured for 1 MB).
- **Quiet-weather acceptance.** GTG/IFI tiles can be legitimately empty above the display thresholds. The M4a criteria allow alternative levels or layers before declaring FAIL.
- **Google mode is still unverified.** Without a key it stays UNVERIFIED (Decision 3). Its overlay also behaves differently above z7.
- **OSM tile policy.** Fine for local development only. M8 makes the basemap configurable before any exposure.
- **Unbounded cache and arbitrary-run downloads** (evaluator step 12). Acceptable while local-only; fixed in M8.
- **Not authoritative.** A hobby or research tile server must not be used for flight planning. The disclaimer was added in M3, with the attribution to NOAA/NWS (and NOAA/NWS AWC for the M5 overlays).
- ~~Stale `CLAUDE.md`~~ — resolved 2026-12-10 (orchestrator applied the edits at the user's request).
- **GFSv17.** 0p50/1p00 removal and possible record changes; mitigated by 0p25-only and idx-string selection.

### Could not verify (this round)
- The exact meaning of the IFI `SIPD` value −0.1 (the observed minimum; probably "no SLD / not applicable", while NCEP's table points SIPD at code table 4.207, which does not match continuous values). M4a treats values < 0 as transparent and keeps SLD as a stretch task.
- Whether DAFS exists on AWS or another long-retention mirror (only one guessed bucket name was probed).
- The NOMADS retention policy for DAFS. "About 2 days" comes from the listing on 2026-12-10, not from documentation.
- The contents of the DAFS update notice (`scn25-80_Update_DAFS_aad.pdf`); only the original SCN 25-80 text was read.
- Google Maps mode rendering (no key), as in round 1.
- Whether NOAA plans to change DAFS's HRRR basis (e.g. to RRFS) and when.
- The CI workflow run, until the user pushes (M2b).
