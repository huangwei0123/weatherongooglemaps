# Evaluation (round 1, 2026-12-09)

Scope: branch `reactivate/M1` at `ce4c8e1` (M1 + M1a) plus the uncommitted README/CHANGELOG/docs.
All web sources were checked on 2026-12-09. Liveness = HTTP 200 from a generic-UA `curl -L` probe
on that date, unless noted otherwise.

## Verdict

The re-activation is worth continuing only for a narrow audience: developers, self-hosters and
aviation-weather hobbyists or researchers who want **embeddable, self-hosted aviation-hazard XYZ tiles built from public NOAA data**.
It is not worth pursuing as a consumer weather map or a pilot briefing tool. Windy, Ventusky, nullschool, AWC GFA/WAFS and ForeFlight already cover that space for free or cheaply.
The biggest gap today: M1 serves one layer (2 m temperature), and every free site already shows it. Every planned layer (M3–M6) also already exists for free at aviationweather.gov.
The plan also overlooks that NOAA now publishes **GTG v4 turbulence and IFI icing grids (3 km CONUS) free on NOMADS**. The project's distinct value comes from turning those grids, plus its own global GFS-derived GTG-style diagnostics and PIREP verification, into an open tile API. A `LICENSE` file is still missing, so the code cannot yet be called open source.

## Similar products

Legend: Y = yes (sourced), – = not offered / not found in the cited source, ? = not verified, P = planned.
"Turb" = turbulence, "Ice" = icing, "SIGWX" = SIGWX charts or SIGMET/AIRMET polygons, "Aloft" = wind/temperature at altitude.

### General weather maps

| Product (live?) | Audience | Turb | Ice | SIGWX | PIREP | Aloft | Radar | Data sources | Map tech | Time anim. | Pricing / API | OSS | Sources |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Windy.com** (live) | Public, outdoor, GA pilots | Y (CAT, by FL) | Y (by FL) | ? | ? | ? | ? | GFS, ECMWF and others (API tiers name GFS and ECMWF) | Web map, OSM attribution | ? | Free site + Premium (users report $34.99/yr from Dec 2024). Map Forecast API: free "Testing" tier (GFS only, wind/temp/pressure, 500 sessions/day, no production), Professional 990 €/yr, no turbulence layer listed | No | https://www.windy.com/articles/43928 , https://community.windy.com/topic/45067/clear-air-turbulence-update , https://community.windy.com/topic/42438/premium-subscription-price-increase , https://api.windy.com/map-forecast/pricing |
| **Ventusky** (live) | Public | – | – | – | – | Y (wind at 16 altitude levels, Premium) | Y | GFS, GEM, ICON, ICON-EU, HRRR, NBM and others (DWD, NOAA) | Own web/app renderer, streamlines | Y | Free + Premium app tiers. No public tile API found | No | https://apps.apple.com/us/app/id1280984498 , https://ventusky.com/webview/help.php |
| **Zoom Earth** (live) | Public | – | – | – | – | – | Y (from RainViewer) | ICON + GFS forecasts, satellite, RainViewer radar | Web map | Y | Free web/app | No | https://zoom.earth/ , https://apps.apple.com/us/app/zoom-earth-weather-forecast/id1531561063 |
| **earth.nullschool.net** (live) | Public, education | – | – | – | – | Y (1000–10 hPa) | – | GFS (every 3 h), plus ocean and chemistry sets | D3, own projection | Partial (time navigation) | Free, no API | Old code MIT (`cambecc/earth`, last push 2022-10-01) | https://earth.nullschool.net/about , https://github.com/cambecc/earth |
| **RainViewer** (live) | Public, devs | – | – | – | – | – | Y | Radar mosaics | Tiles for any XYZ lib | Y (past frames) | API free for personal/educational use. Since 2026-01-01: max zoom 7, one color scheme, no nowcast/satellite, 100 req/min/IP | No | https://rainviewer.com/api/transition-faq.html , https://rainviewer.com/api.html |
| **MSN Weather maps** (live) | Public | – | – | – | – | – | ? | Microsoft forecasts | Bing Maps | Y (animated) | Free, no API | No | https://support.microsoft.com/en-us/MSN/welcome-to-msn-weather , https://blogs.bing.com/search/december_2020/Plan-your-day-or-week-confidently-with-new-forecasts-from-MSN-Weather |
| **meteoblue maps** (live) | Public, pilots, business | Y (CAT by altitude) | Y | Y (SIGMET) | – | ? | ? | meteoblue models (not named on the page) | Web map | ? | Free site (ad-funded). Maps API is commercial | No | https://content.meteoblue.com/en/private-customers/website-help/weather-maps/aviation-clouds/ , https://business.meteoblue.com/products/weather-apis/weather-maps-api |

