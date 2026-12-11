# weatherongooglemaps (`wogm`)

Open, self-hosted **aviation-hazard map tiles from public NOAA data**. A small Python 3.12
service fetches single GRIB2 records from NOAA (the NOAA/NWS **DAFS** 3 km GTG v4
turbulence and IFI v2 icing grids over CONUS, plus the GFS 0.25° global model),
renders them on demand into standard XYZ PNG tiles, and serves them with a browser
front-end. Live PIREPs, SIGMETs and G-AIRMETs from the NWS Aviation Weather Center
can be overlaid, and the PIREP symbols use the same colours as the tile legends, so
reports and forecast can be compared at a glance. The default basemap is the free
Leaflet + OpenStreetMap; Google Maps is optional. It is meant for developers,
self-hosters and aviation-weather hobbyists and researchers. It re-activates a 2015
aviation-weather tile system (NCL + G-WAN), archived under [`legacy/`](legacy/README.md)
and described in [docs/LEGACY.md](docs/LEGACY.md).

> **Not for operational use.** This is a hobby/research tile server and is not an
> authoritative source. Do not use it for flight planning or briefing. Data: NOAA/NWS.

> **Do not expose this server to the internet yet.** Public hosting is intended, but the
> hardening milestones (M8a: single-flight downloads, bounded run window, domain check;
> M8b: disk-cache cap, per-client rate limits) are **not done**. Today any client can make
> the server download arbitrary historic GFS runs, fill the disk with tiles, and stall all
> tile rendering behind one global download lock. Bind to `127.0.0.1` (the uvicorn default)
> and use it locally only.

![Screenshot: GTG turbulence at FL340 with PIREP symbols coloured like the legend](docs/img/pireps.png)

<details><summary>More screenshots</summary>

![Screenshot: GFS 2 m temperature over an OpenStreetMap basemap](docs/img/screenshot.png)

![Screenshot: DAFS GTG turbulence (EDR) at FL340 over CONUS, binned light/moderate legend](docs/img/turbulence.png)

</details>

## Status

| Item | State (2026-12-11, commit `157e9a1`) |
|---|---|
| Tests | 186 pytest tests (offline) + 8 Node unit tests (run by pytest when Node 22+ is installed) |
| Lint | `ruff check` and `ruff format --check` clean |
| GitHub Actions CI | **Verified green** on `ubuntu-latest` and `windows-latest` (run 48817014940: 186 passed on each, ruff clean) |
| Leaflet mode | Verified interactively in headless Chrome (CDP) |
| Google Maps mode | **UNVERIFIED** (code-reviewed only; no key used in testing) |
| Public hosting | **Not safe yet** (see the warning above; M8a/M8b pending) |

## Features

