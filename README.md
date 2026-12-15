# weatherongooglemaps (`wogm`)

Open, self-hosted **aviation-hazard map tiles from public NOAA data**. A small Python 3.12
service fetches single GRIB2 records from NOAA (the NOAA/NWS **DAFS** 3 km GTG v4
turbulence and IFI v2 icing grids over CONUS, plus the GFS 0.25° global model),
renders them on demand into standard XYZ PNG tiles, and serves them with a browser
front-end. Live PIREPs, SIGMETs and G-AIRMETs from the NWS Aviation Weather Center
can be overlaid, and the PIREP symbols use the same colours as the tile legends, so
reports and forecast can be compared at a glance. The default basemap is the free
Leaflet + OpenStreetMap; Google Maps is optional. Other sites can embed the tiles through
TileJSON and opt-in CORS ([docs/EMBEDDING.md](docs/EMBEDDING.md)). It is meant for developers,
self-hosters and aviation-weather hobbyists and researchers. It re-activates a 2015
aviation-weather tile system (NCL + G-WAN), archived under [`legacy/`](legacy/README.md)
and described in [docs/LEGACY.md](docs/LEGACY.md).

> **Not for operational use.** This is a hobby/research tile server and is not an
> authoritative source. Do not use it for flight planning or briefing. Data: NOAA/NWS.