### Aviation weather

| Product (live?) | Audience | Turb | Ice | SIGWX | PIREP | Aloft | Radar | Data sources | Map tech | Time anim. | Pricing / API | OSS | Sources |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **aviationweather.gov GFA** (live) | US pilots, dispatch | Y (GTG EDR: CAT, mountain wave, CIT, LLWS, FL030–FL480; GTG-N every 15 min, CONUS) | Y (FIP/CIP: severity, probability, SLD, FZL) | Y (SIGMET, G-AIRMET, CWA) | Y | Y (level slider) | ? | NWS/AWC operational products | Web map | Y (to f18) | Free, no account. Data API free (100 req/min) | No | https://aviationweather.gov/gfa/help/?page=turb , https://aviationweather.gov/gfa/help , https://aviationweather.gov/data/api/ |
| **AWC WAFS display** (live) | International ops | Y (global EDR, FL140–FL450) | Y (global, FL060–FL300) | Y (CB extent/tops) | – | Y (wind speed FL100–FL450) | – | WAFC Washington/London | Web map | Y (f06–f48) | Display free. Grid files only via WIFS (approved account) | No | https://aviationweather.gov/wafs/help.html , https://aviationweather.gov/wifs/faq.html |
| **AWC WAFS SIGWX** (live) | International ops | Y | Y | Y | – | – | – | WAFC SIGWX | Interactive map + IWXXM | Y (f06–f48, 3 h) | Free view. IWXXM via WIFS/SADIS | No | https://aviationweather.gov/sigwx/help.html |
| **NOAA DAFS grids on NOMADS** (live; listing checked) | Developers, vendors | Y (`dafs.tHHz.gtg.3km.conus.f000–f018.grib2`, GTG v4) | Y (`ifi.3km.conus`, `ifi.3km.ak`, IFI v2) | – | – | – | – | NWS DAFS (replaces 13 km RAP GTG v3) | Raw GRIB2 (no tiles) | Hourly fhrs | Free download | Data public | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ , https://www.weather.gov/media/notification/pdf_2025/scn25-80_DAFS.pdf , https://www.weather.gov/media/notification/pdf_2026/scn25-80_Update_DAFS_aad.pdf |
| **Turbli** (live) | Airline passengers | Y (GTG + Met Office, map updated every 6 h) | – | – | – | Y (GFS winds) | – | NOAA GTG, UK Met Office, GFS | Web map | ? | Free web. Paid Turbli+ app | No | https://www.turbli.com/about , https://turbli.com/forecasts-for-wind-and-turbulence/ |
| **SkyVector** (live) | GA pilots | – | – | Y (AIRMET/SIGMET overlays) | ? | ? (forum mention only) | Y (radar/satellite) | FAA charts + weather overlays | Own chart tiles | ? | Free web (not an official source) | No | https://skyvector.com/about , https://www.flyingmag.com/avionics-gear-pilot-supplies-skyvector-unveils-worldwide-charts/ |
| **ForeFlight** (live) | Pilots (EFB) | Y (US layer on NOAA DAFS 3 km since Apr 2026, plus global) | Y | ? | ? | Y (winds aloft to 54,000 ft) | ? | NOAA DAFS + vendor data | Native app | Y | Paid. Icing/turbulence on Essential and above. Legacy plans discontinued | No | https://foreflight.com/enhancements/enhanced-us-icing-turbulence-map-layers , https://foreflight.com/support/legacy-plan-discontinuation/ , https://foreflight.com:443/products/foreflight-mobile/weather |
| **Garmin Pilot** (live) | Pilots (EFB) | ? | ? | Y (AIRMET/SIGMET) | Y (text) | Y (winds aloft text) | Y | Garmin/NWS | Native app | Y | Paid ($74.99/yr US entry, per Garmin blog; App Store prices vary) | No | https://apps.apple.com/us/app/garmin-pilot/id340917615 , https://www.garmin.com/en-US/blog/aviation/announcement-garmin-pilot-enhanced-europe/ |

