# Embedding wogm tiles (M6)

How to use a running `wogm` server as a tile source in your own MapLibre GL JS, OpenLayers or
Leaflet page on **another origin**. State as of M6 (commit `d2dcd9b`, 2026-12-11).

> **Not for operational use.** Keep the "Not for operational use" notice and the NOAA
> attribution visible on any page that shows these tiles.

![MapLibre example: GTG turbulence at FL340 with three SIGMET polygons, served cross-origin](img/embed-maplibre.png)

## What you get

| Piece | URL | Needs CORS when cross-origin? |
|---|---|---|
| TileJSON 3.0.0 per layer/level/hour | `/tilejson/{layer}.json?level=&fhr=&run=` | yes (read with `fetch`) |
| XYZ PNG tiles | `/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png?level=FLnnn` | MapLibre: **yes**. Leaflet / OpenLayers: no |
| Legend stops | `/api/layers/{name}/legend` | yes |
| SIGMET / G-AIRMET GeoJSON | `/api/advisories?type=sigmet\|isigmet\|gairmet` | yes |
| PIREP GeoJSON | `/api/pireps?bbox=&age=&fl=` | yes |

URL parameters, status codes and the full route list: README, [HTTP API](../README.md#http-api).

## TileJSON

```sh
curl -s "http://127.0.0.1:8000/tilejson/gtg_edr.json?level=FL340&fhr=1"
```

```json
{"tilejson":"3.0.0","name":"Turbulence (GTG, EDR) at FL340, +1 h",
 "description":"Turbulence (GTG, EDR) at FL340 (m^(2/3) s^-1), NOAA DAFS run 2026121122 +1 h, valid 2026-12-11T23:00Z. Not for operational use.",
 "attribution":"NOAA/NWS DAFS (GTG v4, IFI v2) via wogm. Not for operational use.",
 "tiles":["http://127.0.0.1:8000/tiles/gtg_edr/2026121122/1/{z}/{x}/{y}.png?level=FL340"],
 "minzoom":0,"maxzoom":7,"bounds":[-134.0955,21.1381,-60.9171,52.6157],
 "scheme":"xyz","format":"png",
 "wogm:layer":"gtg_edr","wogm:run":"2026121122","wogm:fhr":1,"wogm:level":"FL340",
 "wogm:valid":"2026-12-11T23:00Z","wogm:units":"m^(2/3) s^-1",
 "wogm:legend":"http://127.0.0.1:8000/api/layers/gtg_edr/legend",
 "center":[-97.5063,36.8769,3]}
```

### Query parameters

| Parameter | Default | Notes |
|---|---|---|
| `level` | the layer's `default_level` (`FL340` GTG, `FL100` IFI) | Case-insensitive. Not allowed on `t2m` (400) |
| `fhr` | the layer's **first** forecast hour: `gtg_edr` 0, `ifi_*` 1, `t2m` 0 | Must be in the layer's `fhrs` (`/api/layers`) |
| `run` | `latest` | Or `YYYYMMDDHH` inside the served run window (newest 4 GFS / 6 DAFS cycles) |

### Fields

| Field | Value |
|---|---|
| `tilejson` | `"3.0.0"` |
| `name`, `description` | Layer title, level, `+fhr h`; description adds units, source, run, valid time and "Not for operational use." |
| `attribution` | `<layer attribution> via wogm. Not for operational use.` (plain text; escape it before handing it to a library that renders HTML) |
| `tiles` | One **absolute** URL with the **resolved** run id (never `latest`), so all tiles of a map come from one run. `?level=` only for flight-level layers |
| `minzoom`, `maxzoom` | 0, 7 (clients should over-zoom above 7) |
| `bounds` | DAFS layers: envelope of the CONUS grid outline, rounded outwards to 1e-4°. `t2m`: `[-180,-85.0511,180,85.0511]` |
| `center` | Regional layers only: middle of `bounds`, zoom 3 |
| `scheme`, `format` | `"xyz"`, `"png"` (`format` is not a 3.0.0 field; clients ignore unknown keys) |
| `wogm:layer`, `wogm:run`, `wogm:fhr`, `wogm:level` | The resolved request (`wogm:level` is `null` for `t2m`) |
| `wogm:valid` | Run + fhr, `YYYY-MM-DDTHH:MMZ` |
| `wogm:units` | Layer units |
| `wogm:legend` | Absolute URL of `/api/layers/{name}/legend` (the 3.0.0 `legend` key is HTML text, so it is not used) |

`vector_layers` is omitted (raster tiles). Response headers: `X-WOGM-Run: <run>` and
`Cache-Control` (below).

### Errors

| Code | When |
|---|---|
| 400 | `run` not `latest`/`YYYYMMDDHH`, or not on the source's cycle (GFS every 6 h); `level` on `t2m`; malformed `Host` header while `WOGM_PUBLIC_URL` is unset |
| 404 | Unknown layer (note: `/tiles` answers **400** for an unknown layer); level or fhr not offered; run outside the served window; run missing upstream |
| 422 | Non-integer `fhr` |
| 429 | The client's **tile** bucket is empty: `/tilejson` is charged like a tile request (before validation), with `Retry-After` |
| 503 | Latest run cannot be determined and nothing is cached; upstream budget exhausted (`Retry-After`) |

A `latest` TileJSON names a concrete run. That run leaves the served window after 4 GFS / 6
DAFS newer cycles, after which its tile URLs answer 404, so long-lived pages should re-read
the TileJSON (it is cacheable for 5 min) rather than keep one for hours.

## CORS (opt-in)

CORS is **off by default** (user decision 4). Without it, only pages served by `wogm` itself
can read its JSON. Enable it per origin:

```sh
WOGM_CORS_ORIGINS=http://127.0.0.1:8002 uv run uvicorn wogm.app:app --port 8000
# several: WOGM_CORS_ORIGINS="https://maps.example.org,http://localhost:5173"
# any site (logged as a warning at startup): WOGM_CORS_ORIGINS="*"
```

| Aspect | Behaviour |
|---|---|
| Paths | Only `/tiles/`, `/tilejson/`, `/api/`. The front-end, `/config.js`, `/docs`, `/redoc`, `/openapi.json` and `/examples/` never get CORS headers |
| Methods | `GET`, `HEAD`. A preflight for any other method → 400 |
| Credentials | Never (`Access-Control-Allow-Credentials` is not sent, also with `*`) |
| Request headers | CORS-safelisted only (`Accept`, `Accept-Language`, `Content-Language`, `Content-Type`); e.g. `Authorization` → preflight 400 |
| Exposed headers | `X-WOGM-Run`, `Retry-After` |
| Preflight cache | `Access-Control-Max-Age: 600` |
| Errors | The CORS middleware is outermost, so 404 / 429 / 503 carry CORS headers too and embedders can read `Retry-After` |
| `Vary` | `Vary: Origin` on responses for a listed origin |
| Not listed origin | No `Access-Control-*` headers; the browser blocks the read |

**Validation at startup** (`wogm/config.py` `parse_cors_origins`; a bad value stops the server
with a `ValueError` naming `WOGM_CORS_ORIGINS`):

- comma list of `http://` or `https://` origins `scheme://host[:port]`;
- normalised the way browsers send `Origin`: lower case, default port (80/443) dropped,
  trailing `/` dropped, duplicates removed (`HTTPS://A.Example:443/` → `https://a.example`);
- refused: paths, queries, fragments, user info, wildcards inside a host (`https://*.example.org`),
  invalid hosts, port 0 or out of range, other schemes, and `*` combined with other origins.

The startup log states the effective setting, e.g.
`wogm: CORS on for http://127.0.0.1:8002 (GET/HEAD, no credentials) on /tiles, /tilejson, /api`
or `wogm: CORS off (WOGM_CORS_ORIGINS empty): only same-origin pages can read the API`.

### Which library needs CORS for what

Verified in headless Chrome with the API on `:8000` and the pages on `:8002` (WORKLOG M6):

| Library | Tiles without CORS | TileJSON / GeoJSON / legend without CORS |
|---|---|---|
| MapLibre GL JS 6 | **Blocked**: WebGL raster tiles are fetched with CORS; every tile failed with `MissingAllowOriginHeader`, only the basemap showed | Blocked |
| OpenLayers 10 (`ol.source.XYZ`, no `crossOrigin`) | Load as plain images (the canvas is "tainted", which only matters for pixel reads) | Blocked |
| Leaflet 1.9 (`L.tileLayer`) | Load as plain `<img>` | Blocked |
| Google Maps `ImageMapType` | Plain images (not tested) | – |

So: MapLibre needs CORS for everything; Leaflet and OpenLayers can show tiles from a known URL
template without CORS, but need it for TileJSON, GeoJSON overlays and the legend.

## `WOGM_PUBLIC_URL`

Absolute URLs in the TileJSON (`tiles`, `wogm:legend`) need the server's public base URL.

| Setting | Base URL used |
|---|---|
| `WOGM_PUBLIC_URL=https://wx.example.org` (or with a prefix, `https://example.org/wogm`) | Exactly that; the request `Host` header is **never** used |
| unset | Request scheme + `Host` header + ASGI `root_path`; the `Host` header must be a plain host name / IPv4 / `[IPv6]` with an optional port 1–65535, else **400** |

Format: `http(s)://host[:port][/prefix]`, no query, fragment or user info, trailing `/` dropped;
invalid → `ValueError` at startup.

**Set it for every deployment behind a reverse proxy.** uvicorn's default `--proxy-headers`
trusts `X-Forwarded-Proto` (and `-For`) from `--forwarded-allow-ips` (default `127.0.0.1,::1`),
so without `WOGM_PUBLIC_URL`:

- behind a local proxy the scheme follows the proxy's `X-Forwarded-Proto`, but the host is
  whatever `Host` header the proxy passes on (`X-Forwarded-Host` is not used), so a proxy that
  rewrites `Host` yields `http://127.0.0.1:8000/...` tile URLs;
- behind a proxy on another host, `X-Forwarded-Proto` is not trusted and an HTTPS site gets
  `http://` tile URLs (mixed content).

Checked locally: with `WOGM_PUBLIC_URL=https://wx.example.org/wogm/` a request with
`Host: attacker.example` still gets `https://wx.example.org/wogm/tiles/...`.

## Cache-Control

| Response | `Cache-Control` |
|---|---|
| `/tiles/...` with `latest` | `public, max-age=600` |
| `/tiles/...` with an explicit run | `public, max-age=86400` |
| `/tilejson/...` with `run=latest` | `public, max-age=300` |
| `/tilejson/...` with an explicit run | `public, max-age=3600` |
| `/api/layers`, `/api/layers/{name}/legend` | `public, max-age=3600` |
| `/api/pireps`, `/api/advisories` (success only) | `public, max-age=300` |
| `/config.js` | `no-store` |
| `/api/runs/latest`, static files, docs | none |
| Any error (4xx/5xx) | none |

## Example pages (`web/examples/`)

| File | Library (pinned) | What it does |
|---|---|---|
| `maplibre.html` | MapLibre GL JS **6.22.0** | Raster source built from the TileJSON fields, GeoJSON SIGMET fill + line, OSM raster basemap, legend |
| `openlayers.html` | OpenLayers (`ol`) **10.11.0** full build | `ol.source.XYZ` from the TileJSON `tiles`, GeoJSON vector layer |
| `leaflet.html` | Leaflet **1.9.4** (same files as `web/main.js`) | `L.tileLayer` (over-zoom above 7) + `L.geoJSON` |
| `common.js` | – | Shared, DOM-free helpers (tested with Node): API base, parameter validation, URL builders, `loadTileSource` (TileJSON with fallback), `loadSigmets` (polygons only), `loadLegend` (hex colours only), `escapeHtml`, status line |

All three show a status line (`<name>: run …, valid … · N SIGMET polygon(s) · Not for
operational use.`), the legend and the attribution. They open on CONUS whatever the layer.

### Serving them

Same origin, no CORS needed: <http://127.0.0.1:8000/examples/maplibre.html> (also
`openlayers.html`, `leaflet.html`).

