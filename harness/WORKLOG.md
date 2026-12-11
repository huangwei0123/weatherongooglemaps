# Worklog

## M1 — GFS 2 m temperature tiles over Google Maps, served locally — 2026-12-09 — DONE (browser visual check UNVERIFIED)
Branch: reactivate/M1 (from main; not committed) [update 2026-12-10: committed by the user in `ce4c8e1`]
Changed files:
- `pyproject.toml`: project `wogm`, Python `>=3.12,<3.13`, exact `==` pins (cfgrib 0.9.15.1, eccodes 2.50.1, fastapi 0.166.0, httpx 0.29.0, matplotlib 3.11.2, numpy 2.5.5, pillow 13.0.0, uvicorn 0.56.0, xarray 2026.12.0; dev: pytest 9.2.0), hatchling build, pytest testpaths
- `uv.lock`: lockfile (42 packages)
- `.python-version`: `3.12`
- `.gitignore`: adds googlemap.key, .env, web/config.local.js, data/, *.idx (except tests/fixtures/*.idx), .venv/, __pycache__/, *.pyc, .pytest_cache/ (keeps the existing sigwx/*.json line)
- `googlemap.key`: untracked with `git rm --cached` (the local file stays and is now git-ignored; contents not printed)
- `app.py` -> `legacy/app.py`: `git mv` (old broken Flask stub)
- `wogm/__init__.py`: package marker and version
- `wogm/gfs.py`: `latest_run` (HEAD probe of the AWS f000 .idx, stepping back 6 h), `parse_idx`/`IdxEntry` (inclusive byte ranges, sub-records, open-ended last record), `find_entry`, `fetch_field` (AWS Range request, then NOMADS filter fallback; atomic write; cached), `open_field` (cfgrib with `indexpath=""` so no sidecar files), `local_runs`, CLI `python -m wogm.gfs fetch`
- `wogm/layers.py`: `Layer` dataclass and registry with `t2m` (TMP 2 m, K to °C, -40..40, RdYlBu_r, alpha 0.6)
- `wogm/render.py`: `tile_bounds`, `tile_lonlat` (XYZ Web Mercator pixel centres), `sample` (bilinear, periodic wrap for 0..360 or -180..180, lat clip to ±85.0511, NaN outside regional grids), `colorize`, `render_tile` -> RGBA PNG
- `wogm/app.py`: FastAPI with `/api/layers`, `/api/runs/latest` (AWS discovery cached for 10 min; falls back to the newest cached run if offline), `/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` (`latest` or YYYYMMDDHH; 400 for unknown layer or bad run; 404 for z>7, x/y out of range or fhr not in [0]; disk cache `data/tiles/...`; in-memory field cache), `/config.js` (serves web/config.local.js or a stub with a console warning), static `web/` mounted last
- `web/index.html`, `web/main.js`, `web/style.css`: ES-module front-end using Google's dynamic `importLibrary` bootstrap (`v=weekly`); `ImageMapType` -> `/tiles/t2m/latest/0/{z}/{x}/{y}.png` (x wrapped), maxZoom 7, opacity from the layer's `alpha` (0.6); run label from the API; banner when no key is set
- `web/config.example.js`: `window.WOGM_CONFIG = { MAPS_API_KEY: "", MAP_ID: "" }`
- `tests/__init__.py`, `tests/conftest.py`: synthetic GFS-shaped global field helper
- `tests/test_render.py`: tile 0/0/0 bounds, known z1/z2 corners, out-of-range tiles, bilinear and dateline wrap, lat clip, synthetic 256x256 RGBA PNG, NaN gives alpha 0, regional grid
- `tests/test_gfs.py`: `parse_idx` on the fixture (ranges incl. the open-ended last record), sub-records, URL, path and NOMADS params, run-id validation, cycle floor, local_runs
- `tests/fixtures/sample.idx`: 9 contiguous real lines (577–585) from gfs.t18z.pgrb2.0p25.f000.idx of 2026120918
- `tests/test_app.py`: TestClient smoke tests (layers, runs/latest, tile 200 image/png plus disk cache, 400/404 cases, config.js stub and local file, index page); network calls are monkeypatched

How to run:
```
uv sync
uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"   # optional; the server fetches on demand
cp web/config.example.js web/config.local.js   # then set MAPS_API_KEY (referrer-restricted key)
uv run uvicorn wogm.app:app --port 8000
# open http://127.0.0.1:8000/
uv run pytest -q
```

Verification:
- `uv sync` -> `Resolved 42 packages in 1ms / Checked 42 packages in 3ms`, exit=0
- `uv run python -c "import cfgrib, eccodes; print('ok')"` -> `ok` (eccodes API 2.50.1; the PyPI `eccodes` wheel bundles the binary library on Windows, so no workaround was needed)
- `uv run pytest -q` -> `33 passed, 1 warning in 2.88s`. Re-run with network blocked (HTTP(S)_PROXY=http://127.0.0.1:9, `uv run --offline`) -> `33 passed, 1 warning in 0.82s`. The warning is Starlette's deprecation notice for `httpx` in TestClient.
- `uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"` -> stdout `2026120918`; stderr `...\data\gfs\2026120918\TMP_2m_f000.grib2 (875654 bytes)`
- Extra: `open_field` -> `t2m ('latitude','longitude') (721, 1440)`, min -47.6 °C, max 41.4 °C; Greenland (72N, 40W) -26.0 °C, Sahara (23N, 10E) 14.3 °C
- Extra: NOMADS fallback (AWS_BASE forced to an invalid host, WOGM_DATA_DIR in scratch) -> 875654-byte file written
- Server (`uv run uvicorn wogm.app:app --port 8000`, background):
  - `curl -s -o data/t.png -w "%{http_code} %{content_type}\n" http://127.0.0.1:8000/tiles/t2m/latest/0/2/1/1.png` -> `200 image/png`
  - `uv run python -c "from PIL import Image; im=Image.open('data/t.png'); print(im.size, im.mode)"` -> `(256, 256) RGBA`
  - `curl -s http://127.0.0.1:8000/api/runs/latest` -> `{"run":"2026120918","fhrs":[0]}` (10 digits; the latest 18Z cycle on 2026-12-09, so within 24 h)
  - Extra: z=8 tile -> 404; unknown layer -> 400; `/config.js` -> stub with `MAPS_API_KEY: ""`; `/` -> `200 text/html`; `/main.js` -> `200 text/javascript`
  - Server stopped afterwards (taskkill /T on the uv process tree; a follow-up curl got `000`)
- `git ls-files googlemap.key` -> (empty). `git grep -n "AIza" -- . ':!legacy'` -> no matches (exit=1)
- Visual check: **UNVERIFIED in a browser.** No Maps API key was available, so the Google Maps page itself was not rendered. A key-free headless substitute: the 16 z2 tiles were fetched from the running server and stitched into `data/m1.png` (1024x1024). Inspected visually, the continents sit at the correct Web Mercator positions and there is no seam at 0° or 180°. Sampled pixels: Greenland (103,157,201) blue; Siberia (49,54,149) dark blue; Sahara (253,184,107) orange; Amazon (208,41,38) red. This checks tile georeferencing, not alignment against Google's basemap in a browser.

Deviations from plan:
- Opacity is applied once, not twice: PNG pixels are fully opaque (alpha 255; NaN -> 0), and the layer's `alpha` 0.6 is exposed through `/api/layers` and used as the `ImageMapType` opacity. Applying 0.6 in both places would give an effective 0.36.
- The tile route also returns 404 for an `fhr` outside `[0]` (M1 only serves f000; M3 widens this).
- `tests/__init__.py` was added so `tests/test_app.py` can import the shared synthetic-field helper from `tests/conftest.py`.
- The plan's acceptance criteria are written for a POSIX shell; they were run in PowerShell with `curl.exe` and the same arguments.
- No Playwright screenshot. The stitched tile mosaic was used instead, to avoid downloading a browser and because without a key the map would not render anyway.

Open issues / follow-ups:
- USER: rotate or restrict the Google API key. It is still in git history (commit 3d93b3b and earlier `googlemap.key` blobs). This milestone only untracks the file. [update 2026-12-10: RESOLVED, the user deleted the key on 2026-12-09; no rotation or history rewrite pending]
- USER: a browser visual check with a real key in `web/config.local.js` is still needed. [update 2026-12-10: Leaflet mode verified in M1a; Google mode stays UNVERIFIED, the user supplies no key]
- `.gitignore` already ignored `sigwx/weatherongooglemap-edf0ada8eb8a.json`, which by its name looks like a Google service-account credential file. It is untouched and untracked, but the user may want to confirm it is not in history either.
- Starlette deprecation warning: `starlette.testclient` wants `httpx2` instead of `httpx`. This is harmless for now; revisit when pins are bumped.
- `latest` tiles are cached on disk per resolved run id. Old runs are not pruned yet (M8).

## M1a — Free map mode (Leaflet + OpenStreetMap) — 2026-12-09 — DONE
Branch: reactivate/M1 (not committed) [update 2026-12-10: committed in `ce4c8e1`]. Done by the orchestrator at the user's request ("try out free first").
Changed files:
- `web/main.js`: `MAP_PROVIDER` config ("google" | "leaflet"); default is Google if `MAPS_API_KEY` is set, otherwise Leaflet 1.9.4 (unpkg, SRI-pinned) with the OSM standard basemap; GFS overlay `maxNativeZoom` 7 (upscaled beyond), opacity from the layer alpha, NOAA GFS + OSM attribution
- `web/config.example.js`: adds `MAP_PROVIDER`
- `web/style.css`: `z-index: 1000` on `#panel` and `#message` so they sit above Leaflet panes
- `wogm/app.py`: config stub warning text now says it uses the free basemap
Verification:
- `uv run pytest -q` -> 33 passed, 1 warning
- SRI hashes recomputed from unpkg downloads (match)
- Headless Chrome screenshot of http://127.0.0.1:8000/ with no config.local.js: OSM basemap + t2m overlay aligned with coastlines, panel shows "Temperature 2 m (°C) GFS 0.25° run 2026-12-09 18Z f000". The **visual browser check is now VERIFIED for Leaflet mode**; Google mode is still UNVERIFIED.
Open issues:
- OSM's standard tile server is fine for personal/dev use but its usage policy forbids heavy production use; pick a hosted basemap (e.g. MapTiler/Stadia free tier) or self-hosted tiles before deploying publicly.

## M2 — Archive legacy code, repo hygiene, MIT licence, provider-neutral wording — 2026-12-10 — DONE
Branch: reactivate/M2 (stacked on reactivate/M1 @ e07fcfc; not committed. Moves and junk deletions are staged by `git mv`/`git rm`; all other edits are unstaged)
Changed files:
- `legacy/**`: 23 paths moved with `git mv` (gfs/, tod/, sigwx/, sigwx.ngwx/, uvmap/, weather-map-tool/, weather-map-tool.zip, jsf/, src/, test/, tst/, tmp/, index.html, main.html, cntr.html, helpers.js, t.html, tbl.html, loging.html, genimg.ncl, cutNslice.sh, info, gwan.info) = 307 files, all R100
- deleted (`git rm`): 8 `._*` AppleDouble files + `sigwx/sigwx.html.orig`
- `legacy/README.md` (new): legacy path -> replacement map; git-fat placeholders, inert `.gitfat`, macOS-only `gtg.so`
- `LICENSE` (new): MIT, `Copyright (c) 2015-2026 Huang Wei`
- `pyproject.toml`: provider-neutral `description`; `license = "MIT"`, `license-files = ["LICENSE"]` (pins unchanged; uv.lock unchanged)
- `.gitignore`: `**/weatherongooglemap-*.json` (was `sigwx/...`), `._*`, `.DS_Store`
- `wogm/app.py`: FastAPI description provider-neutral; `/config.js` stub now has `MAP_PROVIDER: ""`
- `wogm/__init__.py`, `web/main.js` (line 1 comment), `web/index.html` (`<title>wogm: weather tiles</title>`): provider-neutral wording
- `docs/img/screenshot.png` (new): 1400x900 headless-Chrome Leaflet screenshot (copied from the evaluator's verified `eval_leaflet.png`; shows OSM attribution)
- `README.md`: removed "Placeholder" comment; legacy rows point to `legacy/`; M2 feature row Done; licence paragraph -> MIT
- `docs/LEGACY.md`: note that the table paths are relative to `legacy/`; status rows/paragraph updated to "archived"
- `harness/WORKLOG.md`: this entry + bracketed "[update 2026-12-10]" notes on stale M1/M1a lines (old text kept)
How to run: `uv sync && uv run uvicorn wogm.app:app --port 8000`, open http://127.0.0.1:8000/
Verification (Git Bash unless noted; server on port 8000 started for the check and stopped afterwards):
- Root contents: `git ls-files --cached --others --exclude-standard | cut -d/ -f1 | sort -u` -> `.claude .gitignore .python-version CHANGELOG.md CLAUDE.md LICENSE README.md docs harness legacy pyproject.toml tests uv.lock web wogm` -> PASS (exact match)
- `git status --porcelain -- gfs/gtg.f90 legacy/gfs/gtg.f90` -> `R  gfs/gtg.f90 -> legacy/gfs/gtg.f90` -> PASS
- `git diff --cached -M --name-status | cut -c1-4 | sort | uniq -c` -> `307 R100`, 9 `D` (the junk) -> PASS. `git diff --cached -M --numstat | awk '$1!=0||$2!=0'` lists only the 9 deletions and binary renames (`-	-`, e.g. gtg.so, *.png, weather-map-tool.zip, all R100). Note: the plan's literal `git diff --cached -M --stat -- legacy` shows the files as additions, because the `-- legacy` pathspec hides the source paths from rename detection; without the pathspec every legacy file is a `=>` rename with 0 changes. `legacy/README.md` is untracked (not staged).
- `git log --follow -- legacy/gfs/gtg.f90` showing 3d93b3b -> deferred to commit
- `git ls-files | grep -E '(^|/)\._|\.orig$'` -> (no output, exit 1) -> PASS
- `git grep -n -i "google maps front-end\|for google maps\|weather on google maps" -- pyproject.toml wogm web` -> (no output, exit 1) -> PASS
- `head -1 LICENSE` -> `MIT License`; `uv run python -c "import tomllib;...['license']"` -> `MIT` -> PASS
- `uv run python -c "from PIL import Image; print(Image.open('docs/img/screenshot.png').size)"` -> `(1400, 900)`; `git grep -n "Placeholder" -- README.md` -> no output -> PASS. Visual check: OSM basemap, t2m overlay, "Leaflet | © OpenStreetMap contributors, Weather: NOAA GFS" attribution.
- `curl.exe -s http://127.0.0.1:8000/config.js` (no config.local.js) -> `window.WOGM_CONFIG = { MAP_PROVIDER: "", MAPS_API_KEY: "", MAP_ID: "" };` + console.warn line -> PASS. `/openapi.json` description is the new provider-neutral text.
- Post-move page check: fresh headless Chrome screenshot of http://127.0.0.1:8000/ (scratchpad only) renders the t2m overlay, run 2026-12-10 12Z f000 -> page still works
- `uv sync` -> exit 0; `uv sync --locked` -> exit 0; `uv run pytest -q` -> `33 passed, 1 warning` -> PASS
Deviations from plan:
- Screenshot copied from the evaluator's verified 2026-12-09 18Z image instead of re-shot (a re-shot from the M2 tree was also made and looked equivalent; kept in scratchpad only).
- `CLAUDE.md` not touched by the generator: the orchestrator already applied the Decision 1 edits.
- `harness/PLAN.md` not edited (orchestrator instruction); M2 status and stale text are reported to the orchestrator instead.
- Stale M1 WORKLOG lines got bracketed update notes, the original text kept (caller allowed correcting them; plan says not to rewrite).
Open issues / follow-ups:
- Resolved: the M1 "USER: rotate the key" item (key deleted by the user 2026-12-09). M1/M1a are committed in `ce4c8e1` (docs/evaluation in `e07fcfc`).
- Windows: the first `uv run`/`uv sync` after editing the package failed once with `failed to remove directory .venv\Lib\site-packages\wogm-0.1.0.dist-info: Access is denied (os error 5)` (no python process was running; likely a transient file lock by AV/indexer). Re-running `uv sync` fixed it.
- `legacy/sigwx.ngwx/.gitattributes` still declares `filter=fat` for *.png/*.so/*.jar etc. Git ignores the undefined filter; left as-is (inert, per plan).
- Starlette `httpx2` deprecation warning remains (M2b).
- Documenter: CHANGELOG/ARCHITECTURE/DEVELOPMENT not refreshed beyond broken legacy paths; README still lists "SIGMET / G-AIRMET polygons (M6)" and M7 old wording (round-2 plan merged M6 into M5 and re-scoped M7).

## M2b — Tooling and small API fixes — 2026-12-10 — DONE
Branch: reactivate/M2b (stacked on reactivate/M2 @ 2aa685e; not committed, all changes unstaged; `.github/` untracked)
Changed files:
- `pyproject.toml`: dev group adds `httpx2==2.18.1` and `ruff==0.17.6`; `[tool.ruff]` line-length 110, target py312, `extend-exclude = ["legacy"]`; `[tool.ruff.lint]` select `E,F,I,UP,B`
- `uv.lock`: relocked (added httpx2, httpcore2, httpx2-jsfetch, truststore, ruff)
- `wogm/gfs.py`: new `RunNotFound(RuntimeError)`; `fetch_field` raises it when the AWS idx answers 404 AND NOMADS says the run is missing (404, or 403 with "not yet available"/"no longer available"/"has expired" in the body); every other failure still raises `RuntimeError`. One line re-wrapped by `ruff format` (E501)
- `wogm/app.py`: `get_field` maps `gfs.RunNotFound` to HTTP 404 (other load errors stay 502)
- `tests/test_app.py`: `test_missing_run_is_404_other_upstream_errors_502` (monkeypatched `gfs.fetch_field`; RunNotFound -> 404, RuntimeError -> 502); long line wrapped
- `tests/test_gfs.py`: `test_fetch_field_run_not_found` (3 cases) and `test_fetch_field_other_errors_are_not_run_not_found` (AWS 503, NOMADS 500, NOMADS 403 "blocked"), both with `httpx.MockTransport`; long line wrapped
- `tests/conftest.py`, `tests/test_render.py`: E501 line wraps only (`ruff format`)
- `.github/workflows/ci.yml` (new): push + pull_request; matrix `ubuntu-latest`, `windows-latest` (fail-fast off); `actions/checkout@v7`, `astral-sh/setup-uv@v10` (uv 0.13.13), `uv sync --locked`, `uv run ruff check .`, `uv run pytest -q`; `permissions: contents: read`
- `harness/PLAN.md`: M2b heading marked DONE, task boxes ticked
How to run: `uv sync`, then `uv run ruff check .` and `uv run pytest -q`; server `uv run uvicorn wogm.app:app --port 8000`
Verification (Git Bash unless noted):
- `uv sync` -> first run failed with `failed to remove directory ...\.venv\Lib\site-packages\wogm-0.1.0.dist-info\licenses: Access is denied. (os error 5)`; re-run -> `Checked 46 packages`, exit 0. `uv sync --locked` -> exit 0
- Before fixes, `uv run ruff check .` -> 5 x E501 (tests/conftest.py:19, tests/test_app.py:87, tests/test_gfs.py:83, tests/test_render.py:103, wogm/gfs.py:216); fixed with `uv run ruff format .` (5 files, line wraps only)
- `uv run ruff check .` -> `All checks passed!`, exit 0 -> PASS (`--show-files` lists only pyproject.toml, tests/*.py, wogm/*.py; legacy/ excluded). `uv run ruff format --check .` -> `26 files already formatted`
- `uv run pytest -q` -> `41 passed in 1.00s` (was `33 passed, 1 warning`); no StarletteDeprecationWarning in the summary -> PASS. `uv run pytest -q -W error::DeprecationWarning` -> `41 passed`. `starlette.testclient` imports `httpx2` (`t.httpx.__name__` -> `httpx2`, Starlette 1.10.0), so TestClient picks it up
- Server on port 8000 (PowerShell `Start-Process`, stopped afterwards by PID): `curl.exe -s -o NUL -w "%{http_code}\n" http://127.0.0.1:8000/tiles/t2m/2030010100/0/0/0/0.png` -> `404` -> PASS; body `{"detail":"GFS run 2030010100 f000 not found on AWS or NOMADS"}`. Control: `/tiles/t2m/latest/0/0/0/0.png` -> `200`. Server log: `"GET /tiles/t2m/2030010100/0/0/0/0.png HTTP/1.1" 404 Not Found`
- `.github/workflows/ci.yml` exists -> PASS. Parsed with PyYAML: triggers `push`, `pull_request`; matrix `['ubuntu-latest', 'windows-latest']`; steps `actions/checkout@v7, astral-sh/setup-uv@v10, uv sync --locked, uv run ruff check ., uv run pytest -q`. The three `run` commands pass locally on Windows (above). Action tags checked against the GitHub releases API (checkout v7.0.1, setup-uv v10.4.2 latest). CI run itself -> UNVERIFIED (needs a push). actionlint was not run (the tool call was denied in this session)
Deviations from plan:
- NOMADS does not answer 404 for missing runs: live checks on 2026-12-10 gave AWS idx `404` and NOMADS filter `403` with "This data is not yet available" (2030010100) or "This data has expired and is no longer available" (2015010100). So "NOMADS missing" = 404 or 403 with those messages; a 403 without them (e.g. throttling/block page) stays 502
- `ruff` `extend-exclude = ["legacy"]` added in `pyproject.toml` (caller instruction; legacy has Python 2 files)
- CI pins uv 0.13.13 to match local; setup-uv v10.4.2 bundles checksums only up to 0.13.12, which is fine because `require-checksums` defaults to false
Open issues / follow-ups:
- USER: push the branch to run CI on GitHub (both OS legs UNVERIFIED until then)
- The `wogm` package still depends on runtime `httpx==0.29.0` (used by `wogm/gfs.py`); only the test client uses `httpx2`. Migrating runtime code to httpx2 is optional, not needed
- Git warns `LF will be replaced by CRLF` for uv.lock/edited files (core.autocrlf); content is unaffected

## M3 — Forecast-hour slider, legend, per-layer metadata, Google-mode parity — 2026-12-10 — DONE
Branch: reactivate/M3 (stacked on reactivate/M2b @ f3d8934; not committed, all changes unstaged; `wogm/sources.py` and `tests/test_sources.py` untracked)
Changed files:
- `wogm/gfs.py`: `parse_fhrs()` (`24`, `0,6,12`, `0-48:3`); manifest helpers `manifest_path`/`read_manifest`/`write_manifest` (merges fhrs and fields, atomic write)/`latest_manifest`; CLI `fetch --fhrs` (mutually exclusive with `--fhr`); `--latest` picks the newest run that already has the last requested hour; failed hours are reported on stderr, left out of the manifest, and make the exit code 1
- `wogm/sources.py` (new): `Source` (`name`, `title`, `cycle_hours`, `fhrs`, `validate_run()`, `latest_run()`, `manifest_run()` with a 48 h age guard); `SOURCES = {"gfs": ...}`; `GFS_FHRS = 0..48 step 3`. `gfs.parse_run_id` is kept for the CLI and the GFS loader
- `wogm/layers.py`: `Layer` gets `source`, `fhrs`, `levels`, `default_level`, `bins`; `to_dict()` adds them plus `legend` (`continuous` range or `bins`); new `legend(layer)` returns hex colour stops from the same colormap and normalisation as the renderer (9 stops for t2m)
- `wogm/app.py`: forecast hours come from the layer (global `FHRS` removed); `GET /api/runs/latest?source=gfs` returns `{source, run, fhrs, from}`: the newest manifest younger than 48 h (`from: manifest`), otherwise discovery (TTL cache per source), otherwise the newest cached run (`from: cache`); unknown source -> 404. New `GET /api/layers/{name}/legend` (404 for unknown layers). Tiles take an optional `?level=` (400 on a surface layer, 404 if not in `layer.levels`, case-insensitive, default level used when omitted for level layers); run ids are validated by the layer's source; the cache path is now `data/tiles/<layer>/<run>/<fhr>/<level|sfc>/<z>/<x>/<y>.png`; the in-memory field key includes source and level; `load_field`/`get_field` take `level`
- `web/index.html`: control panel (layer title + run, level select (hidden for surface layers), forecast slider + `fNNN`, valid-time line, opacity slider), legend box, static footer "Not for operational use. Data: NOAA."
- `web/main.js`: state driven by `/api/layers` + `/api/runs/latest?source=<layer.source>`; tile URLs use the explicit run id (falls back to `latest`); slider over `layer.fhrs`; valid time `run + fhr` in UTC; opacity control; legend from the legend endpoint (gradient for continuous, swatches for bins); left/right (PageUp/PageDown) arrows step the forecast hour unless a form control has focus (Leaflet `keyboard: false`, Google `keyboardShortcuts: false`, so the map does not pan at the same time); URL params `?layer=&fhr=&level=` (unknown layer or hour -> notice and fallback to the nearest hour), kept in sync with `history.replaceState`. Google mode: NOAA attribution as a custom control (BOTTOM_RIGHT), overlay rebuilt via `overlayMapTypes.setAt(0, ...)` on selection change, overlay capped at `maxZoom` 7 with an on-page notice above z7 (plan option 2)
- `web/style.css`: panel (top right), legend (bottom left), footer note, `[hidden] { display: none !important }` (the level row was visible for t2m without it), Google attribution control style
- `tests/test_app.py`: fake loader takes `level`; `_latest` is now a dict; new tests: layer metadata, `/api/runs/latest` discovery + unknown source 404, manifest-backed latest (and `latest` tiles resolve to the manifest run), stale manifest ignored, legend endpoint (>= 2 hex stops, 404 unknown), fhr 1 and 51 -> 404, `?level=FL340` on t2m -> 400, non-cycle run 2026121017 -> 400, f000/f024/f048 render, unknown level -> 404 and level cache dir (synthetic FL layer); cache path assertion updated for `sfc`
- `tests/test_gfs.py`: `parse_fhrs` (valid and invalid specs), manifest round-trip and merge, `latest_manifest` skips runs without a valid manifest, CLI `--fhrs` writes the manifest and exits 1 when an hour fails (all monkeypatched, offline)
- `tests/test_sources.py` (new): GFS source rules, rejects, unknown source, manifest age guard
- `README.md`: M3 feature row, `--fhrs` pre-fetch example and manifest/URL-parameter/arrow-key notes, Google z7 overlay limit and NOAA attribution control (documenter may refine)
- `harness/PLAN.md`: M3 heading marked DONE, task boxes ticked
How to run: `uv sync`; `uv run python -m wogm.gfs fetch --latest --fhrs 0-48:3 --var TMP --level "2 m above ground"`; `uv run uvicorn wogm.app:app --port 8000`; open http://127.0.0.1:8000/?layer=t2m&fhr=24
Verification (Git Bash; server on port 8000 started with PowerShell `Start-Process` for the checks and stopped afterwards by PID, including its uvicorn/python children):
- `uv run python -m wogm.gfs fetch --latest --fhrs 0-48:3 --var TMP --level "2 m above ground"` -> stdout `2026121012`; stderr lists 17 files `data/gfs/2026121012/TMP_2m_f000.grib2 (874705 bytes)` ... `TMP_2m_f048.grib2 (879187 bytes)` (869515-882230 bytes each, 15 MB total) and `data/gfs/2026121012/manifest.json: 17 fhrs`; exit 0
- `curl.exe -s http://127.0.0.1:8000/api/runs/latest?source=gfs` -> `{"source":"gfs","run":"2026121012","fhrs":[0,3,6,9,12,15,18,21,24,27,30,33,36,39,42,45,48],"from":"manifest"}` -> 17 fhrs -> PASS
- `curl.exe -s -o data/f00.png -w "%{http_code} %{content_type}\n" http://127.0.0.1:8000/tiles/t2m/latest/0/2/1/1.png` -> `200 image/png`; same for `.../latest/24/2/1/1.png -o data/f24.png` -> `200 image/png`; `git hash-object data/f00.png data/f24.png` -> `1e0e76ca4e85304a88b755ae84dca5b0788322ba` / `4c4ae09752c43192e57740455d4479cc260df0aa` (different) -> PASS
- `curl.exe -s http://127.0.0.1:8000/api/layers/t2m/legend` -> `{"name":"t2m","title":"Temperature 2 m","units":"°C","type":"continuous","stops":[{"value":-40.0,"color":"#313695"},{"value":-30.0,"color":"#5183bb"}, ... ,{"value":40.0,"color":"#a50026"}]}` (9 stops) -> PASS
- Extra HTTP checks: `/tiles/t2m/latest/1/2/1/1.png` -> 404; `/tiles/t2m/latest/0/2/1/1.png?level=FL340` -> 400; `/api/layers/nope/legend` -> 404; `/api/runs/latest?source=nope` -> 404; `/api/layers` lists t2m with `source`, `levels: null`, `fhrs` (17) and `legend`
- `uv run ruff check .` -> `All checks passed!`; `uv run ruff format --check .` -> `28 files already formatted` -> PASS
- `uv run pytest -q` -> `70 passed in 1.32s` (was 41) -> PASS
- `node --check web/main.js` -> OK (Node v26.13.1)
- Visual: headless Chrome (`--headless=new --disable-gpu --window-size=1400,900 --virtual-time-budget=25000`, fresh `--user-data-dir` in the scratchpad per shot) of `http://127.0.0.1:8000/?layer=t2m&fhr=0` -> `data/m3_f00.png` and `...&fhr=24` -> `data/m3_f24.png`; hashes `865a347a...` / `573f689d...` (different). Inspected both: panel "Temperature 2 m (°C) GFS run 2026-12-10 12Z", slider at f000 / f024, "Valid Thu 2026-12-10 12:00 UTC" / "Valid Fri 2026-12-11 12:00 UTC", opacity 60%, gradient legend -40 ... 40 °C, footer "Not for operational use. Data: NOAA.", attribution "Leaflet | © OpenStreetMap contributors, Weather: NOAA GFS"; the fields visibly differ (e.g. Greenland, North Pacific, Siberia). The server log shows the page requested explicit-run tiles (`GET /tiles/t2m/2026121012/24/2/1/1.png ... 200 OK`) -> PASS. (A first pair of shots showed an empty "Level" row for t2m; fixed with the `[hidden]` CSS rule and re-shot.)
- Google mode: no key (Decision 3) -> UNVERIFIED (code review only: `importLibrary("maps")`, `ImageMapType` with `maxZoom: 7` and `getTileUrl` returning `null` above z7, `overlayMapTypes.setAt`, `setOpacity`, custom control pushed to `map.controls[google.maps.ControlPosition.BOTTOM_RIGHT]`, `zoom_changed` notice)
Deviations from plan:
- `/api/runs/latest` ignores manifests older than 48 h (`sources.MANIFEST_MAX_AGE`) so an old pre-fetch does not pin "latest" forever; then discovery is used as before. The response gained `source` and `from` keys (the old `{run, fhrs}` shape is a subset)
- With a manifest, `fhrs` in `/api/runs/latest` are the hours cached locally; with discovery they are the source's hours. The slider uses `layer.fhrs` from `/api/layers` (on-demand fetch covers uncached hours)
- The front-end now requests tiles with the explicit run id from `/api/runs/latest` (one run per session, longer cache lifetime); `latest` URLs still work
- Legend is JSON only (PNG optional in the plan, not done)
- `README.md` got minimal M3 edits (the plan asks for the Google z7 note); the full docs refresh is left to the documenter
Open issues / follow-ups:
- Slider dragging, arrow keys and opacity changes were not exercised interactively; only the URL-parameter path was checked in headless Chrome. Worth a manual check by the evaluator
- Tiles cached before M3 under `data/tiles/<layer>/<run>/<fhr>/<z>/...` (no level segment) are orphaned; delete `data/tiles/` to reclaim the space (M8 adds pruning)
- The page has no favicon (`/favicon.ico` 404 in the log; harmless)
- Google mode still UNVERIFIED (no key); its overlay hides above z7 by design (documented in README)
- Documenter: README feature table still says "Offline test suite (33 tests)" and lists M6 separately; CHANGELOG/docs not refreshed for M3

## M4a — NOAA DAFS GTG v4 turbulence and IFI icing tiles (CONUS) — 2026-12-10 — DONE
Branch: reactivate/M4a (stacked on reactivate/M3 @ 43d3af9; not committed, all changes unstaged; new files untracked)
Changed files:
- `pyproject.toml`, `uv.lock`: add `pyproj==3.8.0` (relocked; 48 packages)
- `wogm/dafs.py` (new): NOMADS DAFS ingest. `PRODUCTS` (gtg 1-hourly f000-f018, ifi 1-hourly f001-f018, ifi_ak 3-hourly f001-f018), `VAR_ALIASES` (short names -> idx strings, e.g. `ICESEV` -> `var discipline=0 master_table=2 parmcat=19 parm=37`, `CIT` -> `parm=50`), `grib_url`/`idx_url` (flat `dafs.YYYYMMDD/` dir), `validate_fhr`/`validate_run`, `latest_run(product, fhr)` (HEAD the idx, step back 1 cycle, up to 6 h), `latest_complete_run()` (newest cycle with GTG f018 and IFI f018), `parse_fl`/`fl_to_level_m`/`level_metres`/`find_level` (match within 1 m of FL*100*0.3048, both rounding styles), `find_column` (MXEDPRM), `fetch_field()` (idx + one HTTP Range GET; refuses a 200 full-file response; checks `GRIB`...`7777`; atomic write to `data/dafs/<run>/<product>_<VAR>_FL<nnn>_f<FFF>.grib2`; idx 404 -> `gfs.RunNotFound`), `open_field()` (eccodes; float32 (y, x), missing -> NaN, `GRIB_*` grid attrs, `earth_radius`, `wogm_grid="projected"`; rejects shapeOfTheEarth != 6 and unexpected scanning), `local_runs`, CLI `python -m wogm.dafs fetch`
- `wogm/grids.py` (new): `bilinear`/`nearest` index samplers (NaN outside `[0, N-1]`), `sample_latlon` (the former `render.sample`, unchanged behaviour), `ProjectedGrid`/`projected_grid`/`projected_sampler(attrs) -> (fi, fj)` via pyproj (`lcc` with lat_1/lat_2/lat_0/lon_0, or `stere` lat_0=90 lat_ts=LaD lon_0=orientation; R from attrs), cached per thread; `sample()` dispatches on `attrs["wogm_grid"]`
- `wogm/render.py`: samples via `grids.sample(da, lon, lat, layer.resample)` (`render.sample` kept as a wrapper); `colorize` supports binned layers with explicit colours (below the first bin transparent), `transparent_below`, `valid_max`; new `empty_png()`
- `wogm/layers.py`: `Layer` gains `colors`, `labels`, `transparent_below`, `valid_max`, `resample`, `product`, `attribution` (`to_dict` adds `product`, `attribution`; bin legends carry `labels`); `flight_levels()`; new layers `gtg_edr` (EDPARM, FL010-FL450, default FL340, bins 0.15/0.20/0.44/0.79 = AWC GFA medium-aircraft light/moderate/severe/extreme, cited), `ifi_prob` (ICPRB x100 %, FL010-FL300, default FL100, < 5 % transparent), `ifi_sev` (parm=37, codes 1-4 trace/light/moderate/severe per table 4.228, 0 and > 4 transparent, nearest-neighbour)
- `wogm/sources.py`: `DAFS_GTG_FHRS`, `DAFS_IFI_FHRS`; `dafs` source (hourly, fhrs 0-18 union, discovery = `latest_complete_run`, no manifest); `Source.local_runs` (cache fallback is now per source)
- `wogm/app.py`: `load_field` routes `source == "dafs"` layers to `dafs.fetch_field`/`open_field` (level = FL string); field cache key includes product and level; cache bounded by bytes (`FIELD_CACHE_BYTES` = 200 MB, LRU); `latest_run_info` falls back to `source.local_runs`. Out-of-domain tiles render all-NaN -> 200 transparent PNG, cached on disk like any tile
- `web/index.html`, `web/main.js`, `web/style.css`: layer selector (from `/api/layers`); controls wired once and `applyLayer()` switches layer in place (level select from `layer.levels`, keeps the level if the new layer has it, otherwise its default; fhr slider over `layer.fhrs`, nearest hour kept; run per source cached; legend; URL sync); attribution follows the layer's source ("NOAA/NWS DAFS (GTG v4, IFI v2)" for DAFS) in Leaflet (attributionControl) and Google (custom control); initial view CONUS z4 for DAFS layers; binned legends show "label / ≥value" on two lines
- `tests/fixtures/dafs_gtg_sample.idx` (11 real lines of `dafs.t00z.gtg.3km.conus.f003.grib2.idx`, 2026-12-10: MXEDPRM, EDPARM 30/304/10363/10668/15240 m, CATEDR, 4 x parm=50 incl. the last line), `tests/fixtures/dafs_ifi_sample.idx` (11 real lines of the IFI f003 idx: ICPRB, SIPD, parm=37 incl. the last line)
- `tests/test_dafs.py` (new, 25 tests): idx parsing with spaces in var strings, FL matching (10363 / 304 / 30 / 15240 and 152.4 / 304.8 / 3048 / 9144), missing levels, column record, URLs (flat dir, AK), fhr/run rules (IFI f000 rejected, AK 3-hourly), file slugs, range fetch with `httpx.MockTransport` (Range `bytes=39968592-41052031`, cached second call), refusal of a Range-ignoring 200, 404 -> RunNotFound, truncated GRIB, hourly latest-run step-back, `open_field` on a tiny synthetic Lambert GRIB2 written with eccodes in tmp_path, CLI
- `tests/test_grids.py` (new, 11 tests): CONUS and AK corners -> (0,0),(N-1,0),(0,N-1),(N-1,N-1) within 1e-6 (full-precision eccodes corners, both longitude conventions) and the plan's 6-decimal corners within 1e-3; synthetic LCC "value = latitude" field on tile z4/3/5 reproduces latitude within 0.05° and is NaN north of the domain; Europe -> NaN; bilinear/nearest; shape and grid-type errors; lat/lon dispatch
- `tests/conftest.py`: `CONUS_ATTRS`, `AK_ATTRS`, `make_lcc_field()`; `tests/test_render.py`: GTG bin colours/thresholds, IFI prob 5 % cut, IFI severity codes, projected tile inside/outside; `tests/test_app.py`: DAFS layer metadata and legends, `/api/runs/latest?source=dafs`, DAFS fhr/level rules (IFI f000 404, FL340 on IFI 404, FL455 404, hourly run accepted), inside/outside-domain tiles (one field load, empty tile cached), `load_field` routing + RunNotFound -> 404, byte-bounded LRU cache
- `harness/PLAN.md`: M4a heading marked DONE, task boxes ticked
How to run: `uv sync`; optional pre-fetch `uv run python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340`; `uv run uvicorn wogm.app:app --port 8000`; open http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1 (or `ifi_prob`/`ifi_sev`, or pick the layer in the panel)
Verification (Git Bash; server on port 8000 started with PowerShell `Start-Process`, stopped afterwards by PID incl. children; one server at a time):
- Re-verified live 2026-12-10 ~19:53 UTC: NOMADS lists `dafs.20261209`, `dafs.20261210`; files flat in the daily dir; `dafs.t19z.gtg...f000.grib2.idx` present; IFI CONUS f001-f018 only (`dafs.t00z.ifi.3km.conus.f000.grib2.idx` -> 404); AK IFI cycles 00/03/.../18, f001-f018; GTG idx 205 records (51 x EDPARM/CATEDR/MWTURB/parm=50 + MXEDPRM), IFI idx 180 (60 x ICPRB/SIPD/parm=37); missing run idx -> 404. eccodes keys of fetched records match the plan (lambert 1799x1059, Dx 3000, LaD/Latin 38.5, LoV 262.5, first point 21.138123/237.280472, jScansPositively 1, shapeOfTheEarth 6; AK polar_stereographic 1299x919, LaD 60, orientation 225). Severity values are exactly {0,1,2,3,4}; ICPRB 0-0.81; EDPARM FL340 0.022-0.443
- `uv sync` -> first run after adding pyproj failed with `failed to remove directory ...\.venv\Lib\site-packages\wogm-0.1.0.dist-info\licenses: Access is denied. (os error 5)`; re-run -> `Checked 47 packages`, exit 0 -> PASS. `uv sync --locked` -> exit 0
- `uv run python -c "import pyproj; print(pyproj.__version__)"` -> `3.8.0` -> PASS
- `uv run ruff check .` -> `All checks passed!` -> PASS; `uv run ruff format --check .` -> `32 files already formatted`
- `uv run pytest -q` -> `123 passed in 2.12s` (was 70) -> PASS
- `uv run python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340` -> stdout `2026121018`, stderr `data\dafs\2026121018\gtg_EDPARM_FL340_f001.grib2 (1059035 bytes)`, exit 0; re-run later -> `2026121019`, `gtg_EDPARM_FL340_f001.grib2 (1059987 bytes)` -> PASS (1.06 MB, one record of the ~157 MB file; whole `data/dafs/` = 4.6 MB after all checks, 9 records)
- `curl -s http://127.0.0.1:8000/api/runs/latest?source=dafs` -> `{"source":"dafs","run":"2026121018","fhrs":[0,1,...,18],"from":"discovery"}` (19 was not complete to f018 yet)
- `curl -s -o data/gtg_in.png -w "%{http_code} %{content_type}\n" ".../tiles/gtg_edr/latest/1/4/3/5.png?level=FL340"` -> `200 image/png`; alpha extrema -> `(0, 255)` (4349 of 65536 pixels >= light) -> PASS (no fallback level needed)
- `curl -s -o data/gtg_out.png -w "%{http_code}\n" ".../tiles/gtg_edr/latest/1/4/8/8.png?level=FL340"` -> `200`; alpha extrema `(0, 0)` -> PASS
- `curl -s -o /dev/null -w "%{http_code}\n" ".../tiles/ifi_prob/latest/0/4/3/5.png?level=FL100"` -> `404` -> PASS
- `curl -s http://127.0.0.1:8000/api/layers` -> `t2m gfs levels None fhrs 0..48 (17)`, `gtg_edr dafs gtg FL010..FL450 fhrs 0..18 (19)`, `ifi_prob dafs ifi FL010..FL300 fhrs 1..18 (18)`, `ifi_sev dafs ifi FL010..FL300 fhrs 1..18 (18)` (all with `source`, `levels`, `fhrs`) -> PASS
- Visual (headless Chrome, `--headless=new --window-size=1400,900 --virtual-time-budget=40000`, fresh `--user-data-dir` in the scratchpad per shot), inspected myself:
  - `data/m4a.png` (= `data/m4a_ifi.png`), `?layer=ifi_prob&level=FL100&fhr=1`: map opens on CONUS; icing patches over the Pacific NW (clipped by the straight western domain edge), Wyoming/Montana, the Ohio valley/Great Lakes, the mid-Atlantic and off New England; nothing outside the CONUS domain; panel "Icing probability (IFI) (%) DAFS run 2026-12-10 18Z", Layer/Level FL100/f001/"Valid Thu 2026-12-10 19:00 UTC", gradient legend 0-100 %, footer note, attribution "Weather: NOAA/NWS DAFS (GTG v4, IFI v2)" -> PASS
  - Alignment check `data/m4a_align.png`: a scratch-only server (script in the scratchpad, not in the repo) added a debug layer showing every finite GTG EDPARM value at 30 m MSL (FL001), which is NaN below ground, i.e. over land. The data/NaN boundary follows the OSM coastlines of California, Baja, the Gulf coast, Florida and the US east coast, and the LCC domain outline is the expected trapezoid (21-48 N, 134-61 W). Debug tiles deleted afterwards -> PASS
  - `data/m4a_gtg.png` (`?layer=gtg_edr&level=FL340&fhr=1`): light/moderate turbulence over the northern Rockies and Texas/Oklahoma; binned legend "light ≥0.15 / moderate ≥0.2 / severe ≥0.44 / extreme ≥0.79". `data/m4a_ifi_sev.png` (`?layer=ifi_sev&level=FL100&fhr=1`): categorical trace..severe, same areas as the probability. GFS `?layer=t2m&fhr=0` re-shot (scratchpad) still renders globally with "Weather: NOAA GFS"
  - Layer switching driven over the Chrome DevTools protocol (scratch Node script): t2m f024 -> gtg_edr gives `?layer=gtg_edr&fhr=18&level=FL340`, level row shown, run "DAFS run 2026-12-10 18Z", tiles `/tiles/gtg_edr/2026121018/18/...?level=FL340`, DAFS attribution; -> ifi_prob gives FL100 (FL340 not offered), f018; -> t2m gives f018, level row hidden, GFS run and attribution. Server log: only 200s apart from `/favicon.ico` 404
- Google mode: no key -> UNVERIFIED (code review only: attribution control text updated via `setAttribution`, initial view by source)
Deviations from plan:
- `open_field` reads the record with eccodes directly, not cfgrib (the plan allows eccodes for the keys): cfgrib would name the field `unknown` and also build 2-D lat/lon arrays (~30 MB per field) the projected sampler does not need. Grid keys are stored as `GRIB_<key>` attrs as planned
- Corner test: with the plan's 6-decimal corners the index error is up to ~1e-4 cells (0.1 m), so the 1e-6 test uses the full-precision corner lat/lon reported by eccodes for real records (pyproj reproduces them to ~1e-12 cells); a second test keeps the plan's 6-decimal corners at 1e-3
- `/api/runs/latest?source=dafs` (and `latest` tiles) use the newest cycle that already has GTG f018 and IFI f018 (`latest_complete_run`, up to 8 h back), so the whole slider comes from one run; the CLI `--latest` uses the newest cycle with the requested hour, as planned. No DAFS manifest is written
- The `gtg_edr` legend is binned with explicit colours (light blue, yellow, orange, magenta) and labels; `ifi_sev` is binned 1-4 with `valid_max=4`, sampled nearest-neighbour (bilinear would blend category codes)
- Field cache: LRU by bytes (200 MB) instead of the previous 8-entry FIFO
- Out-of-domain tiles still load the field once (no bbox short-cut); they render as transparent PNGs and are cached
- Front-end layer switching happens in place (no page reload); initial map view is CONUS z4 for DAFS layers (not in the plan)
Open issues / follow-ups:
- Stretch items not done: `ifi_ak_prob` (product, URLs and polar-stereographic sampler exist and are tested, no layer), `gtg_cat`/`gtg_mwt`/`gtg_cit`, `gtg_colmax` (`find_column` exists), SLD hatch
- The field cache lock is held during a download, so a first DAFS tile (~1 MB fetch, ~0.5-1 s) blocks other uncached tile loads; fine locally, revisit in M8
- NOMADS keeps ~2 days of DAFS; explicit older runs answer 404 via RunNotFound. Cached tiles of an expired run keep being served from `data/tiles/` (pruning is M8)
- `data/dafs/` contains extra records fetched during verification (FL001 debug level, AK severity, IFI run 19); harmless, git-ignored
- Documenter: README/docs not updated for DAFS layers, the `python -m wogm.dafs` CLI, the layer selector, the pyproj dependency, or the test count (now 123)

## M5 — AWC PIREPs and SIGMET / G-AIRMET overlays (merged former M5 + M6) — 2026-12-10 — DONE
Branch: reactivate/M5 (stacked on reactivate/M4a @ 0edd59c; not committed. Code changes unstaged, new files untracked; only the `git add --renormalize .` line-ending changes are staged, see below)
Changed files:
- `wogm/awc.py` (new): AWC Data API client. `AwcClient` (generic User-Agent `wogm/0.1 (aviation weather tile viewer)`, 10 s timeout, injectable clock and httpx transport): cache per (endpoint, params) with a 5 min TTL, one in-flight upstream request per endpoint (concurrent misses collapse to one), own sliding-window guard of 20 upstream requests/min (AWC allows 100), stale copy up to 1 h on upstream errors, 204 -> empty, bounded to 64 cache entries. Normalisers to GeoJSON `FeatureCollection` + `metadata` (`count`, `upstream_count`, `truncated` at 400, `cached`, `stale`, `age_s`, `fetched_at`): PIREP/AIREP points (time, FL, aircraft, turbulence/icing intensity, type, freq, base/top, category, primary hazard + severity, temp, wind, raw text), US SIGMET (`airsigmet`: base/top FL from altitudes in ft), international SIGMET (`AREAS` -> MultiPolygon), G-AIRMET (string lat/lon -> float, `geom: LINE` -> LineString, base/top incl. `FZL`/`SFC`). `parse_bbox` (rounded outward to whole degrees for cache reuse), `parse_fl`, `overlaps_fl`/`filter_fl` (±2000 ft by flight level or reported layer), `pireps()`, `advisories()`
- `wogm/app.py`: `GET /api/pireps?bbox=&age=&fl=` (defaults CONUS 20,-130,55,-60 and 2 h; `fl` filters after the cache) and `GET /api/advisories?type=sigmet|isigmet|gairmet`; 400 for bad params, 502 upstream error without a cached copy, 503 when the own request budget is exhausted; a `wogm` log handler so INFO lines (AWC upstream GET vs cache hit) appear in the uvicorn log
- `web/overlays.js` (new ES module): overlay toggles, fetch + 5 min auto-refresh + manual refresh, status line (count, "AWC limit, newest only", "stale"), FL filter tied to the tile layer's level, popups built with DOM `textContent` (no HTML injection from report text), hazard colours (SIGMET solid, G-AIRMET dashed, freezing-level lines faint), URL parameters `overlays=pireps,sigmet,isigmet,gairmet` and `flfilter=1`
- `web/main.js`: imports `overlays.js`; Leaflet adapter (`L.geoJSON` per overlay, PIREP `L.marker` with the SVG icons, severe on top, grey `circleMarker` for reports without turbulence/icing, polygons kept below the points, popups, AWC attribution); Google adapter (`google.maps.Data` per overlay, style function, shared `InfoWindow`, AWC attribution in the custom control; UNVERIFIED); level/layer changes re-filter PIREPs; URL sync
- `web/index.html`, `web/style.css`: "AWC reports and advisories" fieldset in the panel (4 toggles, "only ±2000 ft of FLnnn", Refresh, status, PIREP symbol key), popup styles
- `web/img/pirep-turb-{light,moderate,severe}.svg`, `web/img/pirep-ice-{light,moderate,severe}.svg` (new, self-made): 1/2/3 carets (turbulence) and a cup with 1/2/3 bars (icing) on a white disc; green/orange/red
- `tests/fixtures/awc_{pirep,airsigmet,isigmet,gairmet}_sample.json` (new): recorded 2026-12-10 ~20:47 UTC, trimmed to 11 / 2 / 3 / 5 records (PIREP: NEG, AIREP chop, urgent SEV, MOD-SEV, ice over NEG turb, ice only, MOD with base, null type, AIREP without hazards, trace ice, LGT-MOD; isigmet: VA AREA, TS AREAS across the antimeridian, TURB without levels; gairmet: ICE base FZL, TURB-HI, 2 FZLVL lines, IFR)
- `tests/test_awc.py` (new, 32 tests): normalisation of all four products, categories, skipped positionless report, truncation flag, geometry edge cases, FL filter (incl. reported layers), bbox/FL parsing, cache TTL with a fake clock (1 upstream request for 2 calls; refetch after TTL), cache key per params, request shape + User-Agent without personal data, stale copy on 500 and expiry, 429 without cache, 204, rate guard, 8 concurrent calls -> 1 upstream request, HTTP endpoints (defaults share the cache entry, FL filter does not refetch, bad params -> 400/422 without upstream call, 502/503 mapping)
- `tests/conftest.py`: autouse fixture installs an AWC client whose transport fails on any request (tests stay offline)
- `tests/test_gfs.py`: `test_parse_idx_any_line_endings` (LF, CRLF, CR); `tests/test_dafs.py`: `test_parse_idx_crlf_fixture` for both DAFS fixtures (var strings with spaces, no trailing `\r` in level/forecast)
- `.gitattributes` (new, user request): `* text=auto eol=lf` plus `*.png`, `*.grib2`, `*.zip`, `*.so`, `*.jar` binary
- `harness/PLAN.md`: M5 heading DONE and task boxes ticked; M2 task boxes ticked; Inventory row (160 tests, current modules) and a Summary progress line instead of the stale "33 tests"; AWC dependency row re-verified (bbox requirement, 400 cap); M8 and Risks no longer say the disclaimer still has to be added
How to run: `uv sync`; `uv run uvicorn wogm.app:app --port 8000`; open http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet&flfilter=1 (or tick the toggles in the panel). API: `curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"`, `.../api/advisories?type=sigmet|isigmet|gairmet`
Verification (Git Bash + PowerShell; one server on port 8000 started with `Start-Process`, stopped afterwards by PID incl. its children 38724/18940/34308/18860/4228):
- Live re-check before coding (2026-12-10 ~20:47 UTC, User-Agent `wogm/0.1 (aviation weather tile viewer)`): `pirep?format=json&bbox=20,-130,55,-60&age=2` -> 200, 400 records (cap reached); `pirep?format=json&age=2` (no bbox) -> 400 `{"status":"error","error":"Must specify bounding box or stations ID and radial distance"}`; `airsigmet` -> 200, 2 SIGMETs (SEV TURB MT/WY); `isigmet` -> 200, 145; `gairmet` -> 200, 43 (all forecastHour 0; FZLVL lines). `level=340`, `inten=mod`, `type=tango`, `hazard=turb` and `format=geojson` were accepted (not used: filtering is done locally so the cache stays shared). The OpenAPI file was not reachable (`/data/schema/openapi.yaml` 403); the AWC API page states 100 req/min, custom User-Agent, max 400 results, 204 = no data
- `uv sync --locked` -> `Resolved 48 packages`, `Checked 47 packages`, exit 0 -> PASS (no dependency change)
- `uv run ruff check .` -> `All checks passed!`; `uv run ruff format --check .` -> `34 files already formatted` -> PASS
- `uv run pytest -q` -> `160 passed in 2.17s` (was 123; +32 AWC, +5 line-ending) -> PASS
- `node --check web/main.js` / `web/overlays.js` -> OK
- `curl -s -w ... "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"` twice -> `200 application/json 231258 B 0.67 s`, then `200 ... 0.02 s`; body `"type":"FeatureCollection"`, 400 features, `truncated: true` (categories: 140 other, 80 turb moderate, 73 turb light, 59 none, 44 ice light, 2 turb severe, 2 ice moderate) -> PASS
- `curl -s "http://127.0.0.1:8000/api/advisories?type=isigmet"` twice -> `200`, `"type":"FeatureCollection"`, 144 features -> PASS; `type=sigmet` -> 3 features, `type=gairmet` -> 43; `/api/pireps?fl=FL340` -> 54 of 400; `/api/pireps?bbox=1,2,3` -> 400; `/api/advisories?type=metar` -> 400
- One upstream request per endpoint within 5 min -> PASS: test `test_cache_ttl` / `test_api_pireps`, and the server log for the whole session (curl checks + 6 browser sessions) shows exactly 4 `INFO: wogm.awc: AWC upstream GET https://aviationweather.gov/api/data/{pirep?age=2&bbox=20,-130,55,-60,isigmet,airsigmet,gairmet}&format=json` lines and 17 `AWC cache hit ...` lines. HTTP statuses in the log: 319x 200, 2x 400 (the deliberate bad requests), 7x 404 (`/favicon.ico` only)
- Visual (headless Chrome `--headless=new --window-size=1400,900 --virtual-time-budget=40000`, fresh `--user-data-dir` in the scratchpad per shot), inspected myself:
  - `data/m5_pireps.png` (copied to `data/m5.png` for the plan's criterion), `?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps`: ~400 PIREP symbols over CONUS on top of the GTG FL340 tiles (green light / orange moderate / red severe carets, icing cups around the Great Lakes and the north-east, grey dots for no-hazard reports), status "PIREPs 400 (AWC limit, newest only)", symbol key, attribution "... Weather: NOAA/NWS DAFS (GTG v4, IFI v2), Reports: NOAA/NWS AWC" -> PASS
  - `data/m5_sigmet.png`, `?...&overlays=sigmet,isigmet,gairmet`: US SIGMETs (solid orange, MT/WY severe turbulence FL320-430, overlapping the GTG FL340 light/moderate area), international SIGMETs over the Atlantic/Pacific/Caribbean, dashed G-AIRMET polygons (ICE blue, TURB-HI orange, IFR purple, MT_OBSC pink) and faint freezing-level lines; status "SIGMET 3 · Intl SIGMET 144 · G-AIRMET 43" -> PASS
  - Extra: `data/m5_pireps_fl340.png` (`flfilter=1`: 54 reports, clustered on the GTG FL340 areas over Oklahoma/Arkansas, plus the MT/WY SIGMET), `data/m5_isigmet_world.png` (international SIGMETs over the global t2m layer; FL filter disabled with "tile layer has none")
  - Interaction over the Chrome DevTools protocol (scratch Node script in the scratchpad, not in the repo): ticking PIREPs -> 201 icons + 199 dots, URL gains `overlays=pireps`; FL filter -> 54 reports (`flfilter=1`); level FL340 -> FL200 re-filters to 15; clicking a marker opens a popup "PIREP · E145 · FL190 / Observed 2026-12-10 20:48 UTC / Turbulence MOD CONT FL190–FL210 / Icing NEG ... / raw text" (`data/m5_cdp_pirep_popup.png`); clicking a SIGMET polygon opens "SIGMET · KKCI YANKEE 5 · TURB / Severity 5 / Levels FL320 – FL430 / Valid 20:39–00:39 UTC / raw" (`data/m5_cdp_sigmet_popup.png`); unticking PIREPs removes all markers and the key; switching to t2m keeps the SIGMET overlay and disables the FL filter -> PASS
  - Weather was not quiet (400-report cap reached, 3 US SIGMETs, 144 international SIGMETs), so no fallback was needed
- Google mode: no key -> UNVERIFIED (code review only: `importLibrary("maps")` gives `Data` and `InfoWindow`; one `Data` layer per overlay with `addGeoJson`, a style function (icons for PIREPs, `SymbolPath.CIRCLE` for no-hazard reports, stroke/fill for advisories; dashes are not supported by `Data`), click -> `InfoWindow.setContent(node)`; AWC attribution appended to the custom control)
- `.gitattributes` + `git add --renormalize .`: staged 38 files, all under `legacy/` (37 with CRLF in the index + `legacy/uvmap/uvmap.html` with mixed endings), now LF; `git diff --cached --stat` -> `38 files changed, 53920 insertions(+), 53920 deletions(-)`; `git diff --cached --ignore-cr-at-eol` is empty (line endings only); afterwards `git ls-files --eol` -> 348 `i/lf`, 7 `i/-text` (binaries), 1 `i/none` (empty `tests/__init__.py`), no `i/crlf`/`i/mixed`. Working-tree files are not rewritten (e.g. `tests/fixtures/sample.idx` is still CRLF locally, `w/crlf attr/text=auto eol=lf`); a fresh checkout gets LF
Deviations from plan:
- Rate limiting: the plan's "at most 1 upstream request per minute per endpoint" is met per (endpoint, params) by the 5 min TTL; different bboxes/ages are different keys, so instead of a strict per-endpoint limit there is a global guard (20 upstream requests/min, then stale copy or 503) and bboxes are rounded outward to whole degrees. The front-end always asks for the default CONUS / 2 h query, so in practice there is one upstream request per endpoint per 5 min
- `/api/pireps` gained an optional `fl=` (FL filter applied after the cache, so filtering never causes an upstream request); the front-end "verification overlay" uses it
- `age` is limited to 1–6 h; a 2 h CONUS window already exceeds the 400-report cap, which is flagged (`metadata.truncated`, "AWC limit, newest only" in the UI) rather than split into more upstream requests
- Responses carry a GeoJSON foreign member `metadata`; stale copies (up to 1 h) are served when AWC fails
- Ranges such as LGT-MOD / MOD-SEV are drawn with the upper category (hazard display); the raw intensity is in the popup. A report with both turbulence and icing gets one symbol for the more severe hazard (tie -> turbulence)
- Screenshots are saved as `data/m5_pireps.png` and `data/m5_sigmet.png` (user request); `data/m5.png` is a copy of the first for the plan's wording
- The front-end overlay code is a separate module `web/overlays.js` (not in the plan's file list) to keep `main.js` small
Open issues / follow-ups:
- PIREP symbol colours (green/orange/red) differ from the GTG legend colours (light blue/yellow/orange/magenta); orange means "moderate" for PIREPs but "severe" in GTG. Consider aligning them (the symbol key in the panel explains the PIREP colours)
- Popups can open under the control panel at the top right (Leaflet auto-pan ignores the panel); close the panel or pan the map
- PIREP bbox is fixed to CONUS in the UI; no age selector; with the 400 cap only the newest ~1.5 h are shown on busy afternoons. AWC's bulk cache files (`aircraftreports.cache.csv.gz`) could lift the cap in M8 if needed
- Freezing-level G-AIRMET lines are shown with the other G-AIRMETs (faint); a per-hazard filter would reduce clutter
- `git add --renormalize .` left 38 legacy files staged (line endings only); commit them together with `.gitattributes`. Local working-tree copies keep CRLF until the next checkout
- Documenter: README/docs/CHANGELOG not updated for M5 (API endpoints, overlays, URL parameters, `.gitattributes`, test count 160)

## M5b — Overlay and slider UX fixes (front-end) — 2026-12-10 — DONE (documenter criterion pending)
Branch: reactivate/M5b (from reactivate/M5 @ a0a1949; not committed. The orchestrator's round-3 edit of `harness/PLAN.md` is kept; I only ticked the M5b task boxes and the heading)
Changed files:
- `web/img/pirep-turb-{light,moderate,severe}.svg`, new `pirep-turb-extreme.svg`: 16 px, hollow (no fill, no disc), stroke = `gtg_edr` bin colour (`#7cc8f0`, `#f2d024`, `#f07818`, `#c01c6c`) over a dark `#1b1b1b` outline; 1/2/3 carets, extreme = 3 carets + bar
- `web/img/pirep-ice-{light,moderate,severe}.svg`, new `pirep-ice-trace.svg`: same style, `ifi_sev` colours (`#c7e3f7`, `#7fb3e8`, `#2f6fd6`, `#6a1fb0`); cup only (trace), cup + 1/2/3 bars
- `web/overlays.js`: literal `PIREP_ICONS` map (8 icons), `PIREP_ICON_SIZE = 16`, `pirepSeverity()` refines the server's 4-step category from the raw intensity (turbulence `EXTM`/`SEV-EXTM` -> extreme, icing exactly `TRC` -> trace; `TRC-LGT` stays light); `pirepRank` covers 6 steps (z-order); `flfilter=1` is written to the URL only while the FL filter applies (not while disabled on a layer without levels)
- `web/util.js` (new, pure ES module, no DOM): `formatRun`, `formatValid`, `formatValidMs`, `formatRunValid` ("Run … · Valid …"), `validMs`, `nearestIndex`, `fhrIndexForValid` (fhr of the new layer's run nearest to a valid time), `panelCollapsed` (URL `panel=` > localStorage > width < 600), `parseOpacity` (`opacity=0..100`), `debounce` (schedule/flush/cancel, injectable timers)
- `web/main.js`: uses `util.js`; forecast slider `input` only updates labels, the tile URL/URL bar update on `change` or after 250 ms without input (arrow-key stepping is debounced the same way); layer switch keeps the valid time (not the fhr), shows "Run … · Valid …" for every layer plus a note "Nearest to the previous valid time, …" when no exact match exists; layer switch resets opacity to the new layer's `alpha` unless pinned (`opacity=` in the URL, or the user moved the opacity slider, which then writes `opacity=`); level falls back to the layer's `default_level` when not offered / coming from a layer without levels; run is resolved before state changes (stale switch responses ignored); collapsible panel (`setupPanel`, `localStorage["wogm.panel"]`, `panel=0|1`) applied before any async work; PIREP marker size 16 px (Leaflet and Google)
- `web/index.html`: panel head with a "☰ Hide / ☰ Controls" toggle (`aria-expanded`, `aria-controls`), controls wrapped in `#panel-body`, `#valid-note`, symbol key with all 8 icons and "Same colour = same category as the tile legend (turbulence: GTG, icing: IFI severity). Grey dot: none reported."; `#run-info` now reads "Source: DAFS, latest run …"
- `web/style.css`: panel head/toggle/collapsed styles, panel max size + scroll, key icons on a grey chip; `@media (max-width: 600px)`: disclaimer moves to the top left next to the zoom buttons, legend above the attribution, expanded panel starts below the disclaimer
- `tests/test_web_assets.py` (new, 12 tests): each PIREP SVG's non-outline stroke equals the matching `gtg_edr`/`ifi_sev` bin colour from `wogm.layers` (8 parametrised cases), 16 px and no fill; every `/img/*.svg` referenced in `web/overlays.js` and `web/index.html` exists (8 each); key text present
- `tests/web/util.test.mjs`, `tests/web/overlays.test.mjs` (new, Node built-in test runner, no npm): valid-time mapping across runs (DAFS 23Z/18Z vs GFS 12Z), panel precedence, opacity parsing, debounce with mock timers (12 schedules -> 1 call; flush/cancel), EXTM/TRC mapping, icons and ranks
- `tests/test_web_js.py` (new, 1 test): runs the Node tests when Node 22+ is installed, otherwise skipped
- `harness/PLAN.md`: M5b heading and 7 task boxes ticked (documenter task left open)
How to run: `uv sync`; `uv run uvicorn wogm.app:app --port 8000`; open http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps (phone-width or `&panel=0` for the collapsed panel, `&opacity=40` to pin the opacity). JS unit tests: `node --test tests/web/util.test.mjs tests/web/overlays.test.mjs` (also run by `uv run pytest`)
Verification (Git Bash + PowerShell; one server on port 8000 started with `Start-Process` (PIDs 40620, then 1972 after a restart for a clean cache) and headless Chrome 158 with CDP on 9222 (PID 29808, fresh `--user-data-dir` in the scratchpad); all stopped by PID with `taskkill /T` afterwards; CDP script `scratchpad/m5b/cdp_m5b.mjs`, outside the repo):
- `uv sync --locked` -> `Resolved 48 packages`, `Checked 47 packages` -> PASS
- `uv run ruff check .` -> `All checks passed!`; `uv run ruff format --check .` -> `36 files already formatted` -> PASS
- `uv run pytest -q` -> `173 passed in 4.46s` (was 160; +12 web assets, +1 Node runner) -> PASS
- `uv run pytest -q tests/test_web_assets.py` -> `12 passed in 0.55s` -> PASS
- `node --test tests/web/*.test.mjs` (Node v26.13.1) -> `tests 8, pass 8, fail 0`; `node --check` on `web/main.js`, `web/util.js`, `web/overlays.js` -> OK
- CDP drag f001 -> f013 on `/?layer=gtg_edr&level=FL340&fhr=1`, with `data/dafs/` and `data/tiles/gtg_edr/` moved aside and the server restarted (empty memory cache): 24 mouse moves at 60 ms; labels during the drag `f001 f002 … f013`, **0 tile requests during the drag**; after release URL `fhr=13`, label "Run 2026-12-10 23Z · Valid Fri 2026-12-11 12:00 UTC"; tile requests of the page only for fhr `[1,13]` (server log: 28 × `/tiles/gtg_edr/2026121023/1/`, 28 × `/13/`); `ls data/dafs/*/` -> `gtg_EDPARM_FL340_f001.grib2`, `gtg_EDPARM_FL340_f013.grib2`; `ls data/dafs/*/ | grep -c FL340` -> `2` (≤ 2) -> PASS. (A first attempt dragged to index 12 = f012, because `gtg_edr` fhrs start at f000; it also gave 2 files, f001 + f012.) The moved caches were merged back afterwards
- Arrow keys (map focused), 5 × ArrowRight at 50 ms from f001 -> f006, tile requests only for fhr `[6]` -> PASS (debounced keys)
- CDP switch on gtg_edr f001 (DAFS run R = 2026121023, valid 2026-12-11 00Z) -> t2m: `fhr=12`, "Run 2026-12-10 12Z · Valid Fri 2026-12-11 00:00 UTC" (GFS 12Z + 12 h = R + 1 h, not f000), opacity `60%`, Leaflet layer opacity `0.6` -> PASS; back to gtg_edr: level `FL340`, f001, opacity `70%` -> PASS; then ifi_sev: FL100 (FL340 not offered), f001
- Extra: gtg_edr FL200 f002 (01Z) -> t2m: f012 (00Z) with note "Nearest to the previous valid time, Fri 2026-12-11 01:00 UTC"; back to gtg_edr -> FL340 (from a layer without levels), f001. `opacity=40` in the URL -> 40 % kept on gtg -> t2m (URL keeps `opacity=40`). Moving the opacity slider to 30 % on t2m -> URL `opacity=30`, kept on switch to gtg_edr
- FL filter URL: `…&overlays=pireps&flfilter=1` on gtg_edr -> t2m: URL `?layer=t2m&fhr=12&overlays=pireps` (no `flfilter`) -> back to gtg_edr: `flfilter=1` again (66 reports at ±2000 ft of FL340, 52 of them as icons); loading `/?layer=t2m&fhr=0&overlays=pireps&flfilter=1` rewrites the URL without `flfilter` -> PASS
- Panel (desktop 1400×900, empty storage): expanded by default (346×356 px); click "Hide" -> collapsed to a 92×33 px button "☰ Controls", `aria-expanded=false`, URL `panel=0`, `localStorage wogm.panel=0`; reload without `panel` -> collapsed (storage); reload with `panel=1` -> expanded -> PASS
- Phone 390×844 (mobile emulation, DPR 2), empty storage, no `panel` param -> collapsed by default. `/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps&panel=0` -> `data/m5b_phone.png`: panel = button at [288,10,380,43]; disclaimer [54,10,256,31] (top left, next to zoom [10,10,44,75]); legend [10,725,290,800]; attribution [0,810,390,844] full text "Leaflet | © OpenStreetMap contributors, Weather: NOAA/NWS DAFS (GTG v4, IFI v2), Reports: NOAA/NWS AWC" on 2 lines; computed overlaps disclaimer/attribution, legend/attribution, disclaimer/zoom, disclaimer/panel all `false`. Inspected the screenshot: button only, attribution readable, PIREP symbols visible over the GTG field -> PASS. The first expanded-phone screenshot showed the disclaimer over the panel head; fixed (expanded panel starts at top 40 px on narrow screens), re-checked: panel [10,40,380,471] below the disclaimer
- `data/m5b_desktop.png` (`…&overlays=pireps&panel=1`): 247 PIREP icons at 16 px (`markerSize 16px`), used icons light/moderate/severe turbulence and trace/light/moderate icing; colours match the legend (yellow moderate carets over the yellow moderate GTG area, light-blue light carets over light-blue areas); key with 8 icons and the "same colour" sentence. Inspected -> PASS
- Server log for the whole session: 1134 responses, all `200`; 1 `AWC upstream GET …pirep?age=2&bbox=20,-130,55,-60`, the rest cache hits; browser: no exceptions, no failed requests (only the expected `config.local.js not found` warning)
- `git grep -n "Planned" -- README.md | grep -i "M5"` -> prints `README.md:38: … overlays (M5) | Planned |` -> **FAIL / pending**: this criterion belongs to the documenter phase of this round (not done by the generator)
Deviations from plan:
- Pure helpers moved to a new module `web/util.js` (not in the plan's file list) so they can be unit-tested with `node --test` without npm; a pytest wrapper (`tests/test_web_js.py`) runs them when Node 22+ is present (skipped otherwise, e.g. on a CI runner with Node 20)
- Opacity is also pinned when the user moves the opacity slider (not only by `opacity=` in the URL); the slider then writes `opacity=` to the URL. `opacity=` takes a percentage 0–100
- "Run … · Valid …" is the valid-time line for every layer; the header line `#run-info` now reads "Source: DAFS, latest run …". A note appears when a layer switch cannot keep the exact valid time
- `EXTM`/`TRC` refinement is done in the front-end from the raw intensity (the server still folds them into severe/light, as the plan keeps server changes out of scope)
- Symbol key icons sit on a grey chip in the panel so the pale trace/light strokes stay visible on white
Open issues / follow-ups:
- Documenter (this round): README/CHANGELOG/docs for M5 + M5b (`/api/pireps` `bbox`/`age`/`fl`, `/api/advisories` `type`, URL parameters `overlays=`, `flfilter=`, `panel=`, `opacity=`, `.gitattributes`, test count 173 + 8 Node tests, `web/util.js`, remove "Planned" for M5)
- Turbulence "light" (`#7cc8f0`) and icing "light" (`#7fb3e8`) are close blues by design of the legends; the symbol shapes (carets vs cup) tell them apart
- CI: `tests/test_web_js.py` is skipped on runners without Node 22+ (GitHub's default Node may be 20); add `actions/setup-node` with Node 22 if the JS tests should run in CI
- Google mode still UNVERIFIED (icon size changed to 16 px there too; no key)
- PIREP status still shows "AWC limit, newest only" (window splitting is M5c)

## M5c — PIREP window splitting and GTG edge mask (server) — 2026-12-11 — DONE ("> 400" part UNVERIFIED, quiet hours)
Branch: `reactivate/M5c` (from `reactivate/M5b` @ `be3a936`; nothing committed or pushed)
Changed files:
- `wogm/awc.py`: `pirep_windows(now, age)` (fixed :00/:30-aligned windows), `pireps()` fetches each window through the existing `AwcClient.get` (per-endpoint single-flight lock, cache, 20 req/min guard, stale fallback), merges + de-duplicates by `(obsTime, lat, lon, rawOb)`, clips to `[now-age, now]`, newest first; per-entry TTL (`CLOSED_TTL_S` 3600 s for windows ended > 10 min ago, `TTL_S` 300 s otherwise); `metadata.window`, `windows[]` (per-window count/truncated/closed/cached/error), `truncated` (any window hit 400), `incomplete`; warning log for a failed window; `MAX_CACHE_ENTRIES` 64 → 128; `utcnow()` hook for tests
- `wogm/layers.py`: `Layer.edge_mask_cells` / `edge_mask_sides` / `edge_mask()` / `cache_name()`; `gtg_edr` masks 12 cells on the east edge (`WOGM_GTG_EAST_EDGE_MASK`, 0–200, default 12; evidence in the comment and below); `/api/layers` gains `edge_mask`
- `wogm/grids.py`: `edge_mask_outside()` (west/east/south/north strips in grid-index space, 1e-6-cell tolerance) and an `edge_mask` argument for `sample` / `sample_projected` (NaN → transparent)
- `wogm/render.py`: `render_tile` passes `layer.edge_mask()`
- `wogm/app.py`: tile disk cache dir is `layer.cache_name()` (`gtg_edr@e12`), so tiles rendered without or with another mask are never reused
- `web/overlays.js`: one line, status shows "(incomplete, some time windows failed)" when `metadata.incomplete`
- `tests/test_awc.py`: mock AWC answers each `date`/`age` window from the fixture (inclusive ends), wall clock pinned to the fixture time; new tests for window list/URLs (age 2 and 1–6 coverage), closed vs open TTL, recently ended window stays open, merge + de-dup + clip + `metadata.window`, partial truncation (`[False, False, True, False]`, count > 400), partial rate-guard failure (`incomplete`); existing cache/guard/API tests updated to 4 windows
- `tests/test_grids.py`: synthetic LCC field of ones, east mask 10 → last 10 columns NaN, others 1 (bilinear + nearest); other sides + bad side
- `tests/test_render.py`: rendered z4/5/5 tile of the synthetic field: masked pixels alpha 0, rest 255; gtg_edr-only mask; `cache_name`; env parsing
- `tests/test_app.py`: DAFS tile cache path uses `cache_name()`
- `pyproject.toml`, `uv.lock`: `eccodeslib==2.50.0.34; sys_platform != 'win32'` (CI fix, see below)
- `harness/PLAN.md`: M5c status + task boxes
How to run:
- `uv sync --locked`; `uv run uvicorn wogm.app:app --port 8000`; `curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"`
- Edge mask width: `WOGM_GTG_EAST_EDGE_MASK=0` (off) … `200`; default 12
Live AWC checks before coding (generic wogm User-Agent, 6 requests in total, scratch dir outside the repo):
- `pirep?bbox=20,-130,55,-60&age=0.5&date=20261211_0300` → 200, 65 reports, obsTime 02:30–03:00Z (fractional age accepted)
- `…&age=1&date=20261211_0300` → 200, 142 reports, 02:00–03:00Z; `…&age=0.5&date=20261211_0230` → 79 reports, 02:00–02:30Z. 65 + 79 = 144 = 142 + 2: both window ends are inclusive, so reports exactly on a boundary appear twice (handled by the de-dup)
- At 15:12Z: `…&age=0.5&date=20261211_1530` (end in the future) → 200, 25 reports, 15:00–15:07Z, so the open window can use a stable, future end
- Comparison at 15:20Z: the old single request `…&age=2` → 362 reports (13:20–15:16Z), the same as the windowed result at 15:19Z (362)
Upstream request count (default view: CONUS, age 2): a cold browser load = **4** AWC requests (open half hour, 2 closed half hours, 1 closed hour). A repeat within 5 min = 0. Steady state: 1 request per 5 min (the open window). Around each :00/:30 rollover: at most 3–4 in that 5 min (new open window, new oldest hour, one refresh of the just-ended window while it is < 10 min old). The guard (20/min) and the per-endpoint single-flight lock are unchanged; `age=6` = 12 windows on a cold load.
Verification:
- `uv sync --locked` → `Checked 47 packages` (Windows) → PASS
- `uv run ruff check .` → `All checks passed!`; `uv run ruff format --check .` → `36 files already formatted` → PASS
- `uv run pytest -q` → `186 passed` (M5b baseline 173; +13) → PASS
- `node --test tests/web/*.test.mjs` → `tests 8, pass 8, fail 0` → PASS
- `curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2"` at 15:18:54Z → `window ['2026-12-11T13:18:54Z', '2026-12-11T15:18:54Z']`, `count 362`, `upstream_count 441` (before de-dup/clip), `truncated False`, `incomplete False`; windows 15:00–15:30 (50, open), 14:30–15:00 (92), 14:00–14:30 (111), 13:00–14:00 (188) → 2 h window PASS; **count > 400: UNVERIFIED** (15Z = 07–10 local, quiet; no window was near 400)
- Two identical requests (5.36 s cold, 0.013 s cached): `grep -c "AWC upstream GET.*pirep" server.log` → `4` (dates 1530/0.5, 1500/0.5, 1430/0.5, 1400/1) → PASS (≤ 4). After a restart, browser load + curl → again 4
- Tile criterion, `uv run python -c` (z4/5/5, gtg_edr FL340 f001, pixels projected back to grid indices, easternmost 10 columns = `fi > nx-11`):
  ```
  2026121023 {'east': 12} px in easternmost 10 cols: 508 max alpha: 0 visible px elsewhere: 619
  2026121114 {'east': 12} px in easternmost 10 cols: 508 max alpha: 0 visible px elsewhere: 2095
  ```
  Through the server (`/tiles/gtg_edr/<run>/1/4/5/5.png?level=FL340`, new `data/tiles/gtg_edr@e12/`): max alpha 0 in the same 508 pixels for both runs → PASS. Before the cache-key change, the server served an old pre-M5c tile from `data/tiles/gtg_edr/` with alpha 255 there, which is why the mask is now in the cache dir name
- Screenshot `data/m5c.png` (headless Chrome 1400×900, `/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps&panel=0`, DAFS run 2026-12-11 13Z): PIREP symbols over the whole CONUS plus offshore Atlantic/Caribbean reports; API at that moment `count 368, incomplete False, truncated False`. The 13Z run has no visible eastern band, so the masked strip (36 km) is not distinguishable at z4
GTG eastern-boundary evidence (share of the column ≥ 0.15 "light"; `interior` = cols 100…nx-101):
- 2026121018 f001 FL340: col −1…−12 = 38 38 36 32 23 16 12 11 8 5 3 4 %; baseline (cols −20…−40) about 6 %; interior 8.9 %
- 2026121019 f001 FL340: 41 39 37 33 29 25 20 17 13 10 9 9 %; baseline about 7 %; interior 9.3 %
- 2026121023 f001 FL340: 38 37 34 31 25 19 13 11 10 9 9 9 %; baseline about 9 %; interior 11.4 %
- By row quarter the excess sits in rows 528–1056 (mid/north-east), for example 2026121019 rows 528+: col −1 100 %, col −10 41 %, col −20 29 %
- **Not present** in the current run 2026121114 (fetched today: f001 FL340, f001 FL250, f006 FL340). Edge columns equal the cols −20…−40 level (for example f001 FL340: 22 22 22 21 … vs 17–26 %), driven by real weather in the north-east rows. Not visible either at longer lead times of the older runs (2026121023 f006/f013, 2026121018 f018)
- Conclusion: the band exists but is intermittent (3 of 4 runs from 2026-12-10, f001). Excess over baseline ends at col −9, −12 and −9, hence a **12-cell** mask (36 km), applied to all fhrs/levels (cheap, and the artefact cannot be predicted per run)
CI: Linux ecCodes
- Cause (GitHub Actions run 48810546201, ubuntu-latest: `RuntimeError: Cannot find the ecCodes library`): PyPI `eccodes 2.50.1` ships wheels `cp3xx-win_amd64` (binary bundled) and `py3-none-any` (pure Python, no library), checked via the PyPI JSON API. The binary for Linux/macOS is the separate `eccodeslib` (2.50.0.34, requires `eckitlib==2.5.0.34`; wheels manylinux_2_28 x86_64/aarch64 and macOS 15 arm64/x86_64 for cp311–cp315)
- Fix: `"eccodeslib==2.50.0.34; sys_platform != 'win32'"` in `[project].dependencies`; `uv lock` → `Added eccodeslib v2.50.0.34`, `Added eckitlib v2.5.0.34`. The lock has `eccodeslib-2.50.0.34-cp312-cp312-manylinux_2_28_x86_64.whl` (+ aarch64, macOS) and the marker `sys_platform != 'win32'`
- Windows: `uv sync --locked` → OK (eccodeslib not installed); `uv run python -c "import eccodes; print(eccodes.codes_get_api_version())"` → `2.50.1`
- Linux, proved locally: `docker run --rm -v <repo>:/src:ro ghcr.io/astral-sh/uv:python3.12-bookworm-slim` (repo copied to /w inside the container without `.venv`/`data`/`.git`, so the Windows venv is untouched) → `uv sync --locked` installs `eccodes==2.50.1`, `eccodeslib==2.50.0.34`; `import eccodes` → `x86_64 2.50.0`; `uv run ruff check .` → `All checks passed!`; `uv run pytest -q` → `185 passed, 1 skipped` (skip: Node 22+ not installed in the image) → PASS. The first Linux run of the final tree found 2 failures in the new edge-mask grid test (PROJ round-off at exact grid points pushed `fi` just above `nx-11`). Fixed with a 1e-6-cell tolerance in `edge_mask_outside`; re-run green
- GitHub CI itself: UNVERIFIED until the orchestrator pushes this branch
Deviations from plan:
- Windows: the plan's "age × 2 half-hour windows, end rounded down" would miss the newest 0–30 min. Instead: open half hour `[F, F+30]` (F = now floored to :00/:30; future end accepted by AWC), `2·age−2` closed half hours, and **one closed hour at the old end**. Full coverage of `[now−age, now]` with still `2·age` requests (4 for 2 h). Pure half hours would need `2·age+1` (5) and break the ≤ 4 criterion. Because AWC returns newest first, if that hour hits 400 the reports lost are its oldest. The flag shows it per window
- Mask width 12 (measured 9–12) instead of 10, configurable via `WOGM_GTG_EAST_EDGE_MASK`. It is applied as NaN on the sampled pixels whose bilinear stencil touches a masked column (in grid-index space), rather than by editing the field array (no 7.6 MB copy per tile; same result)
- Extra: tile disk cache dir includes the mask (`gtg_edr@e12`); `metadata.incomplete` + `windows[]`; a one-line front-end status for `incomplete`; `edge_mask` in `/api/layers`
Open issues / follow-ups:
- Windows are fetched sequentially under the per-endpoint lock: a cold load takes about 4× one AWC call (5.4 s measured). Once AWC was slow: the browser's first load lost the 14:30–15:00 window to the 10 s timeout and showed 283 instead of about 361 reports, with no log line. Fixed by the new warning log + `incomplete` flag. M8a could fetch windows in parallel (still inside the 20/min guard)
- `metadata.count > 400` still to be seen on a busy US afternoon (about 18–23Z)
- The band is intermittent. Re-measure after DAFS changes. IFI was not examined. GTG-N (M4b) keeps 0
- Old tiles under `data/tiles/gtg_edr/` are orphaned by the new cache dir (safe to delete; M8b pruning will handle such dirs)
- Documenter: `/api/pireps` `metadata.window` / `windows` / `incomplete`, half-hour window design and request count, `WOGM_GTG_EAST_EDGE_MASK`, `edge_mask` in `/api/layers`, tile cache dir naming, `eccodeslib` on Linux/macOS, test count 186

## M8a — Single-flight downloads and bounded upstream traffic — 2026-12-11 — DONE
Branch: `reactivate/M8a` (from `reactivate/M5c` @ 139d6e6; uncommitted)
Changed files:
- `wogm/config.py` (new): frozen `Settings` read once from env: `WOGM_KEEP_RUNS_GFS=4`, `WOGM_KEEP_RUNS_DAFS=6`, `WOGM_KEEP_RUNS_GTGN=8`, `WOGM_NOMADS_PER_MIN=60`, `WOGM_AWS_PER_MIN=120`, `WOGM_MAX_CONCURRENT_DOWNLOADS=4`, and `WOGM_GTG_EAST_EDGE_MASK=12` (moved here from `layers.py`; same default and 0..200 bounds). `env_int`, `from_env(env)`, `Settings.keep_runs(source)`. Tests override by monkeypatching `config.settings`
- `wogm/limits.py` (new): `KeyedLocks` (single-flight per key; per-key locks created/removed under a short mutex), `UpstreamBudget` (sliding 60 s window, injectable clock, raises `UpstreamBusy(retry_after)` without charging), `DownloadSlots` (BoundedSemaphore, waits up to `download_wait_s`=15 s, then `UpstreamBusy`, retry 5 s), shared `NOMADS`/`AWS`/`DOWNLOADS` + `reset()`, `budget_for_host` (`*.ncep.noaa.gov` → NOMADS, `*.amazonaws.com` → AWS), httpx request hook `charge_request` / `EVENT_HOOKS`
- `wogm/app.py`: `get_field` takes the short `_lock` only for dict access; a miss takes the field's own `KeyedLocks` lock + a download slot, never the global lock during I/O; latest-run discovery is single-flight per source; `UpstreamBusy` → 503 + `Retry-After` (exception handler; discovery falls back to a cached local run when one exists); `tile()` validates the explicit run (400), then refuses runs outside `Source.allowed_runs(latest)` with 404 "outside the served window" before any download; tiles outside a DAFS grid return a cached transparent PNG without `get_field` (and nothing is written to disk); warning if a loaded DAFS field differs from the known grid constants; `/api/pireps` docstring now says open window 5 min, closed windows 1 h
- `wogm/sources.py`: `Source.allowed_runs(latest, n=None)` (newest N cycle ids by cycle step)
- `wogm/grids.py`: `KNOWN_GRIDS` (`dafs_conus`, `dafs_ak`; constants moved from `tests/conftest.py`), `tile_intersects_grid(grid, z, x, y)`, `matches_known_grid`
- `wogm/dafs.py`: `PRODUCTS[*]["grid"]`; client carries the budget hook; timeout 60 → 30 s
- `wogm/gfs.py`: client carries the budget hook; timeout 30 → 20 s
- `wogm/layers.py`: edge-mask width from `config.settings.gtg_east_edge_mask` (`_env_int` removed)
- `wogm/awc.py`: single-flight per (endpoint, params) via `KeyedLocks` (was one lock per endpoint); `pireps()` fetches its windows concurrently (`PIREP_FETCH_WORKERS=4`) through the same cached, rate-guarded `AwcClient.get` (20/min guard check-and-charge is atomic under the client lock); `incomplete` flag + warning log kept; `upstream_requests` counter under the lock; module docstring mentions closed windows cached 1 h
- `web/overlays.js`: header mentions closed PIREP windows cached 1 h; status text "(AWC limit, newest only)" → "(a time window hit the AWC 400 cap; its oldest reports are missing)"
- `web/main.js`: keydown comment now says Left/Right arrows or PageDown/PageUp
- `tests/test_limits.py` (new, 13 tests): slow load of field A does not delay warm field C or cold field B (< 0.1 s, events, no sleeps); same field → one load (6 threads); failed load not cached, lock released; budget with fake clock (retry_after, refused hits not charged); host mapping; hook charges each request; gfs/dafs clients carry the hook + new timeouts; DAFS fetch stops before the range GET when NOMADS budget is exhausted; GFS `UpstreamBusy` propagates (not swallowed into RunNotFound/502); download slots cap concurrency; `get_field` uses slots; settings defaults/env/bounds/frozen; run window
- `tests/test_app.py`: explicit-run window (GFS 4th newest 200, 5th/archive/future 404 with no load and no tile dir; DAFS 6th 200, 7th 404; invalid hour still 400); configurable window; DAFS `2/4/8/8` (fhr 2, z4 x8 y8) → 200 transparent, `load_field` not called; `UpstreamBusy` → 503 + `Retry-After`; discovery budget → 503, or the cached run. Existing tests moved to in-window runs; out-of-domain tile no longer written to disk
- `tests/test_grids.py`: intersect true for `4/3/5`, false for `4/8/8`, plus world tile, a z7 tile fully inside, west-edge/Pacific tiles, AK across the antimeridian; brute-force check over all z2–z5 tiles (no false negatives, CONUS and AK); `matches_known_grid`
- `tests/test_awc.py`: concurrency proof with a 4-party barrier in the transport (would time out if windows were sequential) and two simultaneous identical requests → 4 upstream GETs total; failed window → `incomplete` + warning log; window-order assertions made order-independent
- `tests/test_render.py`: edge-mask env test now goes through `config.from_env`
- `tests/conftest.py`: autouse fixture resets `config.settings` and the limits per test; grid attrs come from `wogm.grids.KNOWN_GRIDS`
- `harness/PLAN.md`: M8a marked DONE with tasks ticked; Summary/Inventory/Done table refreshed (M5b `be3a936`, M5c `157e9a1`, docs `139d6e6`, 186 tests at M5c, CI green in run 48817014940, AWC fractional `age` verified)
How to run: `uv run uvicorn wogm.app:app --port 8000`; limits via the `WOGM_*` env vars above (e.g. `WOGM_KEEP_RUNS_DAFS=12 WOGM_NOMADS_PER_MIN=30 uv run uvicorn ...`)
Verification:
- `uv sync --locked` → `Checked 47 packages` (no dependency change, so `uv.lock`/eccodeslib marker untouched; no Linux docker re-run needed)
- `uv run ruff check .` → `All checks passed!`; `uv run ruff format --check .` → `39 files already formatted`
- `uv run pytest -q` → `227 passed` (was 186)
- `node --test tests/web/*.test.mjs` → `pass 8, fail 0`
- Server (Git Bash, port 8000, PID 43380, stopped afterwards; `data/dafs` moved aside first and merged back after the checks):
  - Concurrency, cold `gtg_edr` FL300 tile started in the background, then 0.15 s later a new tile of the already loaded FL340 f001 field → PASS:
    ```
    rep1 warm FL340 f001 5/7/11 (new tile): 200 0.041119   | rep1 cold FL300 f002 4/3/5: 200 0.420073
    rep2 warm FL340 f001 5/8/11 (new tile): 200 0.038566   | rep2 cold FL300 f003 4/3/5: 200 0.521068
    rep3 warm FL340 f001 5/7/12 (new tile): 200 0.028176   | rep3 cold FL300 f004 4/3/5: 200 0.445735
    ```
  - Empty `data/dafs`: `curl ... /tiles/gtg_edr/latest/2/4/8/8.png?level=FL300` → `200 0.507757` (time = DAFS latest-run discovery); `ls data/dafs | wc -l` → `0`; `find data/dafs -name '*.grib2' | wc -l` → `0` → PASS
  - `curl ... /tiles/t2m/2024060100/0/0/0/0.png` → `404` `{"detail":"run 2024060100 outside the served window (4 newest GFS 0.25° runs: 2026120918..2026121012)"}`; `ls data/gfs | grep -c 2024060100` → `0` → PASS
  - PIREPs (extra): cold `/api/pireps?bbox=20,-130,55,-60&age=2` → `0.644562` s with 4 upstream GETs in the log (M5c measured 5.4 s sequential); repeat → `0.010697` s, 4 cache hits; one single AWC call (`advisories?type=sigmet`) → `0.177196` s
Deviations from plan:
- Budgets are charged per HTTP request through an httpx event hook in the `gfs`/`dafs` clients (also covers latest-run HEAD probes and the CLIs), not by a single charge in `get_field`. This counts actual NOMADS/AWS hits. If AWS is exhausted, GFS answers 503 rather than falling back to NOMADS
- Extra setting `download_wait_s` (15 s, not an env var): how long a request waits for a download slot before 503
- `tile_intersects_grid` tests every grid point on the grid's outer ring (3 km spacing, cached per grid) inside the tile's lon/lat box, plus tile centre/corners inside the grid, instead of 16 border points per tile edge. It is exact up to a sub-cell sliver, has no lon_0+180 cut problems, and has a brute-force no-false-negative test
- The plan's "2/4/8/8" for the grid test is read as fhr 2 + tile z4/x8/y8 (z2 cannot have x=4), so `tile_intersects_grid` is tested with `4/8/8`
- Out-of-domain transparent tiles are not written to the tile disk cache (cheap to regenerate; saves disk)
- `WOGM_DATA_DIR` stays in `wogm/gfs.py` (needed before config users load)
Open issues / follow-ups:
- The GFS window follows `latest_run_info`, which prefers a local manifest under 48 h old: here the manifest run 2026121012 was "latest", so newer upstream GFS runs were outside the window until the manifest ages out or discovery is used. Consider preferring discovery when it is newer (M8 ingest)
- One process only; budgets and locks are not shared across uvicorn workers (as planned)
- FastAPI's thread pool (40) can still fill with requests waiting on the same cold field or a download slot; the M8b per-client and cold-tile limits address this
- Documenter: `wogm/config.py` settings table (all `WOGM_*` incl. the moved `WOGM_GTG_EAST_EDGE_MASK`), 503 + `Retry-After`, 404 "outside the served window", transparent out-of-domain tiles, concurrent PIREP windows; `docs/ARCHITECTURE.md:307` still quotes the old "(AWC limit, newest only)" status text; test count 227

## M8b — Disk-cache cap, per-client rate limits, gzip, basic headers — 2026-12-11 — DONE
Branch: `reactivate/M8b` (from `reactivate/M8a` @ 0764e34; uncommitted)
Changed files:
- `wogm/config.py`: new settings `WOGM_TILE_CACHE_MB=2048`, `WOGM_GRIB_CACHE_MB=3072`, `WOGM_TILE_RATE_PER_MIN=600`, `WOGM_TILE_BURST=120`, `WOGM_COLD_TILE_PER_MIN=30`, `WOGM_API_RATE_PER_MIN=30`, `WOGM_TRUST_PROXY=0` (0..5 = number of trusted proxies), `WOGM_DOCS=1`; non-env `prune_interval_s=600`, `prune_every_files=500`, `max_tracked_clients=10000`; `env_bool` helper
- `wogm/cache.py` (new): scan of `data/tiles` and `data/gfs` + `data/dafs` (allocated size: `st_blocks`, or size rounded up to 4 KiB on Windows), `prune_tiles` / `prune_grib` / `prune` (phase 1: runs outside the M8a window and tile dirs of stale layer variants such as pre-mask `gtg_edr`; phase 2: oldest mtime first; stops at ≤ 90 % of the cap), `windows()` (newest local run or the server's discovered latest run; run dirs more than one cycle in the future are ignored), `Pruner` background thread (startup, then every 10 min or 500 new files), CLI `python -m wogm.cache prune|du`. Safety: every delete is re-checked with `resolve()` to lie inside the data dir; symlinks and junctions are never followed or deleted; a cache root that is a link is refused; `*.part` files younger than 1 h and `manifest.json` (phase 2) are kept; empty dirs are removed only if this pass emptied them or they are older than 60 s
- `wogm/limits.py`: `ClientLimited` (→ 429), `ClientLimiter` (token bucket per client, LRU-bounded, injectable clock, refused requests not charged, honest `retry_after`), `ClientLimits` (tiles / cold tiles / AWC API), `client_ip(peer, x_forwarded_for, trust_proxy)`, shared `CLIENTS` rebuilt by `reset(settings, clock)`
- `wogm/app.py`: `GZipMiddleware(minimum_size=1000, compresslevel=6)` (Starlette 1.10 excludes `image/png` by default; tested); pure-ASGI `SecurityHeadersMiddleware` (`X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin` on every response incl. static files and errors); `/docs`, `/redoc`, `/openapi.json` served by own routes that return 404 when `WOGM_DOCS=0` (checked per request); 429 handler with `Retry-After` (503 for busy upstream unchanged); tile endpoint charges the tile bucket first, the cold bucket only in the request that actually loads a field (`get_field(..., on_load=)`; waiters on a single-flight load are not charged); `/api/pireps` and `/api/advisories` charge the AWC bucket before calling AWC; cached tile read tolerates `OSError` (pruned/vanished → re-render); tile cache write is best effort (`_store_tile`); a GRIB load that hits `FileNotFoundError` is retried once; the `pruner` starts/stops in the FastAPI lifespan and is fed `note_new_file()` after each tile write / field load (pruning never runs on a request thread or under a lock)
- `tests/test_cache.py` (new, 17 test functions, 19 cases on Windows with the junction variants; 3 symlink cases skip on Windows without the symlink privilege, junction variants run there; all run on Linux): out-of-window first then oldest, ≤ 90 % of the cap, stale layer variant, unknown dirs by age, `.part`/manifest kept, DAFS window vs older GFS file, future run dir ignored, CLI `du`/`prune`, links inside the cache and a linked cache root (symlink + junction) never touched, file symlink to outside kept, `_delete` refuses `..` escapes, young writer dirs kept, `Pruner` wake after N files / thread start-stop / survives errors
- `tests/test_limits.py`: +6 tests (M8b settings/env/bounds, burst then refill with a fake clock, refused requests not charged + Retry-After, clients independent + LRU bound, `X-Forwarded-For` ignored unless trusted (rightmost entry, spoofed leftmost ignored, too few hops / invalid → peer), `reset` builds the buckets)
- `tests/test_app.py`: +10 tests (`/api/pireps` + `/api/advisories` gzip, tile PNG not gzipped, small JSON not gzipped; security headers on JSON/PNG/static/400; `/docs` `/redoc` `/openapi.json` 200 by default, 404 with `WOGM_DOCS=0`; AWC 30 → 429 + `Retry-After: 2`, refused calls never reach AWC; tile burst → 429, spoofed XFF ignored, trusted proxy separates clients; cold bucket charged per field load only; 503 and 429 distinct; pruned GRIB re-fetched; failed cache write still serves; new files counted for the pruner)
- `harness/PLAN.md`: M8b status, task boxes, Done table, summary line
How to run: `uv run uvicorn wogm.app:app --port 8000` (pruner starts with the app); `uv run python -m wogm.cache du` / `prune` (honours `WOGM_DATA_DIR`, `WOGM_TILE_CACHE_MB`, `WOGM_GRIB_CACHE_MB`); behind one reverse proxy set `WOGM_TRUST_PROXY=1`; public hosts may set `WOGM_DOCS=0`
Verification:
- `uv sync --locked` → `Checked 47 packages` (no dependency change; `uv.lock` and the eccodeslib marker untouched)
- `uv run ruff check .` → `All checks passed!`; `uv run ruff format --check .` → `41 files already formatted`
- `uv run pytest -q` → `259 passed, 3 skipped` (was 227; skips = dir/file symlinks need a Windows privilege)
- `node --test tests/web/*.test.mjs` → `pass 8, fail 0`
- Linux (docker `ghcr.io/astral-sh/uv:python3.12-bookworm-slim`, repo copied without `.venv`/`data`/`.git`): `uv sync --locked` OK, `ruff check` OK, `pytest -q -rs` → `259 passed, 1 skipped` (skip: Node not in image; symlink tests run and pass). The first Linux run found one failure: reading/cleaning a tile path whose parent is a file raises `NotADirectoryError` there (Windows: `FileNotFoundError`), so the cached-tile read now catches `OSError` and the `.part` cleanup is wrapped; re-run green
- Criterion 1 (on a copy; `data/tiles` copied to `scratchpad/m8b/data/tiles`, 702 files, `du -sm` 11): `WOGM_DATA_DIR=<scratch>/m8b/data WOGM_TILE_CACHE_MB=1 uv run python -m wogm.cache prune` →
  ```
  tiles: 10.7 MB -> 0.9 MB (cap 1 MB; deleted 648 files, 9.8 MB, 331 of them out-of-window/stale)
  grib: 0.0 MB -> 0.0 MB (cap 3072 MB; deleted 0 files, 0.0 MB, 0 of them out-of-window/stale)
  ```
  `du -sm <scratch>/m8b/data/tiles` → `1` (apparent 785 KB, 54 files left) → PASS. The real `data/tiles` still has 702 files / 11 MB
- Server (PowerShell `Start-Process uv … --port 8000`, PID 21848, default settings; stopped by PID with `taskkill /T` afterwards):
  - Criterion 2: `curl -s -H "Accept-Encoding: gzip" -D - -o /dev/null ".../api/advisories?type=isigmet" | grep -i content-encoding` → `content-encoding: gzip` (same response also has `x-content-type-options: nosniff`, `referrer-policy: strict-origin-when-cross-origin`) → PASS
  - Criterion 3: 40 × `/api/advisories?type=sigmet` → `30 200` / `10 429`; a 429 carries `retry-after: 2` and `{"detail":"rate limit: too many AWC API requests from this client; retry in 2 s"}`; server log: exactly one `AWC upstream GET …/airsigmet?format=json` (plus one `…/isigmet` from criterion 2) → PASS
- Front-end under the default limits (headless Chrome 1400×900 etc., CDP port 9333, PID 42264, fresh `--user-data-dir` `scratchpad/m8b/chrome-1`; script `scratchpad/m8b/cdp_m8b.mjs`, outside the repo; `/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet`; tile requests counted per page load via `Network.*` events):
  | Scenario (default limits) | Tile requests | 429 | Peak / 10 s |
  |---|---|---|---|
  | Page load 1400×900 (z4) | 28 | 0 | 28 |
  | Page load 1920×1080 | 45 | 0 | 45 |
  | Page load 2560×1440 | 104 | 0 | 104 (close to the 120 burst) |
  | Page load 3840×2160 (4K) | 196 | **62** | 196 |
  | Fast zoom z4→z7 (3 wheel steps in 0.75 s), 6 fast pans, zoom out, 6 pans, 1920×1080 | 454 | **190** | 444 |
  | Slider: holding → f001→f018 (120 ms/key) | 28 | 0 | 28 (debounce loads only f018) |
  | Slider: stepping ← one hour per 0.7 s, 17 steps, 1400×900 | 476 (17 fields) | **198** | 420 |
  AWC requests per page load: 2 (pireps, sigmet), 0 × 429. Cold-tile bucket: 17 field loads in 12 s, no 429. **A normal page load at up to 2560×1440 is fine, but a 4K screen, a fast zoom/pan or hour-by-hour slider stepping trips the default tile bucket (burst 120, 600/min).** Canceled Leaflet requests are counted too
  - Proposed better default: `WOGM_TILE_BURST=600`, `WOGM_TILE_RATE_PER_MIN=1200`. Re-run with exactly those values (server PID 17972, stopped afterwards): 4K load 292 requests 0 × 429; zoom/pan 441, 0 × 429; slider 0.7 s/step 476, 0 × 429; server log 0 × 429. The cold bucket (30 field loads/min) and the NOMADS/AWS budgets still bound the expensive part (downloads/decodes), so the larger tile burst mostly admits cheap cache hits and renders of loaded fields. The code keeps the plan values (user decision 5) until the user accepts the change
  - No startup prune deletions in the server logs (real caches far below the caps)
Deviations from plan:
- `WOGM_TRUST_PROXY` is a hop count (0..5) instead of a 0/1 flag; `1` behaves as planned for one proxy. With N trusted proxies the N-th `X-Forwarded-For` entry from the **right** is used (the address the outermost trusted proxy saw), not the leftmost "first hop": the leftmost entry is written by the client and would let anyone reset their bucket by sending a random header
- Cold-tile bucket: charged once per actual field load (memory-cache miss after the single-flight wait; download or decode from disk), not per tile of a not-yet-loaded field. Charging every tile of a cold field would cost about 28 tokens per slider step at 1400×900 and exhaust 30/min in one step
- Cold and AWC buckets use burst = per-minute value (30); only the tile bucket has a separate burst (as planned)
- Prune phase 1 also removes tile dirs of stale variants of known layers (`gtg_edr` without `@e12`, the M5c follow-up); unknown dirs are pruned by age only. Phase 1 stops at 90 % like phase 2 (out-of-window runs are not deleted while under the cap)
- `/docs`, `/redoc`, `/openapi.json` are app routes checked per request (so tests and operators can toggle `WOGM_DOCS` without rebuilding the app) instead of FastAPI's `docs_url`/`openapi_url` constructor arguments
- Extra: `python -m wogm.cache du`; `compresslevel=6` (Starlette default 9 is CPU-heavy for PIREP JSON); cache writes best effort; GRIB `FileNotFoundError` retried once
- The final `OSError`/`.part` cleanup fix came after the server checks; it only changes error paths and is covered by the Linux and Windows test runs
Open issues / follow-ups:
- **User decision:** accept `WOGM_TILE_BURST=600` / `WOGM_TILE_RATE_PER_MIN=1200` as defaults (measured above), or keep 120/600 and document the 429s for 4K screens and fast zoom/pan
- Front-end: Leaflet shows a missing tile after a 429 and does not retry. Options: retry after `Retry-After`, and `updateWhenZooming: false` to skip intermediate zoom levels (fewer requests during wheel zooms)
- Leaflet-canceled requests still cost tokens (the server cannot tell)
- One process only: buckets and the pruner are per process (as planned); with several workers each has its own buckets and pruner
- Windows: the startup/periodic prune cannot delete a file another process holds open (skipped and retried next pass); empty dirs are removed on every pass, also in the real data dir (empty dirs only)
- Windows test coverage of directory/file symlinks needs the symlink privilege (Developer Mode); junctions are covered; Linux CI covers symlinks
- Documenter: settings table (`WOGM_TILE_CACHE_MB`, `WOGM_GRIB_CACHE_MB`, `WOGM_TILE_RATE_PER_MIN`, `WOGM_TILE_BURST`, `WOGM_COLD_TILE_PER_MIN`, `WOGM_API_RATE_PER_MIN`, `WOGM_TRUST_PROXY` hop semantics, `WOGM_DOCS`), 429 vs 503, `python -m wogm.cache prune|du`, pruning order and safety, gzip and the two headers, test count 259 (+3 skipped on Windows)

- [update 2026-12-11, orchestrator] User accepted the proposed tile defaults: `WOGM_TILE_BURST=600`, `WOGM_TILE_RATE_PER_MIN=1200` (wogm/config.py; tests/test_limits.py defaults assertion updated).