### Developer / tile APIs

| Product (live?) | Audience | Turb | Ice | SIGWX | PIREP | Aloft | Radar | Data sources | Map tech | Time anim. | Pricing / API | OSS | Sources |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **OpenWeatherMap Weather Maps 1.0/2.0** (live) | Developers | – | – | – | – | – | Y (precip) | OpenWeather model blend | XYZ PNG tiles `/maps/2.0/weather/{op}/{z}/{x}/{y}` | 2.0: history + forecast | 1.0 (current) free. 2.0 (about 15 layers) paid tiers | No | https://openweathermap.org/api/weather-map-2 , https://openweathermap.org/api/weathermaps , https://openweathermap.org/full-price.md |
| **Tomorrow.io Weather Maps** (live) | Enterprise devs | – (not listed) | – (not listed) | – | – | ? | Y (precip) | Tomorrow.io models | 256 px PNG, z1–12, Leaflet/Google/Mapbox/OL/Cesium | −7 d to +14 d | API key. Premium layers on custom plans | No | https://llm-docs.tomorrow.io/weather-maps , https://support.tomorrow.io/hc/en-us/articles/38448979426452-Tomorrow-io-Platform-Map-Layers-Visualization-of-Weather-Parameters |
| **Xweather Raster Maps** (live) | Enterprise devs | – | – | – | – | Partial (250 mb jet stream) | Y | Xweather (Vaisala) | Raster tiles + static images | Y | Paid (layer cost multipliers) | No | https://www.xweather.com/docs/maps/layers |
| **MapTiler Weather** (live) | Web devs | – | – | – | – | – | Y | MapTiler weather data, refreshed 4×/day | MapTiler SDK (MapLibre GL) | Y (about 4-day forecast) | Included in all Cloud plans incl. Free, billed per session. Free for non-commercial use | SDK module public on npm | https://docs.maptiler.com/sdk-js/modules/weather/ , https://www.maptiler.com/news/2023/07/free-weather-sdk-and-api-for-web-maps-apps/ , https://npmjs.com/package/@maptiler/weather |
| **Google Maps Platform Weather API: weather maps** (live, labelled Experimental) | Google Maps devs | – | – | – | – | – | Y (US/EU radar nowcast, global satellite precip) | Google | `ImageMapType` overlay, z0–16 | Up to +6 h | Maps Platform billing (SKU not stated on the page) | No | https://developers.google.com/maps/documentation/weather/weather-map |

### Open-source projects (GFS / gridded data → web map)

| Project (live?) | What it does | License | Last push | Aviation layers | Sources |
|---|---|---|---|---|---|
| `cambecc/earth` | GFS → JSON (grib2json) → D3 globe | MIT | 2022-10-01 (dormant) | – | https://github.com/cambecc/earth |
| `open-meteo/open-meteo` | Self-hostable point-forecast API (GFS, ICON, …). No tiles | AGPL-3.0 | 2026-12-09 | – | https://github.com/open-meteo/open-meteo , https://open-meteo.com/en/docs/gfs-api |
| `open-meteo/weather-map-layer` | Raster/vector weather layers from `.om` files for MapLibre, Leaflet, OpenLayers, Cesium. README says "not yet fully production-ready" | GPL-2.0 | 2026-12-09 | – | https://github.com/open-meteo/weather-map-layer |
| `weatherlayers/weatherlayers-gl` | deck.gl weather layers (raster, contour, particle, grid) from self-hosted data | MPL-2.0 (dual) | 2026-12-06 | – | https://github.com/weatherlayers/weatherlayers-gl , https://weatherlayers.com/open-source.html |
| `developmentseed/titiler` | Generic dynamic tile server for COG/raster (could serve converted GFS) | MIT | 2026-12-07 | – | https://github.com/developmentseed/titiler |
| `blaylockbk/Herbie` | Python GRIB downloader (GFS, HRRR, …), no tiles | MIT | 2026-12-07 | – | https://github.com/blaylockbk/Herbie |
| Dropped: `metoceanapi/wxtiles-leaflet` | GitHub repo returns 404 (only the npm package page remains) | – | – | – | https://www.npmjs.com/package/@metoceanapi/wxtiles-leaflet |
| Searched, none found | `gh search repos` for "turbulence aviation forecast" found only small ML student projects. No open project serves GTG-style turbulence from GFS as tiles | – | – | – | (GitHub search, 2026-12-09) |