> **Public hosting:** since M8a/M8b the server bounds its upstream traffic, downloads, run
> window, disk use and per-client request rates. It still has **no TLS, no auth and no CSP**,
> runs as **one process only**, and the default OpenStreetMap basemap must not carry real
> traffic. CORS is off unless you set `WOGM_CORS_ORIGINS`. Read [Deploying publicly](#deploying-publicly) before exposing it.

![Screenshot: GTG turbulence at FL340 with PIREP symbols coloured like the legend](docs/img/pireps.png)

<details><summary>More screenshots</summary>

![Screenshot: GFS 2 m temperature over an OpenStreetMap basemap](docs/img/screenshot.png)

![Screenshot: DAFS GTG turbulence (EDR) at FL340 over CONUS, binned light/moderate legend](docs/img/turbulence.png)

![Screenshot: the MapLibre embedding example on another origin, GTG FL340 with SIGMET polygons](docs/img/embed-maplibre.png)

</details>

## Status

| Item | State (2026-12-11, commit `d2dcd9b`) |
|---|---|
| Tests | 318 pytest tests collected on Windows (316 on Linux), offline, incl. 1 test that runs the 16 Node unit tests when Node 22+ is installed. Local Windows: 315 passed, 3 skipped (symlink cases need the Windows symlink privilege) |
| Lint | `ruff check` and `ruff format --check` clean |
| GitHub Actions CI | **Verified green** on `ubuntu-latest` (316 passed) and `windows-latest` (318 passed), run 48897927833 on `d2dcd9b`. Linux collects 2 fewer tests (the junction variants are Windows-only) |
| Leaflet mode | Verified interactively in headless Chrome (CDP), also under the default rate limits up to a 4K screen (WORKLOG M8b) |
| Google Maps mode | **UNVERIFIED** (code-reviewed only; no key used in testing) |
| Embedding (M6) | MapLibre, OpenLayers and Leaflet examples verified cross-origin in headless Chrome, with and without CORS (WORKLOG M6) |
| Public hosting | Possible behind a TLS reverse proxy with one worker; see [Deploying publicly](#deploying-publicly) for what is and is not protected |

## Features

| Feature | Status |
|---|---|
| DAFS GTG v4 turbulence (`gtg_edr`, EDR, FL010–FL450, f000–f018 hourly, CONUS) | Working (M4a) |
| GTG east-edge mask: 12 grid cells (36 km) along the eastern boundary drawn transparent to hide an intermittent upstream artefact; `WOGM_GTG_EAST_EDGE_MASK` | Working (M5c) |
| DAFS IFI v2 icing probability (`ifi_prob`, %) and severity (`ifi_sev`, trace–severe), FL010–FL300, f001–f018 hourly, CONUS | Working (M4a) |
| GFS 0.25° 2 m temperature (`t2m`), global, f000–f048 every 3 h | Working |
| On-demand XYZ PNG tiles z0–z7, `?level=FL340` for flight-level layers, disk cache under `data/tiles/` | Working |
| Tiles outside the DAFS domain: 200 with a fully transparent PNG, computed from the known grid constants without downloading anything | Working (M8a) |
| Latest-run discovery (GFS on AWS, DAFS on NOMADS); 404 for runs that do not exist upstream | Working |
| Run window: explicit `run` ids older than the newest 4 GFS / 6 DAFS cycles get 404 before any download | Working (M8a) |
| Single-flight field loads (one slow download no longer blocks tiles of other fields), at most 4 concurrent downloads, NOMADS 60 / AWS 120 requests per minute; over budget → 503 + `Retry-After` | Working (M8a) |
| Disk caps (tiles 2 GiB, GRIB 3 GiB) with a background pruner and `python -m wogm.cache prune\|du` | Working (M8b) |
| Per-client rate limits (tiles, cold field loads, AWC endpoints) → 429 + `Retry-After`; `X-Forwarded-For` only with `WOGM_TRUST_PROXY` | Working (M8b) |
| gzip for text responses ≥ 1000 bytes (never PNG), `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `WOGM_DOCS=0` hides `/docs` | Working (M8b) |
| AWC PIREP/AIREP overlay (last 2 h, CONUS), symbols in the GTG/IFI legend colours, popups, optional ±2000 ft filter around the tile layer's flight level | Working (M5, M5b) |
| PIREP time-window splitting: 2 h fetched as four cached windows, so the AWC 400-report cap applies per window, not to the whole 2 h | Working (M5c). A count above 400 has not yet been observed (only quiet hours tested) |
| US SIGMET, international SIGMET and G-AIRMET overlays (polygons, freezing-level lines), popups | Working (M5) |
| `/api/pireps` and `/api/advisories` GeoJSON endpoints, server-side cache, single-flight per request, upstream guard (20 requests/min), stale copy on AWC errors; PIREP windows fetched concurrently | Working (M5, M5c, M8a) |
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
| TileJSON 3.0.0 per layer/level/hour (`/tilejson/{layer}.json`): absolute tile URL with the resolved run, bounds, `wogm:*` fields | Working (M6) |
| Opt-in CORS (`WOGM_CORS_ORIGINS`; GET/HEAD, no credentials, only `/tiles`, `/tilejson`, `/api`), `WOGM_PUBLIC_URL` for absolute URLs behind a proxy | Working (M6) |
| `Cache-Control` on TileJSON, layer metadata, legends, PIREPs and advisories | Working (M6) |
| Embedding examples `web/examples/` (MapLibre GL JS 6.22.0, OpenLayers 10.11.0, Leaflet 1.9.4; pinned with SRI) | Working (M6); their OSM basemap is for development only |
| M4b GTG-N 15-minute turbulence nowcast layer | Planned (next) |
| M7 open verification of DAFS GTG/IFI (and GTG-N) against PIREPs | Planned |
| M4 GFS flight-level wind and temperature; M7x optional global GFS GTG-style diagnostic | Planned (low priority) |
| M8 scheduled ingest, configurable basemap, `.env.example`, container | Planned |
| TLS, authentication, Content-Security-Policy, multi-worker limits | Not planned in code (use a reverse proxy for TLS; CSP later, with hosting) |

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
requests come from the cache. uvicorn binds to `127.0.0.1` by default; keep it that way
unless you follow [Deploying publicly](#deploying-publicly).

Example pages:

| URL | Shows |
|---|---|
| <http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps> | GTG turbulence at FL340, f001, with PIREPs |
| <http://127.0.0.1:8000/?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet&flfilter=1> | Same, only PIREPs within ±2000 ft of FL340, plus US SIGMETs |
| <http://127.0.0.1:8000/?layer=ifi_sev&level=FL100&fhr=1&overlays=pireps,gairmet> | IFI icing severity at FL100 with PIREPs and G-AIRMETs |
| <http://127.0.0.1:8000/?layer=ifi_prob&level=FL100&fhr=1> | IFI icing probability at FL100 |
| <http://127.0.0.1:8000/?layer=t2m&fhr=24&overlays=isigmet&panel=0> | GFS 2 m temperature f024, international SIGMETs, panel collapsed |
| <http://127.0.0.1:8000/examples/maplibre.html> (also `openlayers.html`, `leaflet.html`) | Embedding examples on the same origin: GTG FL340 f001 from the TileJSON, US SIGMET polygons, legend |

### Embed in another site

```sh
WOGM_CORS_ORIGINS=http://127.0.0.1:8002 uv run uvicorn wogm.app:app --port 8000   # API, CORS for :8002
uv run python -m http.server 8002 --bind 127.0.0.1 -d web/examples                # the pages, other origin
```

Open `http://127.0.0.1:8002/maplibre.html?api=http://127.0.0.1:8000` (optional
`&layer=ifi_prob&level=FL100&fhr=3`). MapLibre needs CORS even for the tiles; Leaflet and
OpenLayers show tiles without it but cannot read the TileJSON, GeoJSON or legend. Full guide:
[docs/EMBEDDING.md](docs/EMBEDDING.md).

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
curl -s "http://127.0.0.1:8000/tilejson/gtg_edr.json?level=FL340&fhr=1"
curl -s "http://127.0.0.1:8000/api/pireps?bbox=20,-130,55,-60&age=2&fl=FL340"
curl -s "http://127.0.0.1:8000/api/advisories?type=isigmet"
```

| Endpoint | Parameters | Returns |
|---|---|---|
| `GET /api/layers` | — | Layer metadata (levels, fhrs, legend, `alpha`, `edge_mask`, attribution) |
| `GET /api/layers/{name}/legend` | — | Legend stops |
| `GET /api/runs/latest` | `source=gfs\|dafs` | Latest run id and forecast hours |
| `GET /tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png` | `level=FLnnn`; `run` = `latest` or `YYYYMMDDHH` | 256×256 PNG |
| `GET /tilejson/{layer}.json` | `level` (default: layer default), `fhr` (default: the layer's first hour), `run` (default `latest`) | TileJSON 3.0.0 with one absolute tile URL for the resolved run; see [docs/EMBEDDING.md](docs/EMBEDDING.md) |
| `GET /api/pireps` | `bbox=minLat,minLon,maxLat,maxLon` (default `20,-130,55,-60`, rounded outward to whole degrees); `age=1..6` hours (default 2); `fl=FL340` (optional ±2000 ft filter) | GeoJSON points + `metadata` (`count`, `window`, `windows[]`, `truncated`, `incomplete`, `stale`, …) |
| `GET /api/advisories` | `type=sigmet\|isigmet\|gairmet` (default `sigmet`) | GeoJSON polygons/lines + `metadata` |

Embedding from another origin (TileJSON fields, CORS, `WOGM_PUBLIC_URL`, `Cache-Control`, the
three example pages under `/examples/`): [docs/EMBEDDING.md](docs/EMBEDDING.md).

FastAPI's interactive API docs are at <http://127.0.0.1:8000/docs> (also `/redoc`,
`/openapi.json`; all three answer 404 with `WOGM_DOCS=0`).

#### Status codes

| Code | Meaning | Typical causes | `Retry-After` |
|---|---|---|---|
| 400 | Your request is malformed | Unknown layer in a tile URL; malformed `Host` header on `/tilejson` (only without `WOGM_PUBLIC_URL`); `run` not `latest`/`YYYYMMDDHH` or not on the source's cycle (GFS every 6 h); `?level=` on a surface layer; bad `bbox`, `fl`, `age` (outside 1–6) or advisory `type` | – |
| 404 | It does not exist here | Unknown layer in a TileJSON URL; `z > 7` or `x`/`y` out of range; `fhr` or level not offered by the layer; **run outside the served window** (`run … outside the served window (4 newest GFS 0.25° runs: …)`); run missing upstream; unknown legend/source; `/docs` etc. with `WOGM_DOCS=0` | – |
| 422 | FastAPI validation | Non-integer path or query values (e.g. `age=1.5`, `fhr=a`) | – |
| 429 | **You** sent too many requests | One of your per-client buckets (tiles and TileJSON, cold field loads, AWC endpoints) is empty. Nothing was sent upstream | yes, seconds until enough tokens are back |
| 502 | Upstream failed | A GRIB download or decode failed; AWC failed and no cached copy exists | – |
| 503 | **The server** is busy or cannot reach upstream | NOMADS/AWS request budget exhausted or no download slot free within 15 s; the AWC guard (20/min) exhausted without a cached copy; latest run unknown and nothing cached | yes for budget/slot exhaustion; **no** for the AWC guard and the "latest run unknown" case |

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
prefers while the run is younger than 48 h. **Caveat:** such a manifest pins GFS "latest" to
that run, and the run window is counted back from it, so newer upstream GFS runs answer 404
("outside the served window") until the manifest ages out. Delete
`data/gfs/<run>/manifest.json` to go back to upstream discovery.

DAFS `latest` in the server is the newest cycle that already has GTG **and** IFI f018, so it
can be an hour or two older than the CLI's `--latest` (a CLI run newer than the server's
`latest` is outside the served window until the server catches up). The server serves only
the newest 6 DAFS cycles; NOMADS itself keeps about 2 days. The CLIs count against the same
kind of NOMADS/AWS budgets, but per process.

### Configuration

Server: environment variables, read **once at startup** (restart to change them). No `.env`
file is read (`.env.example` is planned in M8); set them in your shell or service manager.
Empty or unset → default. A value that is not an integer, or out of bounds, stops the server
at import with a `ValueError` naming the variable. Source: `wogm/config.py`, except
`WOGM_DATA_DIR` (`wogm/gfs.py`).

| Variable | Default | Bounds | Meaning |
|---|---|---|---|
| `WOGM_DATA_DIR` | `<repo>/data` | any path (not validated) | Root of the GRIB and tile caches (`gfs/`, `dafs/`, `tiles/`) |
| `WOGM_KEEP_RUNS_GFS` | `4` | 1–200 | Served run window: newest N GFS cycles (6-hourly, so 24 h). Older explicit runs → 404 |
| `WOGM_KEEP_RUNS_DAFS` | `6` | 1–200 | Same for DAFS (hourly, so 6 h) |
| `WOGM_KEEP_RUNS_GTGN` | `8` | 1–200 | Same for GTG-N. **No effect yet**: the GTG-N source arrives with M4b |
| `WOGM_NOMADS_PER_MIN` | `60` | 1–10 000 | Process-wide budget of HTTP requests to `*.ncep.noaa.gov` per sliding minute (NOMADS allows 120/IP) |
| `WOGM_AWS_PER_MIN` | `120` | 1–10 000 | Same for `*.amazonaws.com` (GFS) |
| `WOGM_MAX_CONCURRENT_DOWNLOADS` | `4` | 1–64 | Field loads (download + decode) running at once; a request waits up to 15 s for a slot, then 503 |
| `WOGM_GTG_EAST_EDGE_MASK` | `12` | 0–200 | GTG east-edge mask width in grid cells (0 = off) |
| `WOGM_TILE_CACHE_MB` | `2048` | 1–10 000 000 | Cap of `data/tiles` in MiB (allocated size) |
| `WOGM_GRIB_CACHE_MB` | `3072` | 1–10 000 000 | Cap of `data/gfs` + `data/dafs` together, in MiB |
| `WOGM_TILE_RATE_PER_MIN` | `1200` | 1–1 000 000 | Per client: refill rate of the tile bucket (every `/tiles` and `/tilejson` request, cached or not, valid or not) |
| `WOGM_TILE_BURST` | `600` | 1–1 000 000 | Per client: tile bucket size (requests that may arrive at once) |
| `WOGM_COLD_TILE_PER_MIN` | `30` | 1–1 000 000 | Per client: field loads per minute (charged only to the request that actually loads a field; burst = same value) |
| `WOGM_API_RATE_PER_MIN` | `30` | 1–1 000 000 | Per client: `/api/pireps` + `/api/advisories` per minute (burst = same value) |
| `WOGM_TRUST_PROXY` | `0` | 0–5 | Number of trusted reverse proxies. `0`: limit by the TCP peer address, ignore `X-Forwarded-For`. `N ≥ 1`: use the N-th `X-Forwarded-For` entry **from the right** (the address the outermost trusted proxy saw); fewer entries or a non-IP entry → TCP peer |
| `WOGM_DOCS` | `1` | `1/true/yes/on` or `0/false/no/off` | Serve `/docs`, `/redoc`, `/openapi.json`; `0` → 404 |
| `WOGM_CORS_ORIGINS` | empty (CORS off) | comma list of `http(s)://host[:port]` origins, or `*` alone | Opt-in CORS (M6) for GET/HEAD on `/tiles/`, `/tilejson/`, `/api/` only; never with credentials; exposes `X-WOGM-Run`, `Retry-After`. Paths, queries, user info, wildcards in host names and `*` mixed with origins are refused at startup |
| `WOGM_PUBLIC_URL` | empty | `http(s)://host[:port][/prefix]` | Base of the absolute URLs in `/tilejson/{layer}.json` (M6). Set it behind a reverse proxy: the request `Host` header is then never used. Unset: scheme + validated `Host` header (400 if malformed). Details: [docs/EMBEDDING.md](docs/EMBEDDING.md#wogm_public_url) |

The tile defaults (burst 600, 1200/min) were raised by user decision from the planned 120/600,
which produced 429s on a 4K page load, fast zoom/pan and hour-by-hour slider stepping
(WORKLOG M8b). Fixed values that are not env vars: download-slot wait 15 s, pruning every
600 s or 500 new files, at most 10 000 tracked clients.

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

## Disk cache

```sh
uv run python -m wogm.cache du       # size of the tile and GRIB caches vs their caps
uv run python -m wogm.cache prune    # prune both caches now (the server also does this itself)
```

Both honour `WOGM_DATA_DIR`, `WOGM_TILE_CACHE_MB` and `WOGM_GRIB_CACHE_MB`. The server prunes
in a background thread at startup, then every 10 min or after 500 new cache files. A cache
can exceed its cap between passes. When it is above 90 % of the cap, pruning deletes, until
it is at or below 90 %:

1. files of runs **outside the served window** (and tile dirs of old layer variants such as the
   pre-mask `data/tiles/gtg_edr/`), oldest first;
2. then the oldest remaining files by modification time (`manifest.json` is kept here).

Under 90 % nothing is deleted, not even out-of-window runs (they are no longer served anyway).
Safety: only regular files inside the data dir are deleted (every path is resolved and
checked); symlinks and Windows junctions are never followed or deleted, and a cache root that
is a link is skipped; `*.part` files younger than 1 h are kept; locked files are skipped.
Other directories under the data dir are never touched. Details:
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#disk-caches-and-pruning).

## Deploying publicly

**What is protected now (M8a/M8b)**

| Risk | Protection |
|---|---|
| Downloading arbitrary historic runs (the AWS GFS archive spans years) | Run window: explicit runs outside the newest 4 GFS / 6 DAFS cycles → 404 before any download |
| Out-of-domain DAFS tiles triggering downloads | Transparent tile computed from grid constants, no download, not cached |
| Hammering NOAA | Process-wide budgets (NOMADS 60/min, AWS 120/min, AWC 20/min), 4 concurrent downloads, single-flight loads; over budget → 503 + `Retry-After` |
| One slow download stalling everything | Per-field locks; warm fields render while another downloads |
| Filling the disk | Tile cap 2 GiB, GRIB cap 3 GiB, background pruner |
| One client exhausting shared budgets | Per-client buckets: tiles 600 burst / 1200 per min, field loads 30/min, AWC endpoints 30/min → 429 + `Retry-After` |
| Content sniffing, referrer leaks | `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin` on every response |
| Payload size | gzip for responses ≥ 1000 bytes (JSON, JS, CSS, HTML), never PNG |
| Other sites reading the API from JavaScript (M6) | CORS off by default; with `WOGM_CORS_ORIGINS` only the listed origins, GET/HEAD, no credentials, only `/tiles`, `/tilejson`, `/api` |
| Spoofed `Host` headers ending up in TileJSON URLs (M6) | `WOGM_PUBLIC_URL` fixes the base; without it the `Host` header is validated (400 if malformed) |

**What is NOT protected**

- **No TLS.** uvicorn serves plain HTTP; terminate TLS in a reverse proxy.
- **No authentication.** Every endpoint is public.
- **Single process only.** Budgets, buckets, download slots, field cache and the pruner live in
  one process. With `--workers N` each worker has its own (N × the budgets, N pruners). Run
  **one** uvicorn worker.
- **No Content-Security-Policy yet** (the unpkg/Google scripts need one written with the hosting setup).
- **Not rate-limited per client:** `/api/layers`, legends, `/api/runs/latest`, `/config.js`,
  `/docs`, `/redoc`, `/openapi.json`, static files (`/`, `/examples/*`, `/img/*`, JS/CSS) and CORS
  preflights (`OPTIONS`, answered by the middleware). `/api/runs/latest` discovery is still
  covered by the upstream budgets and a 10 min cache. `/tilejson` **is** limited (tile bucket).
  Each IP address is its own bucket, so a client with many addresses (e.g. an IPv6 prefix) gets many buckets.
- **Hot-linking.** Plain `<img>` tiles (Leaflet, OpenLayers, Google) can be embedded by any
  site whatever `WOGM_CORS_ORIGINS` says; CORS only controls JavaScript reads (TileJSON,
  GeoJSON, MapLibre's WebGL tiles). The per-client limits still apply.
- **Basemap.** The default `tile.openstreetmap.org` basemap is not allowed for heavy or
  production use under the [OSM tile usage policy](https://operations.osmfoundation.org/policies/tiles/).
  A configurable basemap is planned (M8); until then real traffic needs a code change in
  `web/main.js` or Google mode, which is **UNVERIFIED**.
- **Not for operational use**, whatever the hosting.

**Recommended setup**

One uvicorn worker on `127.0.0.1`, behind a TLS-terminating reverse proxy on the same host:

```sh
export WOGM_TRUST_PROXY=1             # one proxy in front: use the X-Forwarded-For entry it added
export WOGM_DOCS=0                    # hide /docs, /redoc, /openapi.json
export WOGM_DATA_DIR=/var/lib/wogm    # persistent, writable by the service user (placeholder path)
export WOGM_PUBLIC_URL=https://tiles.example.org    # base of TileJSON URLs (placeholder host)
# export WOGM_CORS_ORIGINS=https://maps.example.org # only if other sites embed via JavaScript
uv run uvicorn wogm.app:app --host 127.0.0.1 --port 8000 --workers 1
```

- Only set `WOGM_TRUST_PROXY` when the app port is reachable **only** by the proxy. Otherwise a
  client can send its own `X-Forwarded-For` and pick any bucket.
- Without `WOGM_TRUST_PROXY` and with the proxy on another host, every client shares the proxy's bucket.
- uvicorn itself (0.56) already rewrites the client address from `X-Forwarded-For` for peers in
  `--forwarded-allow-ips` (default `127.0.0.1,::1`), so behind a local proxy the per-client
  limits key on the real client either way. This was read from the uvicorn source, not tested here.
- **Set `WOGM_PUBLIC_URL`.** The same uvicorn default trusts `X-Forwarded-Proto` from a local
  proxy but ignores `X-Forwarded-Host`, so without it TileJSON URLs take their scheme from the
  proxy and their host from whatever `Host` header the proxy forwards; a remote proxy's
  `X-Forwarded-Proto` is not trusted at all (`http://` URLs on an HTTPS site). Checked locally:
  `X-Forwarded-Proto: https` from 127.0.0.1 changes the scheme, `X-Forwarded-Host` does nothing.

Proxy examples (**examples only, not tested here**; `tiles.example.org` is a placeholder):

```caddy
# Caddyfile: automatic HTTPS, sets X-Forwarded-For
tiles.example.org {
    reverse_proxy 127.0.0.1:8000
}
```

```nginx
server {
    listen 443 ssl;
    server_name tiles.example.org;
    # ssl_certificate / ssl_certificate_key ...
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

## Project layout

| Path | Contents |
|---|---|
| `wogm/` | Python package: `gfs.py` (GFS fetch, idx, manifest, CLI), `dafs.py` (DAFS fetch/open, CLI), `awc.py` (AWC Data API client, PIREP windows, GeoJSON normalisers), `sources.py` (run rules, latest-run discovery), `layers.py` (layer registry, legends, edge mask), `grids.py` (lat/lon and projected samplers, pyproj), `render.py` (tile math, colouring, PNG), `config.py` (`WOGM_*` settings), `limits.py` (single-flight locks, upstream budgets, download slots, per-client buckets), `cache.py` (disk-cache pruning, CLI), `app.py` (FastAPI, middleware) |
| `web/` | Front-end ES modules: `index.html`, `main.js` (Leaflet or Google adapters, controls), `overlays.js` (AWC overlays, symbols, popups), `util.js` (pure helpers: valid time, panel, opacity, debounce), `style.css`, `img/` (PIREP SVG icons), `config.example.js` |
| `web/examples/` | Embedding examples (M6): `maplibre.html`, `openlayers.html`, `leaflet.html` and the shared `common.js`; served at `/examples/` and copyable to any origin |
| `tests/` | pytest suite (offline); `fixtures/` (GFS/DAFS `.idx` excerpts, recorded AWC JSON); `web/*.test.mjs` (Node built-in test runner) |
| `.github/workflows/ci.yml` | CI: `uv sync --locked`, `ruff check`, `pytest` (incl. Node tests) on Ubuntu and Windows |
| `.gitattributes` | LF line endings in the repo and every checkout; binaries marked |
| `data/` | Git-ignored cache for GRIB2 records and rendered tiles (created at runtime) |
| `harness/` | Re-activation plan, work log, evaluation (agent hand-off files) |
| `docs/` | Architecture, data sources, legacy notes, development guide, images |
| `genImgOnTile/` | Git submodule: [generate-image4google-maps-on-tile](https://github.com/huangwei0123/generate-image4google-maps-on-tile), the former `legacy/gfs/` (NCL GFS tile generation, GTG, PIREP scripts) under active development; run `git submodule update --init` after cloning |
| `legacy/` | Archived 2015 code, not runnable (see [legacy/README.md](legacy/README.md) and [docs/LEGACY.md](docs/LEGACY.md)) |

More docs: [ARCHITECTURE](docs/ARCHITECTURE.md) · [EMBEDDING](docs/EMBEDDING.md) · [DATA_SOURCES](docs/DATA_SOURCES.md) ·
[LEGACY](docs/LEGACY.md) · [DEVELOPMENT](docs/DEVELOPMENT.md) · [CHANGELOG](CHANGELOG.md)

## License and ownership

All code in this repository, including the 2015 legacy code, is the
repository owner's own work (confirmed 2026-12-09) and may be ported and
reused. The repository is licensed under the [MIT License](LICENSE). Weather data and
reports come from NOAA/NWS and must be attributed. Basemaps and libraries have their own
terms; see [docs/DATA_SOURCES.md](docs/DATA_SOURCES.md). Third-party libraries vendored in
the legacy front-ends under `legacy/` (jQuery, Knockout, Bootstrap, paper.js and others)
keep their original licences.
