# Re-activation plan (round 1, 2026-12-09)

## Summary
- Nothing in the repo runs today. Every data source it uses is dead: the NCEP FTP host does not respond, ADDS `httpparam` returns 403, YQL was retired in 2019, and the internal universalweather/wdtinc hosts do not resolve. The stack (Python 2, NCL, G-WAN, a macOS-only `gtg.so`) is also obsolete.
- **Security issue that needs action now:** a Google API key (`AIza…`) is tracked in `googlemap.key` at HEAD. It was also inlined in `sigwx/sigwx.html` and `uvmap/uvmap.html` in commit `3d93b3b`, and the "hide key" commits did not remove it from history. `origin` is a **public** GitHub repo, so the key must be revoked or rotated.
- Target: Python 3.12 with xarray, cfgrib and numpy for the GFS 0.25° pipeline; on-demand XYZ PNG tiles from a small FastAPI app; a Google Maps JS front-end (dynamic `importLibrary` loader, key from an untracked config, `ImageMapType` overlay, time slider).
- M1 gives a visible result: GFS 2 m temperature tiles over Google Maps for the latest run, served locally. Later milestones add the time slider, archiving, winds, public PIREPs and SIGMETs, and a numpy port of the GTG diagnostics.
- The proprietary-looking code (`sigwx.ngwx/`, `uvmap/`, `weather-map-tool/`) is archived and not reused until the user confirms ownership. It is also already published in the public repo.

## Inventory

| Component | Tech | Deps | Runs today? | Action |
|---|---|---|---|---|
| GFS ingest: `gfs/get_gfs_data.py`, `get_gfs_data.sh`, `gen_nc.sh`, `convert2netcdf.ncl`, `gen_netcdf_file.ncl`, `convert_variable.ncl` | Python 2 (`print` statements, `Queue`), bash, wget, NCL | `http://www.ftp.ncep.noaa.gov/...` (no response); old path layout `gfs.YYYYMMDDHH/` (now `gfs.YYYYMMDD/HH/atmos/`); hard-coded `/Users/weihuang`, `/wxtiles/whuang` | No | Rewrite (Python 3 + cfgrib) |
| GTG turbulence: `gfs/gtg.f90`, `gtg.stub`, `gen_so.sh` (WRAPIT), `gtg.so`, `gtg_utils.ncl`, `gtg_scale_utils.ncl`, `turbulence.ncl` | Fortran 90 via NCL WRAPIT, NCL | NCL, gfortran; `gtg.so` is a **Mach-O (macOS) binary**, not usable on Linux or Windows; no Fortran compiler on this machine | No | Rewrite (port the diagnostics to numpy; keep the `.f90` file as the reference in `legacy/`) |
| PIREP + verification: `gfs/get_pirep.sh`, `decode_pirep.ncl`, `plot_pirep.ncl`, `pirep_scale.ncl`, `verify_turb.sh`, `turb_verification.ncl`, `score_turb.sh`, `turb_score.ncl`, `scatter_turb.sh` | bash, wget, NCL | ADDS `adds/dataserver_current/httpparam` (now HTTP 403, retired) | No | Rewrite (`/api/data/pirep`); verification is deferred |
| Tile pre-generation: `gfs/plot_a_tile.ncl`, `tile_scalar.ncl`, `tile_vector.ncl`, `pregen4domain.ncl`, `run_pregen_in_pool.py`, `queue4pregen.py`, `delete_image.py`, `update_json_files.py`, `eKeys*.json`, `wxtiles_*.ncl` | NCL, Python 2 | NCL 6.x; TMS (flipped-y) tile naming `z_/tile_x_y` | No | Rewrite (on-demand XYZ tiles + cache) |
| Tile-on-demand: `tod/` (NCL + `tod/shmNsem/*.c` SysV shm/semaphore server), `sigwx.ngwx/tod/` | NCL, C (Linux SysV IPC), G-WAN C++ servlet (not in the repo) | G-WAN, NCL, internal git host `hrdgitrepol01.universalweather.net` | No | Archive (replaced by FastAPI) |
| SIGWX pipeline: `sigwx.ngwx/` (bin, modules, installation, deploy scripts, git-fat) | bash, NCL, G-WAN, CentOS 6 yum list | `wdtinc.com` scrape, `*.universalweather.*` hosts; `utilities.so` and `toolsUI-4.6.jar` are 74-byte **git-fat placeholders** (the binaries are not in the repo) | No | Archive (proprietary until the user confirms otherwise) |
| SIGWX prototype: `sigwx/sigwx.html`, `sigwx/src/`, `sigwx/data/1440590400.*` (2015 sample) | HTML/JS, Maps `signed_in=true` | Proprietary-format text sample data | No | Archive |
| Front-end `uvmap/` | jQuery 1.11.3, jQuery UI, Knockout 3.2.0, Bootstrap 3, ion.rangeSlider, moment, OMS | Maps `libraries=visualization` (HeatmapLayer, decommissioned May 2026), `KmlLayer`, `google.maps.Marker`; `config.js` points at universalweather hosts and YQL | No | Archive; reuse UX ideas only (slider, layer menu) |
| Front-end `weather-map-tool/` + `weather-map-tool.zip` | jQuery 1.11.2, Knockout 3.2.0 | `FusionTablesLayer` (Fusion Tables shut down 2019), `sensor=false`, `MarkerImage` | No | Archive |
| Root prototype: `index.html`/`jsf/index.html` (framesets), `main.html`, `cntr.html`, `src/overlay.js`, `src/mo.html`, `helpers.js`, `t.html`, `tbl.html`, `loging.html`, `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info` | HTML/JS, NCL, ImageMagick notes | Maps `v=3.exp&signed_in=true`, tiles from local path `/Users/weihuang/gm/images/` | No | Archive (`src/overlay.js` is the conceptual ancestor of the new overlay) |
| `app.py` | Flask | Dangling `@app.route("/index")` decorator; `login` view never renders | No (decorator stacks on `login`; logic broken) | Archive; replace with `wogm/app.py` |
| Scratch: `test/` (Brython), `tst/` (projection tests), `tmp/` (paper.js subset, extension scripts) | JS/HTML | none of value | n/a | Archive |
| `googlemap.key` | plain text, 41 bytes, `AIza…` | Live-looking Google API key **tracked in a public repo** | n/a | Untrack (`git rm --cached`), gitignore, rotate the key (user) |
| Junk: 8 tracked `._*` AppleDouble files, `*.orig`, `*-orig` | macOS metadata / backups | none | n/a | Delete (`._*`, `*.orig`); move `*-orig` and `*.mod` with their parent dirs into `legacy/` |
| Local toolchain (this machine) | uv 0.13.13; CPython 3.9/3.12/3.15 via uv; Node 26; Docker 29 | No NCL, no gcc/gfortran; `python3` on PATH is the Microsoft Store stub | n/a | Use `uv` with Python **3.12** |