| Feature | Status |
|---|---|
| DAFS GTG v4 turbulence (`gtg_edr`, EDR, FL010–FL450, f000–f018 hourly, CONUS) | Working (M4a) |
| GTG east-edge mask: 12 grid cells (36 km) along the eastern boundary drawn transparent to hide an intermittent upstream artefact; `WOGM_GTG_EAST_EDGE_MASK` | Working (M5c) |
| DAFS IFI v2 icing probability (`ifi_prob`, %) and severity (`ifi_sev`, trace–severe), FL010–FL300, f001–f018 hourly, CONUS | Working (M4a) |
| GFS 0.25° 2 m temperature (`t2m`), global, f000–f048 every 3 h | Working |
| On-demand XYZ PNG tiles z0–z7, `?level=FL340` for flight-level layers, disk cache under `data/tiles/` | Working |
| Tiles outside the DAFS domain: 200 with a fully transparent PNG | Working (the field is still downloaded once; short-cut planned in M8a) |
| Latest-run discovery (GFS on AWS, DAFS on NOMADS); 404 for runs that do not exist upstream | Working |
| AWC PIREP/AIREP overlay (last 2 h, CONUS), symbols in the GTG/IFI legend colours, popups, optional ±2000 ft filter around the tile layer's flight level | Working (M5, M5b) |
| PIREP time-window splitting: 2 h fetched as four cached windows, so the AWC 400-report cap applies per window, not to the whole 2 h | Working (M5c). A count above 400 has not yet been observed (only quiet hours tested) |
| US SIGMET, international SIGMET and G-AIRMET overlays (polygons, freezing-level lines), popups | Working (M5) |
| `/api/pireps` and `/api/advisories` GeoJSON endpoints, server-side cache, upstream guard (20 requests/min), stale copy on AWC errors | Working (M5, M5c) |
| Panel: layer, level, forecast slider, "Run … · Valid …" label, opacity, legend, overlay toggles, symbol key, "Not for operational use" footer | Working |
| Collapsible panel (`panel=0\|1`, remembered in `localStorage`; collapsed by default below 600 px width) | Working (M5b) |
| Layer switch keeps the **valid time** (nearest forecast hour of the new layer), the level when offered, and resets opacity to the layer default unless pinned | Working (M5b) |
| Debounced forecast slider (tile URL updates on release or after 250 ms idle; drag f001→f013 downloads 2 fields) and arrow keys | Working (M5b) |
| URL parameters (see below) | Working |
| Free basemap: Leaflet 1.9.4 + OpenStreetMap (default) | Working |
| Google Maps basemap (`MAP_PROVIDER: "google"` + your own key), incl. overlays | Implemented, **UNVERIFIED**. Tile overlay limited to z0–z7; G-AIRMETs not dashed (Google `Data` has no dashes) |
| CLIs to pre-fetch records: `python -m wogm.gfs fetch`, `python -m wogm.dafs fetch` | Working |
| Legacy code archived in `legacy/`, MIT licence, `.gitattributes` (LF line endings) | Done |
| Alaska IFI layer, GTG components (CAT/MWT/CIT), column-max EDR | Not done (M4a stretch; ingest code for AK and column max exists, no layer) |
| M8a/M8b hardening: single-flight downloads, run window, domain short-cut, cache cap, per-client limits, gzip | Planned (next) |
| M6 embeddable tile API: opt-in CORS, TileJSON, MapLibre/OpenLayers examples | Planned |
| M4b GTG-N 15-minute turbulence nowcast layer | Planned |
| M7 open verification of DAFS GTG/IFI (and GTG-N) against PIREPs | Planned |
| M4 GFS flight-level wind and temperature; M7x optional global GFS GTG-style diagnostic | Planned (low priority) |
| M8 scheduled ingest, configurable basemap, container | Planned |

## Quick start

### Prerequisites

