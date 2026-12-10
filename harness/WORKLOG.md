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