Cross-origin (the realistic embedding case), from the repo root in two shells:

```sh
WOGM_CORS_ORIGINS=http://127.0.0.1:8002 uv run uvicorn wogm.app:app --port 8000
uv run python -m http.server 8002 --bind 127.0.0.1 -d web/examples
```

Then open `http://127.0.0.1:8002/maplibre.html?api=http://127.0.0.1:8000`. To host them
elsewhere, copy the **whole** `web/examples/` directory (the pages import `./common.js`) and
serve it over HTTP(S); `file://` does not work for ES modules.

| Page parameter | Default | Effect |
|---|---|---|
| `api` | the page's own origin (`http://127.0.0.1:8000` if the page has no http(s) origin) | wogm base URL, `http(s)://host[:port][/prefix]`; user info refused |
| `layer` | `gtg_edr` | Any layer name (`[a-z0-9_]`, ≤ 40 chars) |
| `level` | `FL340` for `gtg_edr`, else the server's default | `FLnnn` |
| `fhr` | `1` | 1–2 digits. **For `t2m` pass a multiple of 3** (`&fhr=0`): the default 1 is not a GFS hour, so the TileJSON and the fallback both 404 |

Example: `…/openlayers.html?api=http://127.0.0.1:8000&layer=ifi_prob&level=FL100&fhr=3`.

