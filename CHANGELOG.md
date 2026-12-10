# Changelog

One entry per completed milestone (source: `harness/WORKLOG.md`).

## [Unreleased]

Planned, not started: M2 archive legacy code · M3 time slider · M4 flight-level
wind/temperature · M5 PIREPs · M6 SIGMET/G-AIRMET · M7 GTG turbulence · M8
scheduled ingest + container.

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