## Dependency health

Checked 2026-12-09 with live HTTP probes (generic user agent) and web search.

| Dependency | Status | Replacement | Source URL |
|---|---|---|---|
| Google Maps JS API `v=3.exp`, `signed_in=true`, `sensor=false` script-tag params | Deprecated/ignored. Current docs list only `key` (required) and loader options such as `v`, `libraries`, `language`, `region`. Exact removal date of `signed_in` **not verified** | Dynamic library import bootstrap (`google.maps.importLibrary`) or `@googlemaps/js-api-loader`; `v=weekly` | https://developers.google.com/maps/documentation/javascript/load-maps-js-api |
| Maps `visualization.HeatmapLayer` (used in `uvmap/`) | Deprecated 2025-05-27, decommissioned May 2026 | deck.gl HeatmapLayer, or server-rendered tiles | https://developers.google.com/maps/deprecations |
| Maps `google.maps.Marker`, `MarkerImage` | `Marker` deprecated Feb 2024 (no sunset yet); `MarkerImage` long removed | `google.maps.marker.AdvancedMarkerElement` (needs a Map ID) | https://developers.google.com/maps/deprecations |
| Maps `FusionTablesLayer` (used in `weather-map-tool/`) | Gone (Fusion Tables shut down Dec 2019) | GeoJSON via `map.data` | https://developers.google.com/maps/deprecations |
| Maps `ImageMapType`, `KmlLayer` | Alive | (keep `ImageMapType` for tiles) | https://developers.google.com/maps/documentation/javascript/examples/maptype-image-overlay |
| Maps client ID `client=gme-universalweather` (commented out in `uvmap.html`) | Premium-plan client IDs are being migrated to API keys; also not ours | API key restricted by HTTP referrer | https://developers.google.com/maps/premium/migrate-client-id |
| Google Maps billing | Alive. Since 2025-03-01 the $200 credit is replaced by free monthly usage per SKU (10k Essentials, 5k Pro, 1k Enterprise). Free cap for Dynamic Maps specifically **not verified** | Option: MapLibre GL JS / Leaflet with OSM-based basemaps (no Google billing) | https://developers.google.com/maps/billing-and-pricing/march-2025 |
| NCL 6.x | Maintenance mode since Feb 2019 (6.6.x last feature release), no EOL date; not installed here | Python: xarray + numpy + matplotlib (GeoCAT-comp/viz for NCL-equivalent functions) | https://www.ncl.ucar.edu/Document/Pivot_to_Python/ |
| NCL WRAPIT (Fortran glue) | Same as NCL | numpy (or f2py/numba if performance needs it) | https://www.ncl.ucar.edu/Document/Tools/WRAPIT.shtml |
| G-WAN web server | Proprietary and effectively dead. No release activity found; `https://gwan.com` did not respond, `http://gwan.com` returned 200. Current status **not verified** | FastAPI + uvicorn (or Flask); nginx/Caddy in front if hosted | https://alternativeto.net/software/trustleap-g-wan-web-server/about |
| C SysV shm/semaphore queue (`tod/shmNsem`) | Code only (Linux-only IPC); its purpose (an NCL worker pool) is obsolete | In-process rendering + file cache; optional worker pool via `concurrent.futures` | n/a |
| jQuery 1.11.x | Gone (no 1.x releases since 2016). Current lines: 4.x (4.1.0), with 3.x security-only | Plain ES modules (no jQuery) | https://blog.jquery.com/ |
| jQuery UI 1.11 | Superseded (1.13/1.14) | Native `<input type="range">` | https://jqueryui.com/ |
| Knockout 3.2.0 | Dormant. 3.5.x is latest; reports of 3.5.2/3.5.3 maintenance releases in 2026 are **not verified** upstream | Plain JS (state is small), or a tiny reactive lib if needed | https://github.com/knockout/knockout/releases |
| Bootstrap 3 | EOL 2019-07-24 | Plain CSS (or Bootstrap 5 if a framework is wanted) | https://blog.getbootstrap.com/2019/07/24/lts-plan/ |
| Yahoo YQL `query.yahooapis.com` | Gone (retired 2019-01-03); host did not respond | Not needed (call public APIs directly from the server) | https://en.wikipedia.org/wiki/Yahoo_Query_Language |
| NCEP FTP `www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod` | Gone from here: no response over HTTP or HTTPS | NOMADS HTTPS or AWS Open Data | https://nomads.ncep.noaa.gov |
| NOMADS `pub/data/nccf/com/gfs/prod/gfs.YYYYMMDD/HH/atmos/` | Alive (HTTP 200; runs 20261207–20261209 listed) | — | https://nomads.ncep.noaa.gov/pub/data/nccf/com/gfs/prod/ |
| NOMADS GRIB filter `filter_gfs_0p25.pl` | Alive (TMP 2 m subset for 2026120900 f000 returned 200, ~0.87 MB) | — | https://nomads.ncep.noaa.gov/cgi-bin/filter_gfs_0p25.pl |
| GFS `pgrb2.0p50` / `pgrb2.1p00` (legacy default `0p50`) | Alive today (0p50 present on AWS for 2026120900). **Proposed for removal with GFSv17** (PNS 26-30, comments closed 2026-05-16). Final decision and v17 date **not verified** | Use `pgrb2.0p25` only | https://www.weather.gov/media/notification/pdf_2026/pns26-30_CommentsGFSv17_ProductRemoval.pdf |
| AWS Open Data `noaa-gfs-bdp-pds` | Alive (anonymous S3 listing and `.idx` fetch OK; `TMP:2 m above ground` found in the f000 idx) | — (primary source: byte-range via `.idx`) | https://registry.opendata.aws/noaa-gfs-bdp-pds/ |
| ADDS `adds/dataserver_current/httpparam` (PIREPs) | Gone (HTTP 308 then 403) | AWC Data API `https://aviationweather.gov/api/data/pirep` (needs `bbox` or `id`+`distance`; verified to return JSON PIREPs), plus `airsigmet`, `isigmet`, `gairmet` (isigmet returned 200). Limit is 100 req/min; set a custom User-Agent | https://aviationweather.gov/data/api/ |
| ecCodes / cfgrib (new) | Alive. On Windows the `eccodes` PyPI package bundles the binary library; cfgrib supports Windows. Wheel availability for Python 3.15 **not verified**, so pin 3.12 | — | https://pypi.org/project/eccodes/ , https://pypi.org/project/cfgrib/ |
| `*.universalweather.net/.com`, `*.universalweather.rdn` (git-fat), `universalwx.wdtinc.com`, `core-dev.universalweather.net` | Unreachable from here (no response); proprietary or internal | Public NOAA/AWC sources | (internal; no public URL) |
| `nathe.co.ke/universal/img/...` (PIREP icons) | Unreachable (no response) | Self-made SVG icons in `web/img/` | (third party) |
| NetCDF-Java ToolsUI 4.6 jar | Only a git-fat placeholder in the repo; NetCDF-Java is now 5.x | Not needed | https://www.unidata.ucar.edu/software/netcdf-java/ |
| MapLibre GL JS / Leaflet (alternatives) | Alive. Not probed in this round | Option, not a decision | https://maplibre.org , https://leafletjs.com |

