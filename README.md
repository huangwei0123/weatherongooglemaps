# weatherongooglemaps (`wogm`)

Weather tiles from NOAA's GFS model, rendered on demand and shown on a web map.
A small Python 3.12 service downloads one GFS 0.25° field at a time from NOAA's
public archive, turns it into standard XYZ PNG tiles, and serves them with a
browser front-end. The default map is the free Leaflet + OpenStreetMap
basemap. Google Maps is an option. This repository re-activates a 2015
aviation-weather tile system (NCL + G-WAN). The legacy code is still in the
tree and is described in [docs/LEGACY.md](docs/LEGACY.md).

![Screenshot: GFS 2 m temperature over an OpenStreetMap basemap](docs/img/screenshot.png)
<!-- Placeholder: docs/img/screenshot.png has not been added yet. -->

## Features

| Feature | Status |
|---|---|
| GFS 0.25° 2 m temperature (`t2m`), latest run, analysis (f000) | Working |
| On-demand XYZ PNG tiles, z0–z7, disk cache under `data/tiles/` | Working |
| Latest-run discovery on AWS, with NOMADS fallback for downloads | Working |
| Free basemap: Leaflet 1.9.4 + OpenStreetMap (default) | Working, checked in a headless browser |
| Google Maps basemap (`MAP_PROVIDER: "google"` + your own key) | Implemented, **not verified in a browser** |
| CLI to pre-fetch a GRIB2 field (`python -m wogm.gfs fetch`) | Working |
| Offline test suite (33 tests) | Working |
| Archive legacy code into `legacy/` (M2) | Planned, not started |
| Forecast-hour time slider f000–f048, legend (M3) | Planned |
| Flight-level wind speed and temperature (M4) | Planned |
| Live PIREPs from aviationweather.gov (M5) | Planned |
| SIGMET / G-AIRMET polygons (M6) | Planned |
| GTG-style turbulence diagnostics in numpy (M7) | Planned |
| Scheduled ingest, cache pruning, container (M8) | Planned |

## Quick start

### Prerequisites

- [uv](https://docs.astral.sh/uv/). It installs Python 3.12 for you (pinned in `.python-version`).
- Internet access to `noaa-gfs-bdp-pds.s3.amazonaws.com` (and `nomads.ncep.noaa.gov` as a fallback).
- A modern browser. No API key is needed for the default Leaflet map.

### Install and run

```sh
uv sync
uv run uvicorn wogm.app:app --port 8000
```

Open <http://127.0.0.1:8000/>. The first tile request downloads the 2 m temperature
field (about 0.9 MB) into `data/gfs/<run>/`. Later requests come from the cache.

Optional: pre-fetch the field before starting the server:

```sh
uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"
```

It prints the run id (e.g. `2026120918`) on stdout and the file path and size on stderr.

### Configuration (optional, Google Maps)

The project does **not** use a `.env` file. Browser settings live in the
git-ignored `web/config.local.js`:

```sh
cp web/config.example.js web/config.local.js     # PowerShell: Copy-Item web/config.example.js web/config.local.js
```

```js
window.WOGM_CONFIG = { MAP_PROVIDER: "google", MAPS_API_KEY: "<your-key>", MAP_ID: "" };
```

| Key | Values | Default |
|---|---|---|
| `MAP_PROVIDER` | `"leaflet"`, `"google"`, or `""` | `""`: Google if `MAPS_API_KEY` is set, otherwise Leaflet |
| `MAPS_API_KEY` | Google Maps JavaScript API key | `""` |
| `MAP_ID` | Google Map ID (optional) | `""` |

If `web/config.local.js` is missing, the server returns a stub at `/config.js`
and the page uses Leaflet + OpenStreetMap. Server-side options are listed in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#configuration).

### Getting a Google Maps key (only for `MAP_PROVIDER: "google"`)

1. In the Google Cloud Console, create a project and attach a billing account.
2. Enable **Maps JavaScript API**.
3. Under *APIs & Services → Credentials*, create an API key.
4. Restrict it to **HTTP referrers** `http://127.0.0.1:8000/*` (and your own host)
   and to the **Maps JavaScript API** only.
5. Put it in `web/config.local.js`. Never commit it. `googlemap.key`, `.env` and
   `web/config.local.js` are all in `.gitignore`.

Google mode has not been tested in a browser yet (see `harness/WORKLOG.md`).

## Project layout

| Path | Contents |
|---|---|
| `wogm/` | Python package: `gfs.py` (download, idx parsing, CLI), `layers.py` (layer registry), `render.py` (tile math, sampling, PNG), `app.py` (FastAPI) |
| `web/` | Front-end: `index.html`, `main.js` (Leaflet or Google), `style.css`, `config.example.js` |
| `tests/` | pytest suite. No network needed; `fixtures/sample.idx` is a real GFS idx excerpt |
| `data/` | Git-ignored cache for GRIB2 fields and rendered tiles (created at runtime) |
| `harness/` | Re-activation plan, work log, evaluation (agent hand-off files) |
| `docs/` | Architecture, data sources, legacy notes, development guide |
| `legacy/` | Archived code. Only `legacy/app.py` so far; the rest moves in M2 |
| `gfs/`, `tod/`, `sigwx/`, `sigwx.ngwx/`, `uvmap/`, `weather-map-tool/`, root `*.html`, `src/`, `jsf/`, `test/`, `tst/`, `tmp/` | 2015 legacy code, **not yet archived** and not runnable (see [docs/LEGACY.md](docs/LEGACY.md)) |

More docs: [ARCHITECTURE](docs/ARCHITECTURE.md) · [DATA_SOURCES](docs/DATA_SOURCES.md) ·
[LEGACY](docs/LEGACY.md) · [DEVELOPMENT](docs/DEVELOPMENT.md) · [CHANGELOG](CHANGELOG.md)

## License and ownership

All code in this repository, including the 2015 legacy code, is the
repository owner's own work (confirmed 2026-12-09) and may be ported and
reused. No `LICENSE` file has been added yet, so default copyright applies
until one is chosen. Third-party data and libraries have their own terms; see
[docs/DATA_SOURCES.md](docs/DATA_SOURCES.md). The vendored libraries under the
legacy front-end directories (jQuery, Knockout, Bootstrap, paper.js and others)
keep their original licenses.
