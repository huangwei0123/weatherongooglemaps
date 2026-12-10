# weatherongooglemaps (`wogm`)

Self-hosted aviation-weather map tiles from public NOAA data. A small Python 3.12
service fetches single GRIB2 records from NOAA (GFS 0.25° global model and the
NOAA/NWS **DAFS** 3 km GTG v4 turbulence and IFI v2 icing grids over CONUS),
renders them on demand into standard XYZ PNG tiles, and serves them with a
browser front-end. The front-end has a layer, flight-level and forecast-hour selector.
The default basemap is the free Leaflet + OpenStreetMap. Google Maps is optional.
It is meant for developers, self-hosters and aviation-weather hobbyists and researchers.
It re-activates a 2015 aviation-weather tile system (NCL + G-WAN). That code is
archived under [`legacy/`](legacy/README.md) and described in [docs/LEGACY.md](docs/LEGACY.md).

> **Not for operational use.** This is a hobby/research tile server and is not an
> authoritative source. Do not use it for flight planning or briefing. Data: NOAA/NWS.

![Screenshot: GFS 2 m temperature over an OpenStreetMap basemap](docs/img/screenshot.png)

![Screenshot: DAFS GTG turbulence (EDR) at FL340 over CONUS, binned light/moderate legend](docs/img/turbulence.png)

## Features

| Feature | Status |
|---|---|
| GFS 0.25° 2 m temperature (`t2m`), global, f000–f048 every 3 h | Working |
| DAFS GTG v4 turbulence (`gtg_edr`, EDR, FL010–FL450, f000–f018 hourly, CONUS) | Working (M4a) |
| DAFS IFI v2 icing probability (`ifi_prob`, %) and severity (`ifi_sev`, trace–severe), FL010–FL300, f001–f018 hourly, CONUS | Working (M4a) |
| On-demand XYZ PNG tiles z0–z7, `?level=FL340` for flight-level layers, disk cache under `data/tiles/` | Working |
| Tiles outside the DAFS domain: 200 with a fully transparent PNG | Working |
| Latest-run discovery (GFS on AWS, DAFS on NOMADS); 404 for runs that do not exist upstream | Working |
| Panel: layer selector, level selector, forecast-hour slider with UTC valid time, opacity, legend (gradient or binned), "Not for operational use" footer | Working, checked in headless Chrome (Leaflet) |
| URL parameters `?layer=&fhr=&level=`, arrow keys step the forecast hour | Working (URL path checked headless; slider/keys not exercised interactively) |
| Free basemap: Leaflet 1.9.4 + OpenStreetMap (default) | Working |
| Google Maps basemap (`MAP_PROVIDER: "google"` + your own key) | Implemented, **UNVERIFIED** (no key used in testing). Overlay limited to z0–z7 |
| CLIs to pre-fetch records: `python -m wogm.gfs fetch`, `python -m wogm.dafs fetch` | Working |
| Offline test suite (123 tests), ruff lint, GitHub Actions CI (Ubuntu + Windows) | Tests and lint pass locally; CI run **UNVERIFIED** (not pushed yet) |
| Legacy code archived in `legacy/`, MIT licence | Done (M2) |
| Alaska IFI layer, GTG components (CAT/MWT/CIT), column-max EDR, SLD | Not done (M4a stretch; ingest code for AK and column max exists, no layer) |
| Live PIREPs + SIGMET / international SIGMET / G-AIRMET overlays (M5) | Planned |
| Flight-level wind speed and temperature from GFS (M4) | Planned (after M5) |
| Global GTG-style turbulence diagnostics from GFS, benchmarked against DAFS and PIREPs (M7) | Planned |
| Scheduled ingest, cache pruning, configurable basemap, container (M8) | Planned |

## Quick start

### Prerequisites