## Target architecture

**Recommendation: adopt the default, with two refinements.**

```
data/ (git-ignored cache)
  gfs/<YYYYMMDDHH>/<var>_f<FFF>.grib2      <- wogm.gfs: AWS .idx byte-range (primary) / NOMADS filter (fallback), 0p25 only
  tiles/<layer>/<run>/<fhr>/<z>/<x>/<y>.png <- wogm.render cache

wogm/ (Python 3.12 package, uv + pyproject.toml, pinned)
  gfs.py      latest-run discovery, subset download, open with xarray+cfgrib
  layers.py   layer registry: name -> (GRIB selector, units, colormap, range)
  render.py   XYZ tile -> lon/lat grid (Web Mercator) -> bilinear sample -> RGBA PNG (numpy + matplotlib colormap + Pillow)
  app.py      FastAPI: GET /api/layers, GET /api/runs/latest, GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png, static /web
  pirep.py    (later) AWC Data API client -> GeoJSON
web/
  index.html, main.js (ES module), style.css, config.example.js, config.local.js (git-ignored: MAPS_API_KEY, MAP_ID)
legacy/       everything archived with git mv
tests/        pytest: tile math, rendering, idx parsing, server smoke test
```

Rationale:
- **Python 3 + xarray/cfgrib** replaces NCL and Python 2. It is maintained, installs as wheels on Windows and Linux, and the GTG Fortran diagnostics (finite differences on a lat/lon grid) port directly to numpy.
- **Refinement 1: render tiles with numpy, matplotlib colormaps and Pillow, not cartopy.** A raster tile only needs the Web Mercator pixel-to-lat/lon transform, interpolation and a colormap. Cartopy adds GEOS/PROJ weight and is only worth it later for contour or vector layers. Rendering is done on demand and cached on disk, which replaces both the NCL pre-generation pool and the G-WAN/shm tile-on-demand server.
- **Refinement 2: use standard XYZ tile addressing** (Google/OSM). The legacy code used TMS with a flipped y (`bound - y - 1`). XYZ keeps the tile server provider-agnostic, so a later switch to MapLibre or Leaflet only touches `web/`.
- **FastAPI** gives tiles and JSON from one small process with an automatic OpenAPI page and a trivial `TestClient` smoke test. Flask would also work. Choosing FastAPI is not a user decision.
- **Front-end:** one HTML page using the Google Maps dynamic `importLibrary` bootstrap. The key and Map ID come from `web/config.local.js` (served only when present; `config.example.js` is committed). It uses an `ImageMapType` overlay with opacity, a native range input for the time slider, and a legend rendered from `/api/layers`. No framesets, jQuery, Knockout or Bootstrap.
- **Data source:** AWS `noaa-gfs-bdp-pds` with `.idx` byte ranges is primary. It is anonymous, avoids NOMADS throttling and keeps past runs. The NOMADS GRIB filter is the fallback for the freshest cycle. Only `0p25` is used, because 0p50 and 1p00 are slated for removal.

