# Worklog

## M1 — GFS 2 m temperature tiles over Google Maps, served locally — 2026-12-09 — DONE (browser visual check UNVERIFIED)
Branch: reactivate/M1 (from main; not committed)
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
- USER: rotate or restrict the Google API key. It is still in git history (commit 3d93b3b and earlier `googlemap.key` blobs). This milestone only untracks the file.
- USER: a browser visual check with a real key in `web/config.local.js` is still needed.
- `.gitignore` already ignored `sigwx/weatherongooglemap-edf0ada8eb8a.json`, which by its name looks like a Google service-account credential file. It is untouched and untracked, but the user may want to confirm it is not in history either.
- Starlette deprecation warning: `starlette.testclient` wants `httpx2` instead of `httpx`. This is harmless for now; revisit when pins are bumped.
- `latest` tiles are cached on disk per resolved run id. Old runs are not pruned yet (M8).

## M1a — Free map mode (Leaflet + OpenStreetMap) — 2026-12-09 — DONE
Branch: reactivate/M1 (not committed). Done by the orchestrator at the user's request ("try out free first").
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