- [uv](https://docs.astral.sh/uv/). It installs Python 3.12 for you (pinned in `.python-version`).
- Internet access to `noaa-gfs-bdp-pds.s3.amazonaws.com` (GFS) and `nomads.ncep.noaa.gov`
  (DAFS; GFS fallback).
- A modern browser. No API key is needed for the default Leaflet map.

### Install and run

```sh
uv sync
uv run uvicorn wogm.app:app --port 8000
```

Open <http://127.0.0.1:8000/>. Each layer's first tile downloads one GRIB2 record
(GFS 2 m temperature about 0.9 MB, DAFS one level about 1 MB) into `data/`. Later
requests come from the cache.

Example pages:

| URL | Shows |
|---|---|
| <http://127.0.0.1:8000/?layer=t2m&fhr=24> | GFS 2 m temperature, f024 |
| <http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1> | GTG turbulence at FL340, f001 |
| <http://127.0.0.1:8000/?layer=ifi_prob&level=FL100&fhr=1> | IFI icing probability at FL100 |
| <http://127.0.0.1:8000/?layer=ifi_sev&level=FL100&fhr=1> | IFI icing severity at FL100 |

An unknown layer or hour falls back to the first layer or the nearest hour, and the page shows a notice.
Tile and API examples:

```sh
curl -s http://127.0.0.1:8000/api/layers
curl -s "http://127.0.0.1:8000/api/runs/latest?source=dafs"
curl -s -o gtg.png "http://127.0.0.1:8000/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340"
```

FastAPI's interactive API docs are at <http://127.0.0.1:8000/docs>.

### Optional: pre-fetch data

```sh
# GFS: one hour, or the whole slider range (17 files, about 15 MB) plus a manifest
uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"
uv run python -m wogm.gfs fetch --latest --fhrs 0-48:3 --var TMP --level "2 m above ground"

# DAFS: one record (one variable on one flight level), about 1 MB, never the whole 157 MB file
uv run python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340
uv run python -m wogm.dafs fetch --latest --product ifi --fhr 1 --var ICPRB --fl 100
```

Both print the run id (e.g. `2026121018`) on stdout and file paths and sizes on stderr.
The GFS CLI writes `data/gfs/<run>/manifest.json`, which `/api/runs/latest?source=gfs`
prefers while it is younger than 48 h. The DAFS CLI writes no manifest. DAFS `latest` in the
server is the newest cycle that already has GTG **and** IFI f018, so the whole slider comes
from one run. That cycle can be an hour or two older than the one the CLI's `--latest` picks.
NOMADS keeps only about 2 days of DAFS, so older explicit runs return 404.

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

**Google mode is UNVERIFIED**: it has only been code-reviewed, never rendered in a browser
(see `harness/WORKLOG.md`). By design the Google overlay is drawn only up to **zoom 7**
(the highest zoom the server renders). It is hidden when you zoom in further, and a notice on the
page says so. Google's `ImageMapType` cannot upscale a parent tile the way Leaflet's
`maxNativeZoom` does. The NOAA attribution (GFS or DAFS, following the layer) is a custom map control.

## Project layout

| Path | Contents |
|---|---|
| `wogm/` | Python package: `gfs.py` (GFS fetch, idx parsing, manifest, CLI), `dafs.py` (DAFS fetch/open, CLI), `sources.py` (run rules and latest-run discovery per source), `layers.py` (layer registry, legends), `grids.py` (lat/lon and projected samplers, pyproj), `render.py` (tile math, colouring, PNG), `app.py` (FastAPI) |
| `web/` | Front-end: `index.html`, `main.js` (Leaflet or Google), `style.css`, `config.example.js` |
| `tests/` | pytest suite (offline). `fixtures/` has real GFS and DAFS `.idx` excerpts |
| `.github/workflows/ci.yml` | CI: `uv sync --locked`, `ruff check`, `pytest` on Ubuntu and Windows |
| `data/` | Git-ignored cache for GRIB2 records and rendered tiles (created at runtime) |
| `harness/` | Re-activation plan, work log, evaluation (agent hand-off files) |
| `docs/` | Architecture, data sources, legacy notes, development guide, images |
| `legacy/` | Archived 2015 code, not runnable (see [legacy/README.md](legacy/README.md) and [docs/LEGACY.md](docs/LEGACY.md)) |

More docs: [ARCHITECTURE](docs/ARCHITECTURE.md) · [DATA_SOURCES](docs/DATA_SOURCES.md) ·
[LEGACY](docs/LEGACY.md) · [DEVELOPMENT](docs/DEVELOPMENT.md) · [CHANGELOG](CHANGELOG.md)

## License and ownership

All code in this repository, including the 2015 legacy code, is the
repository owner's own work (confirmed 2026-12-09) and may be ported and
reused. The repository is licensed under the [MIT License](LICENSE). Weather data comes from
NOAA/NWS and must be attributed. Basemaps and libraries have their own terms; see
[docs/DATA_SOURCES.md](docs/DATA_SOURCES.md). Third-party libraries vendored in the
legacy front-ends under `legacy/` (jQuery, Knockout, Bootstrap, paper.js and others)
keep their original licences.
