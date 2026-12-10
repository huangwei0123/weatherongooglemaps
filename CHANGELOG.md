# Changelog

One entry per completed milestone (source: `harness/WORKLOG.md`). Newest first.

## [Unreleased]

Planned, in this order: **M5** AWC PIREPs + SIGMET / international SIGMET /
G-AIRMET overlays (merges the former M6; the number M6 is retired) · **M4**
GFS flight-level wind speed and temperature (deprioritised until after M5) ·
**M7** global GTG-style turbulence diagnostics from GFS, benchmarked against
DAFS GTG v4 and PIREPs · **M8** scheduled ingest, cache pruning, configurable
basemap, container.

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