If the TileJSON cannot be read (CORS off, server error), `loadTileSource` falls back to the
`/tiles/{layer}/latest/{fhr}/…` template and the status line says why. Leaflet and
OpenLayers then still show tiles; MapLibre does not; none of them shows SIGMETs or a legend.

### Basemap

The pages use `tile.openstreetmap.org`, which the
[OSM tile usage policy](https://operations.osmfoundation.org/policies/tiles/) allows for light
development use only. Replace `OSM.tiles` in `common.js` with your own or a commercial
basemap before publishing a page. (A configurable basemap for the main front-end is planned
in M8.)

### Pinned libraries and SRI

Every third-party file has an exact version, a `sha384` integrity hash and
`crossorigin="anonymous"`; `tests/test_web_assets.py` enforces this. MapLibre 6 ships only ES
modules (a main module and a module worker), which `<script integrity>` cannot cover, so
`maplibre.html` downloads both `.mjs` files with `fetch(url, {integrity: "sha384-…"})` and runs
them from `blob:` URLs (`import()` + `setWorkerUrl`). If you add a Content-Security-Policy,
allow `blob:` for scripts and workers.

**Updating a pin** (example: OpenLayers; same for `maplibre-gl` and `leaflet`):

```sh
V=10.11.0; mkdir pin && cd pin
curl -sfLo pkg.tgz "https://registry.npmjs.org/ol/-/ol-$V.tgz"
echo "sha512-$(openssl dgst -sha512 -binary pkg.tgz | openssl base64 -A)"   # (1)
curl -sf "https://registry.npmjs.org/ol/$V" | grep -o '"integrity":"[^"]*"'  # (2) must equal (1)
mkdir x && tar -xzf pkg.tgz -C x
curl -sfLo ol.js "https://unpkg.com/ol@$V/dist/ol.js" && cmp ol.js x/package/dist/ol.js   # CDN file = npm file
echo "sha384-$(openssl dgst -sha384 -binary x/package/dist/ol.js | openssl base64 -A)"
```

Then update the version and hash in the page (for MapLibre: the `ML` base URL and both
entries of `SRI`; for Leaflet also `LEAFLET` in `web/main.js`, which the test compares), update
`PINNED` (and the MapLibre `ML` string) in `tests/test_web_assets.py`, run
`uv run pytest -q tests/test_web_assets.py`, and load the page once in a browser. Hashes
pinned on 2026-12-11 (the OpenLayers one was reproduced with the commands above):

| File | sha384 |
|---|---|
| `maplibre-gl@6.22.0/dist/maplibre-gl.mjs` | `b/+WndgAfRx18rL8sxDgBQxaX8wwW5DoPPgbnWVjMsnTEEEIQYduyRhrDkAJRZmj` |
| `maplibre-gl@6.22.0/dist/maplibre-gl-worker.mjs` | `Tn2t8J83he9JYuGmgZ+EfG2zKMMSR4G0aeEly77McqDiUiAlhUKOBvJM0lGKy7bj` |
| `maplibre-gl@6.22.0/dist/maplibre-gl.css` | `JF+nm1xJ1Wse+O5mj+7zpKoPWmNhYx6UJf/zX+dqkO6GfbdjW/xnduVFSSPStPdA` |
| `ol@10.11.0/dist/ol.js` | `rwbCGPbgxLkcQaFvIra1Vz3KBT1yBeF2/1VgLs/gCCNCJ61GHJGimHpkufVKcqap` |
| `ol@10.11.0/ol.css` | `Jpg1uvTciFJuHq+90Ly0/2SKRT9yS5OhbIN5FuFoFWji9fc44ok8xxO88CJi8Z5W` |
| `leaflet@1.9.4/dist/leaflet.js` | `cxOPjt7s7Iz04uaHJceBmS+qpjv2JkIHNVcuOrM+YHwZOmJGBXI00mdUXEq65HTH` |
| `leaflet@1.9.4/dist/leaflet.css` | `sHL9NAb7lN7rfvG5lfHpm643Xkcjzp4jFvuavGOndn6pjVqS6ny56CAt3nsEVT4H` |

## Using the API from your own page

Minimal Leaflet overlay (tiles need no CORS; reading the TileJSON does):

```js
const api = "https://wx.example.org";   // placeholder: your wogm server
const tj = await (await fetch(`${api}/tilejson/gtg_edr.json?level=FL340&fhr=1`)).json();
L.tileLayer(tj.tiles[0], { maxNativeZoom: tj.maxzoom, maxZoom: 10, opacity: 0.8,
  attribution: escapeHtml(tj.attribution) }).addTo(map);   // escapeHtml: see web/examples/common.js
```

MapLibre can also take `{type: "raster", url: ".../tilejson/gtg_edr.json?level=FL340", tileSize: 256}`
directly; the example copies the fields instead so it can escape the attribution.

## Known limits

- No API keys, no auth, no vector tiles, no WMS (out of scope for M6).
- Per-client limits key on the client IP; an embedding page's visitors each have their own bucket.
- Chrome's Local Network Access rules may prompt or block when a **public** page embeds an API
  on a private or loopback address (not tested; loopback-to-loopback works).
- No hosted demo; the examples run only against your own server.