- [uv](https://docs.astral.sh/uv/). It installs Python 3.12 for you (pinned in `.python-version`).
- Windows, Linux or macOS. ecCodes comes as a wheel: bundled in `eccodes` on Windows,
  from `eccodeslib` (installed automatically by `uv sync`) on Linux x86_64/aarch64 and macOS.
  No system ecCodes is needed.
- Internet access to `noaa-gfs-bdp-pds.s3.amazonaws.com` (GFS), `nomads.ncep.noaa.gov`
  (DAFS; GFS fallback) and `aviationweather.gov` (overlays).
- A modern browser. No API key is needed for the default Leaflet map.
- Optional: Node.js 22+ to run the front-end unit tests.

### Install and run

```sh
uv sync
uv run uvicorn wogm.app:app --port 8000
```

Open <http://127.0.0.1:8000/>. Each layer's first tile downloads one GRIB2 record
(GFS 2 m temperature about 0.9 MB, DAFS one level about 1 MB) into `data/`. Later
requests come from the cache. Keep the default host `127.0.0.1` (see the warning above).

Example pages:

| URL | Shows |
|---|---|
| <http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps> | GTG turbulence at FL340, f001, with PIREPs |
| <http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet&flfilter=1> | Same, only PIREPs within ±2000 ft of FL340, plus US SIGMETs |
| <http://127.0.0.1:8000/?layer=ifi_sev&level=FL100&fhr=1&overlays=pireps,gairmet> | IFI icing severity at FL100 with PIREPs and G-AIRMETs |
| <http://127.0.0.1:8000/?layer=ifi_prob&level=FL100&fhr=1> | IFI icing probability at FL100 |
| <http://127.0.0.1:8000/?layer=t2m&fhr=24&overlays=isigmet&panel=0> | GFS 2 m temperature f024, international SIGMETs, panel collapsed |

### URL parameters

| Parameter | Values | Effect |
|---|---|---|
| `layer` | `gtg_edr`, `ifi_prob`, `ifi_sev`, `t2m` | Tile layer. Unknown → first layer, with a notice |
| `level` | `FL010` … (per layer) | Flight level. Not offered → the layer's default (`FL340` GTG, `FL100` IFI) |
| `fhr` | forecast hour | Not offered → nearest hour, with a notice |
| `overlays` | comma list of `pireps`, `sigmet`, `isigmet`, `gairmet` | Overlays switched on |
| `flfilter` | `1` | Only PIREPs within ±2000 ft of the tile layer's level. Written to the URL only while it applies (dropped on layers without levels) |
| `panel` | `0` / `1` | Collapsed / expanded panel. Overrides the stored choice and the narrow-screen default |
| `opacity` | `0`–`100` (percent) | Pins the tile opacity across layer switches. Moving the opacity slider also pins it and writes this parameter |

The URL is kept in sync as you change the controls. Unless a form control has focus,
Left/Right arrow (and PageDown/PageUp) step the forecast hour.

### PIREP symbol key

| Symbol | Meaning | Colour = legend bin |
|---|---|---|
| 1 / 2 / 3 carets, 3 carets + bar | turbulence light / moderate / severe / extreme | `gtg_edr`: `#7cc8f0`, `#f2d024`, `#f07818`, `#c01c6c` |
| cup, cup + 1 / 2 / 3 bars | icing trace / light / moderate / severe | `ifi_sev`: `#c7e3f7`, `#7fb3e8`, `#2f6fd6`, `#6a1fb0` |
| grey dot | report without turbulence or icing (or NEG) | — |

Icons are 16 px, hollow, with a dark outline. Ranges such as `LGT-MOD` are drawn with the
upper category; a report with both hazards shows the more severe one (tie → turbulence).
The raw text is in the popup. SIGMETs are solid outlines, G-AIRMETs dashed, freezing-level
lines faint; colours follow the hazard (turbulence orange, icing blue, convection red …).

### HTTP API

```sh
curl -s http://127.0.0.1:8000/api/layers
curl -s "http://127.0.0.1:8000/api/runs/latest?source=dafs"
curl -s -o gtg.png "http://127.0.0.1:8000/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340"
curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2&fl=FL340"
curl -s "http://127.0.0.1:8000/api/advisories?type=isigmet"
```

| Endpoint | Parameters | Returns |
|---|---|---|
| `GET /api/layers` | — | Layer metadata (levels, fhrs, legend, `alpha`, `edge_mask`, attribution) |
| `GET /api/layers/{name}/legend` | — | Legend stops |
| `GET /api/runs/latest` | `source=gfs\|dafs` | Latest run id and forecast hours |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` | `level=FLnnn`; `run` = `latest` or `YYYYMMDDHH` | 256×256 PNG |
| `GET /api/pireps` | `bbox=minLat,minLon,maxLat,maxLon` (default `20,-130,55,-60`, rounded outward to whole degrees); `age=1..6` hours (default 2); `fl=FL340` (optional ±2000 ft filter) | GeoJSON points + `metadata` (`count`, `window`, `windows[]`, `truncated`, `incomplete`, `stale`, …) |
| `GET /api/advisories` | `type=sigmet\|isigmet\|gairmet` (default `sigmet`) | GeoJSON polygons/lines + `metadata` |

Errors: 400 for bad parameters, 502 when AWC fails and nothing is cached, 503 when the
server's own AWC request budget is exhausted. Details in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#http-api). FastAPI's interactive API docs are at
<http://127.0.0.1:8000/docs>.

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
prefers while it is younger than 48 h. DAFS `latest` in the server is the newest cycle that
already has GTG **and** IFI f018, so it can be an hour or two older than the CLI's `--latest`.
NOMADS keeps only about 2 days of DAFS, so older explicit runs return 404.

### Configuration

Server: environment variables (no `.env` file is read).

| Variable | Default | Effect |
|---|---|---|
| `WOGM_DATA_DIR` | `<repo>/data` | Root of the GRIB and tile caches |
| `WOGM_GTG_EAST_EDGE_MASK` | `12` | GTG east-edge mask width in grid cells, `0` (off) to `200` |

Browser (optional, Google Maps): the git-ignored `web/config.local.js`.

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

If `web/config.local.js` is missing, the server returns a stub at `/config.js` and the page
uses Leaflet + OpenStreetMap. All settings: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#configuration).

### Getting a Google Maps key (only for `MAP_PROVIDER: "google"`)

1. In the Google Cloud Console, create a project and attach a billing account.
2. Enable **Maps JavaScript API**.
3. Under *APIs & Services → Credentials*, create an API key.
4. Restrict it to **HTTP referrers** `http://127.0.0.1:8000/*` (and your own host)
   and to the **Maps JavaScript API** only.
5. Put it in `web/config.local.js`. Never commit it. `googlemap.key`, `.env` and
   `web/config.local.js` are all in `.gitignore`. The key is browser-public by design
   (the file is served at `/config.js`), so the referrer restriction is what protects it.

**Google mode is UNVERIFIED**: it has only been code-reviewed, never rendered in a browser.
The Google tile overlay is drawn only up to **zoom 7** and hidden above (with a notice), because
`ImageMapType` cannot upscale a parent tile like Leaflet's `maxNativeZoom`. AWC overlays use
`google.maps.Data` with an `InfoWindow`. Attribution is a custom map control.

## Project layout

| Path | Contents |
|---|---|
| `wogm/` | Python package: `gfs.py` (GFS fetch, idx, manifest, CLI), `dafs.py` (DAFS fetch/open, CLI), `awc.py` (AWC Data API client, PIREP windows, GeoJSON normalisers), `sources.py` (run rules, latest-run discovery), `layers.py` (layer registry, legends, edge mask), `grids.py` (lat/lon and projected samplers, pyproj), `render.py` (tile math, colouring, PNG), `app.py` (FastAPI) |
| `web/` | Front-end ES modules: `index.html`, `main.js` (Leaflet or Google adapters, controls), `overlays.js` (AWC overlays, symbols, popups), `util.js` (pure helpers: valid time, panel, opacity, debounce), `style.css`, `img/` (PIREP SVG icons), `config.example.js` |
| `tests/` | pytest suite (offline); `fixtures/` (GFS/DAFS `.idx` excerpts, recorded AWC JSON); `web/*.test.mjs` (Node built-in test runner) |
| `.github/workflows/ci.yml` | CI: `uv sync --locked`, `ruff check`, `pytest` (incl. Node tests) on Ubuntu and Windows |
| `.gitattributes` | LF line endings in the repo and every checkout; binaries marked |
| `data/` | Git-ignored cache for GRIB2 records and rendered tiles (created at runtime) |
| `harness/` | Re-activation plan, work log, evaluation (agent hand-off files) |
| `docs/` | Architecture, data sources, legacy notes, development guide, images |
| `legacy/` | Archived 2015 code, not runnable (see [legacy/README.md](legacy/README.md) and [docs/LEGACY.md](docs/LEGACY.md)) |

More docs: [ARCHITECTURE](docs/ARCHITECTURE.md) · [DATA_SOURCES](docs/DATA_SOURCES.md) ·
[LEGACY](docs/LEGACY.md) · [DEVELOPMENT](docs/DEVELOPMENT.md) · [CHANGELOG](CHANGELOG.md)

## License and ownership

All code in this repository, including the 2015 legacy code, is the
repository owner's own work (confirmed 2026-12-09) and may be ported and
reused. The repository is licensed under the [MIT License](LICENSE). Weather data and
reports come from NOAA/NWS and must be attributed. Basemaps and libraries have their own
terms; see [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md). Third-party libraries vendored in
the legacy front-ends under `legacy/` (jQuery, Knockout, Bootstrap, paper.js and others)
keep their original licences.