Alternatives (options, not decisions):
- MapLibre GL JS or Leaflet with an OSM-based basemap avoids Google billing and keys. The tile server is unchanged.
- Pre-render low zooms (z0–z4) on ingest and render higher zooms on demand. This is a later performance option (see M7).
- Cloud-optimized output (Zarr or COG with TiTiler) if hosting scales up. This is overkill for now.

## Decisions needed from the user

1. **URGENT: revoke or rotate the Google API key.** It is committed in a public GitHub repo (`googlemap.key` at HEAD, plus inline in `sigwx/sigwx.html` and `uvmap/uvmap.html` in commit `3d93b3b`). Rotate it in Google Cloud Console no matter what else happens, and restrict the new key by HTTP referrer and to the Maps JavaScript API. Also decide whether to rewrite history (`git filter-repo` plus a force-push to `origin/main`). The planner and generator will not do that without explicit approval, and rotation alone is enough to neutralize the leak.
2. **Ownership and licensing** of `sigwx.ngwx/`, `uvmap/`, `weather-map-tool/` (+ `weather-map-tool.zip`), `sigwx/data/`, and `tod/` (whose README references a former employer's internal repo and a colleague). Also confirm whether `gfs/` (GTG `gtg.f90`, PIREP verification) is your own work and free to port. Separately, decide whether the proprietary-looking code should stay in a **public** repo at all (options: make the repo private, remove those dirs and rewrite history, or leave as is).
3. **Map provider:** Google Maps (needs a billing-enabled key and, for advanced markers, a Map ID) or MapLibre/Leaflet with an OSM-based basemap (no key, no billing). The plan defaults to Google Maps, and the tile server works with either.
4. **Layer priority after M1.** Proposed order: time slider, then upper-level winds/temperature at flight levels, then PIREPs, then SIGMET/G-AIRMET, then GTG-style turbulence. Reorder as you like.
5. **Hosting and budget:** local-only for now, or a target such as a single small VM or container host. This also sets the disk budget for the GFS and tile cache and whether a scheduler (cron or systemd timer) is in scope.
6. **Geographic and temporal scope:** global or CONUS/North Atlantic only (AWC PIREPs are mainly US and North Atlantic), forecast hours (proposed f000–f048 every 3 h), and maximum zoom (legacy max was 7).
7. **History preservation style:** confirm `legacy/` inside this repo (the CLAUDE.md default) rather than a separate archive branch, given decision 2.

### User answers (2026-12-09)
1. Old key deleted by the user (2026-12-09). No history rewrite needed.
2. **All of the code is the user's own work** and is free to port and reuse, including `gfs/` (GTG, PIREP verification). It stays in the public repo for now.
3. Start with the **free** Leaflet + OpenStreetMap basemap (no key, no billing); keep Google Maps as an option via `MAP_PROVIDER`. The old key was deleted by the user (2026-12-09).
4. Keep the proposed order: time slider, then FL winds/temperature, then PIREPs, then SIGMET/G-AIRMET, then GTG turbulence.
5. Local-only for now.
6. Global coverage, f000–f048 every 3 h, max zoom 7.
7. Use `legacy/` inside this repo.

Approved: start M1.

## Milestones

Conventions for every milestone: work on branch `reactivate/M<n>` from `main`, do not commit, use `uv` with Python 3.12, keep all downloads under the git-ignored `data/`, and keep secrets only in git-ignored files.

### M1 — GFS 2 m temperature tiles over Google Maps, served locally
- Goal: open `http://127.0.0.1:8000/` and see a semi-transparent colored 2 m temperature overlay from the latest available GFS 0.25° run (f000) on a Google Map.
- Tasks:
  - [ ] Create `pyproject.toml` (project `wogm`, `requires-python = ">=3.12,<3.13"`, deps: `fastapi`, `uvicorn`, `xarray`, `cfgrib`, `eccodes`, `numpy`, `matplotlib`, `pillow`, `httpx`; dev: `pytest`). Generate `uv.lock` with `uv lock`.
  - [ ] Create `.python-version` (`3.12`).
  - [ ] Update `.gitignore`: add `data/`, `.env`, `web/config.local.js`, `googlemap.key`, `.venv/`, `__pycache__/`, `*.idx` caches under `data/`.
  - [ ] Run `git rm --cached googlemap.key`. This only untracks the file; the local copy stays. Do **not** print the key in logs or WORKLOG.
  - [ ] Create `wogm/__init__.py`.
  - [ ] Create `wogm/gfs.py` with: `latest_run(now) -> datetime` (probe AWS `gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.f000.idx`, stepping back 6 h until found); `parse_idx(text) -> list[IdxEntry]`; `fetch_field(run, fhr, var="TMP", level="2 m above ground") -> Path` (HTTP Range request on the AWS object, NOMADS filter fallback); `open_field(path) -> xr.DataArray`; and a CLI `python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"`.
  - [ ] Create `wogm/layers.py` with a registry containing `t2m` (TMP 2 m, K to °C, range -40..40, colormap `RdYlBu_r`, alpha 0.6).
  - [ ] Create `wogm/render.py` with: `tile_lonlat(z, x, y, size=256)` (XYZ, Web Mercator, pixel centers); `sample(da, lon, lat)` (bilinear, handling 0..360 longitude wrap and lat clipping to ±85.05); `render_tile(da, layer, z, x, y) -> bytes` (PNG RGBA, NaN transparent).
  - [ ] Create `wogm/app.py` (FastAPI) with: `GET /api/layers`; `GET /api/runs/latest` returning `{"run": "YYYYMMDDHH", "fhrs": [0]}`; `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` (`run` may be `latest`; disk cache under `data/tiles/`; returns 404 for out-of-range tiles and 400 for unknown layers); `GET /config.js`, which serves `web/config.local.js` if present and otherwise a stub that sets `MAPS_API_KEY=""` and logs a console warning; and static mounting of `web/`.
  - [ ] Create `web/index.html`, `web/main.js` (ES module: Maps dynamic `importLibrary("maps")`, `ImageMapType` with `getTileUrl` → `/tiles/t2m/latest/0/{z}/{x}/{y}.png`, `opacity` 0.6, `maxZoom` 7), `web/style.css`, and `web/config.example.js` (`window.WOGM_CONFIG = { MAPS_API_KEY: "", MAP_ID: "" }`).
  - [ ] Create `tests/test_render.py`: tile 0/0/0 covers lon -180..180; known tile corners; a synthetic DataArray renders to a 256x256 RGBA PNG; NaN gives alpha 0.
  - [ ] Create `tests/test_gfs.py`: `parse_idx` on a fixture `tests/fixtures/sample.idx` (a few lines copied from a real idx) computes byte ranges correctly, including the last record.
  - [ ] Create `tests/test_app.py`: TestClient smoke test (`/api/layers` returns 200; the tile endpoint with a monkeypatched field returns 200 `image/png`).
  - [ ] Do **not** touch legacy directories in M1 (archiving is M2), except moving the root `app.py` with `git mv app.py legacy/app.py` so `wogm/app.py` is unambiguous.
- Acceptance criteria:
  - `uv sync` exits with 0.
  - `uv run python -c "import cfgrib, eccodes; print('ok')"` prints `ok`.
  - `uv run pytest -q` passes all tests, and the tests need no network.
  - `uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"` writes `data/gfs/<run>/TMP_2m_f000.grib2` of about 1 MB and prints the run id.
  - With `uv run uvicorn wogm.app:app --port 8000` running in the background, `curl -s -o data/t.png -w "%{http_code} %{content_type}\n" http://127.0.0.1:8000/tiles/t2m/latest/0/2/1/1.png` prints `200 image/png`, and `uv run python -c "from PIL import Image; im=Image.open('data/t.png'); print(im.size, im.mode)"` prints `(256, 256) RGBA`.
  - `curl -s http://127.0.0.1:8000/api/runs/latest` returns JSON with a 10-digit `run` from the last 24 h.
  - `git ls-files googlemap.key` prints nothing, and `git grep -n "AIza" -- . ':!legacy'` finds nothing.
  - Manual or visual check (needs a valid key in `web/config.local.js`): the browser shows the overlay aligned with coastlines (cold over Greenland, warm over the Sahara at 00Z). If no key is available, the generator records this criterion as **UNVERIFIED** rather than passing it. An optional headless check is a Playwright screenshot saved to `data/m1.png`.
- Out of scope: time slider, other variables, archiving legacy code, scheduling, deployment, history rewrite.

### M2 — Archive legacy code and clean the repo
- Goal: the repo root contains only the new system, with all legacy code preserved under `legacy/` with history.
- Tasks:
  - [ ] `git mv` into `legacy/`: `gfs/`, `tod/`, `sigwx/`, `sigwx.ngwx/`, `uvmap/`, `weather-map-tool/`, `weather-map-tool.zip`, `jsf/`, `src/`, `test/`, `tst/`, `tmp/`, `index.html`, `main.html`, `cntr.html`, `helpers.js`, `t.html`, `tbl.html`, `loging.html`, `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info`.
  - [ ] `git rm` the 8 tracked `._*` AppleDouble files and `sigwx/sigwx.html.orig` (as listed by `git ls-files | grep -E '(^|/)\._|\.orig$'`).
  - [ ] Create `legacy/README.md` mapping each legacy dir to its replacement (or to "none yet"), marking proprietary-pending dirs, and noting the git-fat placeholders and the macOS-only `gtg.so`.
  - [ ] Keep `sigwx.ngwx/.gitfat` inside `legacy/` but make sure nothing invokes git-fat.
- Acceptance criteria:
  - `git status --porcelain` lists the legacy moves as renames (`R`), the junk files as deletions (`D`) and `legacy/README.md` as new. Nothing else in the legacy paths changes.
  - `git ls-files | grep -E '(^|/)\._'` prints nothing.
  - `ls` at the root shows only `CLAUDE.md README.md pyproject.toml uv.lock wogm web tests legacy harness .gitignore .python-version` (plus `.claude`).
  - `git log --follow --oneline legacy/gfs/gtg.f90` shows `3d93b3b`.
  - `uv run pytest -q` still passes.
- Out of scope: editing legacy code; deleting proprietary dirs (pending decision 2).

### M3 — Forecast-hour time slider and run metadata
- Goal: a slider steps through forecast hours f000–f048 (every 3 h) of the latest run, with the valid time shown in UTC and a color legend.
- Tasks:
  - [ ] `wogm/gfs.py`: add a `fetch --fhrs 0-48:3` range and a manifest `data/gfs/<run>/manifest.json` (`{run, fhrs, fields}`).
  - [ ] `wogm/app.py`: make `/api/runs/latest` read the manifest; add `/api/layers/{name}/legend.png` (or a JSON color stops endpoint).
  - [ ] `web/main.js`: add a slider (`<input type=range>`) that swaps the overlay through `overlayMapTypes.setAt`, a valid-time label (`run + fhr`), opacity control, legend, and keyboard arrows.
  - [ ] Tests: manifest round-trip in `tests/test_gfs.py`; legend endpoint in `tests/test_app.py`.
- Acceptance criteria:
  - After `uv run python -m wogm.gfs fetch --latest --fhrs 0-48:3 --var TMP --level "2 m above ground"`, `curl -s localhost:8000/api/runs/latest` lists 17 fhrs.
  - `curl` for `/tiles/t2m/latest/24/2/1/1.png` and `/tiles/t2m/latest/0/2/1/1.png` returns 200 for both, and the PNG bytes differ (compare `sha256sum`).
  - `uv run pytest -q` passes.
  - Visual check: moving the slider changes the overlay and label (manual or Playwright; otherwise mark UNVERIFIED).
- Out of scope: multiple runs or run picker, animation playback (optional stretch).

### M4 — Upper-air layers: wind speed and temperature at flight levels
- Goal: select FL100/FL180/FL240/FL300/FL340/FL390 (≈700/500/400/300/250/200 hPa) and see wind-speed (kt) and temperature tiles, replacing legacy `wind_tile`, `tile_vector.ncl` and `plot_wind_temp_on_tile.ncl`.
- Tasks:
  - [ ] `wogm/layers.py`: add `wspd_fl`, `t_fl` with level parameter, the FL to hPa table (taken from `legacy/gfs/convert_variable.ncl`/`tod_utils.ncl` `get_fl_pressure` where applicable; cite the line in a comment), and units/colormaps.
  - [ ] `wogm/gfs.py`: fetch UGRD/VGRD/TMP on the listed isobaric levels.
  - [ ] Extend the tile route with `?level=FL300`, or `/tiles/{layer}/{level}/...`; pick one and document it in the OpenAPI.
  - [ ] `web/main.js`: add a layer selector and a level selector.
  - [ ] Tests: wind-speed computation and the FL to hPa mapping.
- Acceptance criteria: `uv run pytest -q` passes; `curl` for a `wspd_fl` FL340 tile returns 200 `image/png`; `/api/layers` lists the new layers with their levels.
- Out of scope: wind barbs and arrows as vectors (possible later milestone, may need cartopy or client-side drawing).

### M5 — Live PIREPs from the AWC Data API
- Goal: show PIREPs (turbulence/icing intensity icons) from the last N hours on the map, replacing `get_pirep.sh` and `decode_pirep.ncl`.
- Tasks:
  - [ ] `wogm/pirep.py`: client for `https://aviationweather.gov/api/data/pirep?format=json&bbox=...&age=...` with a custom generic User-Agent, rate limit of 1 request per minute or less via server-side cache (TTL 5 min), and normalization to GeoJSON (`turb`/`icing` intensity, FL, time).
  - [ ] `wogm/app.py`: `GET /api/pireps?bbox=&age=`.
  - [ ] `web/img/*.svg`: self-made icons (not the `nathe.co.ke` assets).
  - [ ] `web/main.js`: `map.data` GeoJSON layer or `AdvancedMarkerElement` (the latter needs `MAP_ID`), with an info window.
  - [ ] `tests/test_pirep.py`: normalization on a recorded fixture `tests/fixtures/pirep_sample.json` (no live network in tests).
- Acceptance criteria: `uv run pytest -q` passes; `curl -s "localhost:8000/api/pireps?bbox=20,-130,55,-60&age=2"` returns a GeoJSON `FeatureCollection` (number of features may be 0 at quiet times, so also check `type`).
- Out of scope: PIREP/GTG verification statistics (legacy `turb_verification.ncl`).

### M6 — SIGMET / G-AIRMET polygons (public replacement for proprietary SIGWX)
- Goal: overlay current domestic SIGMETs, international SIGMETs and G-AIRMETs from AWC as polygons. This replaces the wdtinc/universalweather SIGWX feed using public data only.
- Tasks: `wogm/advisories.py` (`/api/data/airsigmet`, `/api/data/isigmet`, `/api/data/gairmet` to GeoJSON, cached); `GET /api/advisories?type=`; a toggle in `web/main.js`; fixture-based tests.
- Acceptance criteria: `uv run pytest -q` passes; `curl -s localhost:8000/api/advisories?type=isigmet` returns a GeoJSON `FeatureCollection`.
- Out of scope: WAFS SIGWX charts (jets/fronts/tropopause like `legacy/sigwx/data/*.high`). Whether a public WAFS SIGWX source exists and is usable is **not verified**, so it becomes a later research item.

### M7 — GTG-style turbulence diagnostics in numpy
- Goal: compute selected legacy GTG diagnostics (vertical wind shear, deformation, Ellrod TI1/TI2, Richardson number, DTF) from GFS 0.25° at flight levels and render a combined turbulence index layer.
- Precondition: decision 2 confirms that `legacy/gfs/gtg.f90` and `gtg_utils.ncl` may be ported.
- Tasks: `wogm/turbulence.py` porting the subroutines one-to-one (named after their Fortran counterparts, with periodic-longitude finite differences as in `smooth` and `calculate_*`); `layers.py` entry `gtg`; `tests/test_turbulence.py` with analytic fields (e.g. solid-body rotation means zero deformation; linear shear gives a known VWS).
- Acceptance criteria: `uv run pytest -q` passes; a `gtg` FL340 tile returns 200. Numerical equivalence with the Fortran is **not verifiable** on this machine (no gfortran, and `gtg.so` is macOS-only), so the WORKLOG must say so unless a Docker gfortran check is added.
- Out of scope: GTG weighting/calibration against PIREPs.

### M8 — Scheduled ingest, cache housekeeping, container
- Goal: one command or container keeps the latest run fresh and the cache bounded. This replaces the cron, `delete_image.py` and `run_pregen_in_pool.py`.
- Precondition: decision 5 (hosting).
- Tasks: `wogm/ingest.py` (poll for a new cycle, fetch configured fields, optionally pre-render z0–z3, prune runs older than N); `Dockerfile`; `compose.yaml`; documentation of env vars in `.env.example`.
- Acceptance criteria: `docker build -t wogm .` succeeds; `docker run --rm wogm uv run pytest -q` passes; `uv run python -m wogm.ingest --once` leaves at most N runs in `data/gfs/`.
- Out of scope: cloud deployment specifics, TLS, auth.

## Risks
- **Leaked API key**: until it is rotated, anyone can bill usage to the owner's Google account. History still contains it even after M1 untracks the file.
- **Proprietary code already public**: legal exposure is independent of this plan, and only the user can resolve it (decision 2).
- **GFSv17 changes**: 0p50/1p00 files are proposed for removal, and variable names, levels or idx records may change at implementation. Mitigation: use 0p25 only, select by idx variable and level strings, and add a test fixture per GFS version.
- **Python and wheels on Windows**: uv defaults to CPython 3.15 here, and eccodes/cfgrib wheels for 3.15 are unverified. Mitigation: pin 3.12 and test the `eccodes` import first in M1.
- **NOMADS throttling and outages**: NOMADS blocks heavy clients, so AWS is primary and requests are small. AWS publication can lag NOMADS by minutes.
- **Visual acceptance needs a Maps key and a browser**: the generator and evaluator may not be able to verify the map rendering headlessly. Such checks must be reported as UNVERIFIED, not passed.
- **Maps billing**: free monthly caps apply per SKU. A public deployment could incur cost, so restrict the key and consider MapLibre (decision 3).
- **Rendering performance**: per-tile Python rendering of a 0.25° global field is fine for one user. Heavier use needs pre-rendering (M8) or caching in front of the app.
- **AWC API limits**: 100 requests/min and 400 entries per query. Server-side caching is required, and wide bboxes may truncate results (use the AWC cache files if needed).
- **Unverified items this round**: exact removal date of the `signed_in` parameter; G-WAN's current status; whether 0p50/1p00 removal was finalized and the GFSv17 date; Knockout 2026 release dates; Google's Dynamic Maps free-tier SKU cap; whether the universalweather/wdtinc hosts still exist on a private network; a public WAFS SIGWX source; and Fortran-to-numpy equivalence for GTG.