### This project

| Product | Audience | Turb | Ice | SIGWX | PIREP | Aloft | Radar | Data sources | Map tech | Time anim. | Pricing / API | OSS |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **wogm (this repo, M1+M1a)** | Self-hosters, devs, aviation-wx hobbyists/researchers | P (M7, GTG-style from GFS) | – (not planned) | P (M6, AWC SIGMET/G-AIRMET) | P (M5, AWC API) | P (M4) | – | GFS 0.25° via AWS (NOMADS fallback). Today: **t2m f000 only** | FastAPI XYZ PNG (z0–7) + Leaflet/OSM (default) or Google `ImageMapType` (unverified) | P (M3) | Free, self-host, local only | **Not yet**: no `LICENSE` file, so default copyright applies |

## Differentiation

**What already exists for free and is duplicated by this project:**
- *2 m temperature (M1) and surface fields:* Windy, Ventusky, Zoom Earth, nullschool, MSN, and MapTiler's free tier for developers (sources above). M1 adds nothing for end users.
- *Flight-level wind/temperature (M4):* nullschool (1000–10 hPa), Ventusky Premium (16 levels), the AWC GFA level slider, and AWC WAFS global wind speed FL100–FL450.
- *PIREPs (M5) and SIGMET/G-AIRMET (M6):* the AWC GFA shows both for free, with no account (https://aviationweather.gov/gfa/help). SkyVector shows AIRMET/SIGMET.
- *Turbulence/icing display (M7):* the AWC GFA (GTG EDR, CONUS, to FL480), AWC WAFS (global EDR + icing, f06–f48), Windy (CAT + icing by FL), meteoblue (CAT + icing), and Turbli (GTG + Met Office). NOAA also publishes the **GTG v4 and IFI 3 km CONUS grids as free GRIB2 on NOMADS** (directory listing checked 2026-12-09). A numpy port of a 2015 GTG subset run on 0.25° GFS cannot match GTG v4 at 3 km over CONUS.

**Where this project can win (its distinct angle):**
1. **Open, self-hosted aviation-hazard tile API.** None of the developer tile APIs checked (OpenWeatherMap, Tomorrow.io, Xweather, MapTiler, Google Weather API, Windy Map Forecast API) list turbulence, icing, SIGMET or PIREP layers (sources in the API table). The free aviation sources are either a display only (AWC GFA/WAFS) or raw GRIB2 (DAFS on NOMADS). A small server that turns DAFS GTG/IFI plus AWC SIGMET/PIREP JSON into standard XYZ tiles and GeoJSON, ready to embed in Leaflet, MapLibre or Google, fills a real gap.
2. **Global GTG-style diagnostics from open GFS.** Outside CONUS the only gridded turbulence/icing data are WAFS files, which need an approved WIFS account (https://aviationweather.gov/wifs/faq.html). Computing the owner's GTG diagnostics globally from GFS 0.25° (`legacy/gfs/gtg.f90` has 23 subroutines: deformation, VWS, Richardson number, DTF, structure functions, etc.) gives open global data that nobody else redistributes.
3. **Verification as a feature.** The legacy repo already has PIREP-vs-turbulence verification (`gfs/turb_verification.ncl`, `turb_score.ncl`). Showing PIREPs over the diagnostic, with skill scores, and checking the numpy port against DAFS GTG v4 over CONUS, suits research and teaching. None of the products surveyed exposes this.
4. **Provider-agnostic, keyless default.** M1a already proved the free Leaflet + OSM path in a browser. Google mode is optional, which suits embedding.

**Where it cannot win:**
- Consumer UX, animation, model breadth (Windy, Ventusky): every product there has years of lead.
- Authoritative briefing. AWC, ForeFlight and Garmin are official or certified-adjacent. A hobby tile server must carry a "not for operational use" disclaimer, like SkyVector does (https://www.flyingmag.com/avionics-gear-pilot-supplies-skyvector-unveils-worldwide-charts/).
- CONUS turbulence/icing accuracy versus GTG v4 / IFI at 3 km. It should *ingest* those grids, not compete with them.
- Radar (RainViewer, Google, OWM). Out of scope; skip it.

**Recommendation:** re-activate, but **re-scope**. The audience is developers, self-hosters and aviation-weather enthusiasts or researchers, plus the owner's portfolio. Not pilots looking for a briefing, and not the general public. Get to a differentiated aviation layer quickly (DAFS GTG/IFI tiles), and keep generic surface layers to the minimum needed for context.

## Build check

Machine: Windows 11, uv 0.13.13, Git Bash. An existing server on port 8000 (PID 31644) was left alone. My own instance ran on port 8001 from a **fresh clone of `ce4c8e1`** in a scratch directory and was stopped afterwards (taskkill of PID 37316 only). Port 8000 still answered 200 afterwards.

| # | Step (README quick start unless noted) | Result | Evidence |
|---|---|---|---|
| 1 | Prerequisite: uv installed | PASS | `uv 0.13.13 (f213d1e48 2026-12-04 x86_64-pc-windows-msvc)` |
| 2 | `uv sync` (working tree) | PASS | `Resolved 42 packages in 4ms / Checked 42 packages in 25ms`, exit=0 |
| 3 | `uv run python -c "import cfgrib, eccodes; print('ok')"` (DEVELOPMENT.md) | PASS | `ok`, exit=0 |
| 4 | `uv run pytest -q` | PASS | `33 passed, 1 warning in 2.33s` (warning: `StarletteDeprecationWarning: Using httpx with starlette.testclient is deprecated; install httpx2 instead`) |
| 5 | `uv run --offline pytest -q` (DEVELOPMENT.md) | PASS | `33 passed, 1 warning in 1.96s` |
| 6 | Fresh clone of `reactivate/M1` → `uv sync` → tests with network blocked (`HTTP(S)_PROXY=http://127.0.0.1:9`, `--offline`) | PASS | sync exit=0; `33 passed, 1 warning in 3.61s` |
| 7 | `uv run python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"` (clone) | PASS | stdout `2026120918`; stderr `...\data\gfs\2026120918\TMP_2m_f000.grib2 (875654 bytes)`; 2.9 s |
| 8 | `uv run uvicorn wogm.app:app --port 8000` | PASS (on 8001) | Port 8000 was occupied by the existing instance, so I ran the same command with `--port 8001`. The server came up with `data/gfs` deleted first, to test on-demand fetch |
| 9 | First tile triggers download | PASS | `/tiles/t2m/latest/0/2/1/1.png` → `200 image/png 2.15s`, headers `x-wogm-run: 2026120918`, `cache-control: public, max-age=600`; PIL → `(256, 256) RGBA`; GRIB re-downloaded (875654 bytes) |
| 10 | `/api/runs/latest`, `/api/layers` | PASS | `{"run":"2026120918","fhrs":[0]}`; layer JSON with `alpha 0.6`, `RdYlBu_r`, `-40..40` |
| 11 | Error handling | PASS (one nit) | z8 → 404; unknown layer → 400; `2026120913` → 400 `GFS cycles are 00/06/12/18`; `x=-1` → 404; well-formed but non-existent run `2030010100` → **502** `could not load GFS field: ... AWS: Client error '404 Not Found'` (a 404 would be more accurate) |
| 12 | Explicit historic run | PASS (note) | `/tiles/t2m/2026120800/0/0/0/0.png` → 200 in 0.86 s and created `data/gfs/2026120800/`. Any client can trigger downloads of arbitrary past runs, and the cache is unbounded. This is fine for local use, but it is a disk-fill vector if the server is ever exposed |
| 13 | Static and config | PASS | `/` 200 text/html, `/main.js` 200, `/style.css` 200, `/docs` 200, `/config.js` → stub `window.WOGM_CONFIG = { MAPS_API_KEY: "", MAP_ID: "" }` + console warning |
| 14 | Open the page in a browser (Leaflet default) | PASS | Headless Chrome (fresh `--user-data-dir`, 1400×900): OSM basemap + t2m overlay aligned with coastlines (Greenland cold, Sahara/Amazon/Australia warm), panel `Temperature 2 m (°C) GFS 0.25° run 2026-12-09 18Z f000`, attribution `Leaflet / © OpenStreetMap contributors, Weather: NOAA GFS`. Server log: 16 z2 tiles 200, only `/favicon.ico` 404. No legend is shown (planned M3) |
| 15 | Google Maps mode (`MAP_PROVIDER: "google"`) | **UNVERIFIED** | No Maps key available. Code review only: `ImageMapType` has `maxZoom: 7`, so the overlay should disappear above z7 while the Google basemap keeps zooming (Leaflet upscales instead), and no NOAA GFS attribution is set in this mode |
| 16 | Secrets scan | PASS (with notes) | No full key pattern `AIza[0-9A-Za-z_-]{35}` at HEAD or in the working tree, including untracked files (`git grep` exit=1). The only `AIza` hits are the prose text `AIza…` in `harness/PLAN.md`/`WORKLOG.md`. **History** still contains the old key (`3d93b3b:googlemap.key`, `sigwx/sigwx.html`, `uvmap/uvmap.html`). The owner deleted that key, so this is neutralized. `googlemap.key` is untracked and git-ignored, but **still on disk locally**. `sigwx/weatherongooglemap-edf0ada8eb8a.json` (credential-like name) was never committed and is not on disk. Only its 4096-byte AppleDouble `._` metadata file is tracked, and it contains no `private_key`/`client_email` strings. `origin` is a public GitHub repo |
| 17 | README renders correctly | **FAIL** | `README.md` embeds `docs/img/screenshot.png`, but `docs/img/` does not exist (`ls: cannot access 'docs/img'`), so the image is broken. The placeholder comment admits this |
| 18 | Docs ↔ code ↔ plan consistency | **FAIL** (doc debt) | See the list below |

**Summary: 15 PASS (one on substitute port 8001; 3 with notes), 2 FAIL (README image; doc/plan consistency), 1 UNVERIFIED (Google mode).** All code paths that can be run without a key work as documented.

**Documenter-reported mismatches, independently checked:**
- *Google wording in metadata:* **confirmed.** `pyproject.toml` description `"Weather on Google Maps: GFS tiles served by FastAPI over a Google Maps front-end"`; `wogm/app.py:36` FastAPI `description="GFS weather tiles for Google Maps"`; `web/index.html` `<title>Weather on Google Maps</title>`. Also found: the `web/main.js:1` header comment ("one GFS tile overlay on a Google Map") and the `wogm/__init__.py` docstring.
- *No GFS attribution in Google mode:* **confirmed** (`web/main.js`: `attribution` only appears in the two Leaflet `tileLayer` calls, lines 101 and 108). `docs/DATA_SOURCES.md` already says so.
- *Stale PLAN text about key rotation and ownership:* **confirmed.** PLAN Summary bullets 2 and 5, "Decisions needed" 1–2, Risks ("Leaked API key: until it is rotated…", "Proprietary code already public"), M2 out-of-scope "pending decision 2", and the M7 precondition all predate the user's answers. Also found: the PLAN M1 title/goal still says "over Google Maps"; the WORKLOG M1 open issue "USER: rotate or restrict the Google API key" is stale; the WORKLOG M1/M1a headers say "not committed", but both are in `ce4c8e1`; the `CLAUDE.md` table still lists root `app.py` as "Broken" (it is now `legacy/app.py`) and says keys go in `.env`, while README says no `.env` is used.
- *M2 `ls` acceptance check lists git-ignored files:* **confirmed and wider than reported.** Plain `ls` at the root today also shows `data/` and `googlemap.key` (ignored), and `docs/` plus `CHANGELOG.md` (new, legitimate, and missing from the M2 allow-list). The criterion will fail even after a perfect archive. Use `git ls-files | cut -d/ -f1 | sort -u`, or extend the allow-list.
- Minor code nits: the `/config.js` stub omits `MAP_PROVIDER` (harmless, it defaults to `""`); a missing run returns 502 instead of 404; the Starlette `httpx2` deprecation warning.

## Recommendations for next round (prioritized; each phrased as a candidate milestone)

1. **M2 (revised) — Archive, hygiene and consistency pass.** Do M2 as planned, but fix the root-listing acceptance check: use `git ls-files | cut -d/ -f1 | sort -u` and add `docs`, `CHANGELOG.md` to the allow-list. In the same milestone: rename the Google-centric wording (pyproject description, FastAPI description, page title, `main.js` header, `wogm/__init__.py`) to provider-neutral text; refresh the stale PLAN/WORKLOG/CLAUDE.md passages (key deleted, ownership confirmed, M1/M1a committed); add `docs/img/screenshot.png` or remove the README embed; **add a `LICENSE`** (user decision: MIT/Apache-2.0/etc.), which the "open, self-hostable" positioning requires; suggest the user delete the local `googlemap.key`. Acceptance: the root check passes, `git grep -n "Google Maps front-end\|for Google Maps" -- pyproject.toml wogm web` finds nothing, the README image resolves, `LICENSE` exists.
2. **M3 (revised) — Time slider + legend + Google-mode parity.** Do M3 as planned (f000–f048/3 h, manifest, legend endpoint), plus a legend in the UI and, for Google mode, a NOAA GFS attribution control and overlay zoom consistent with Leaflet (e.g. allow z>7 requests to fall back to upscaled z7, or document the cap). If a key becomes available, verify Google mode in a browser; otherwise keep it marked UNVERIFIED in README.
3. **M4a (new; reorders the user's list, so it needs the user's approval) — NOAA DAFS GTG v4 turbulence and IFI icing tiles (CONUS/AK).** Ingest `nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/dafs.YYYYMMDD/HH/dafs.tHHz.gtg.3km.conus.fFFF.grib2` (and `ifi.3km.conus|ak`) by idx byte range, and render EDR/icing tiles per flight level. Work item: `render.py` assumes a regular lat/lon grid, while the 3 km grids are projected (likely Lambert conformal, to be confirmed), so a reprojection or curvilinear sampler is needed. This is the first layer no free tile API offers, and it reuses the M1 pipeline. Acceptance: `/tiles/gtg/latest/{fhr}/...?level=FL340` returns 200 PNG, plus a fixture-based test for the grid sampler.
4. **M5+M6 (merged) — AWC PIREP and SIGMET/G-AIRMET overlays.** Both use the same AWC Data API client (the endpoint returned 200 on 2026-12-09), the same server-side TTL cache, GeoJSON normalization and a toggle UI. Merging saves a round. PIREP turbulence/icing symbols over the M4a layer form the core "verification overlay" story.
5. **M7 (re-scoped) — Global GTG-style diagnostics from GFS, benchmarked against DAFS GTG v4.** Port the legacy diagnostics to numpy as planned, but make the acceptance measurable: over CONUS, compare the numpy index to DAFS GTG v4 EDR (correlation / POD-FAR at an EDR threshold), and score both against PIREPs (port `turb_verification.ncl` / `turb_score.ncl`). Serve the GFS-based index globally, where no free grid exists (WAFS grids need WIFS approval). This replaces the "Fortran equivalence not verifiable" gap with a real benchmark.
6. **M4 (deprioritized) — Flight-level wind/temperature.** Still useful context under hazard layers, but nullschool, Ventusky and AWC already show it for free. Do it after M4a/M5, and reuse the level selector built there.
7. **M8 additions — Exposure hardening before any public deployment.** Bound the tile/GRIB cache; restrict explicit `run` values to the last N days or the manifest (today any URL can download any historic run); return 404 instead of 502 for missing runs; replace `tile.openstreetmap.org` with a hosted or self-hosted basemap (the OSM policy forbids heavy use); add a "not for operational use" disclaimer.
8. **Tooling — ruff + CI.** Add `ruff` to the dev group and a GitHub Actions job (`uv sync && uv run pytest -q`). Bump TestClient to `httpx2` when pins are updated, to clear the deprecation warning.

### Could not verify (this round)
- Google Maps mode rendering, the overlay behaviour above z7 and attribution display (no key).
- Exact current prices for Windy Premium (only 2024 forum reports), ForeFlight (only tier placement) and Garmin Pilot (conflicting listings); Tomorrow.io and Xweather map pricing.
- Several "?" cells: Windy radar/SIGWX/PIREP and wind-aloft layers, SkyVector PIREPs/winds aloft, Garmin turbulence/icing graphics, MSN radar. Turbli and Ventusky pages returned 403 to the fetcher, so their rows rely on search snippets of their own pages and app-store listings.
- The DAFS 3 km grid projection and the GRIB2 variable names (only the directory listing was checked, not file contents). Whether WAFS 0.25° hazard grids are anonymously downloadable anywhere (NOMADS `com/` has no `wafs/` directory; the AWS GFS bucket showed no WAFS objects under the prefixes probed).
- Whether any closed-source or unindexed project already serves GTG-style tiles from GFS (GitHub search only).

## User decisions on this evaluation (2026-12-10)
- License: **MIT**.
- Add the NOAA DAFS GTG v4 turbulence and IFI icing layers (**M4a**) **before** the FL winds/temperature layer (M4).
- Docs and this evaluation were committed on `reactivate/M1` as `e07fcfc`.
