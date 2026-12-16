# Evaluation (round 3, 2026-12-11)

Scope: branch `reactivate/M6` at `d2dcd9b` (pushed; delivers M5b, M5c, M8a, M8b, M6), plus the uncommitted M6 docs (README, CHANGELOG, `docs/*`, new `docs/EMBEDDING.md`, `docs/img/embed-maplibre.png`), evaluated as they are in the working tree.
Clock: the checks ran around 2026-12-12 01:20–02:10 UTC (still 2026-12-11 in US time zones). Web sources were checked on **2026-12-11/12**. "Live" means HTTP 200 from `curl -L` with User-Agent `wogm/0.1 (aviation weather tile viewer)`. Rows marked "(round 2)" were only re-probed for liveness.

## Verdict

**Worth continuing, for the same narrow audience:** developers, self-hosters and aviation-weather researchers who want NOAA hazard grids as standard web-map tiles. The build is solid. A fresh clone of the pushed branch passes everything, CI is green on both OSes, and the README quick start and `docs/EMBEDDING.md` work as written (MapLibre, OpenLayers and Leaflet cross-origin in headless Chrome).
**The differentiator is now narrower than in round 2.** `gm2211/turbol` (public, Scala, **no licence**) has served NOMADS **GTG-N and GTG v4 as PNG tiles** since 2026-10-07 inside a Turbli-style app, and is starting PIREP calibration work. What is still unique to wogm: **IFI icing as tiles**, an **open (MIT) self-hostable server**, and a **documented embedding API** (TileJSON 3.0.0, opt-in CORS, examples).
**Biggest gaps for public hosting** (the user's goal; none is a blocker for a small demo): (1) one client can use up the global AWC guard with 2–3 `/api/pireps` calls, and everyone then gets 503 **without `Retry-After`**; (2) a local GFS manifest pins "latest" to a stale run (verified: 39 h old, current run 404); (3) uvicorn's proxy headers act alongside `WOGM_TRUST_PROXY`, and one client's default cold-load allowance can use the whole NOMADS budget. A small **M8c** should go **before M4b**. M7 must drop GTG-N from PIREP scoring, because GTG-N assimilates PIREPs.

## Similar products

All URLs were checked on 2026-12-11/12. Legend: Y = yes (sourced), – = not offered / not found, ? = not verified, P = planned.

### A. Turbulence/icing delivered as tiles or a grid API (the differentiator question)

| Product (live?) | Audience | Turb | Ice | Delivery | Open / price | What changed since round 2 | Sources |
|---|---|---|---|---|---|---|---|
| **`gm2211/turbol`** (live; **new**) | Passengers (Turbli clone), hobby | Y: **GTG-N nowcast + GTG v4 f001–f018, 12 levels, from NOMADS** | – | **PNG tiles** at `GET /api/turbulence/tiles/...png` plus a point API, behind its own Scala backend and front-end (live ADS-B traffic coloured by turbulence). No TileJSON or CORS documented. Render free-tier deploy | Public repo, **no licence** (all rights reserved), 0 stars; pushed 2026-12-11; PIREP calibration research PRs #140–#142 | New: PR #19 "Live flight map with GTG-N turbulence overlay", merged 2026-10-07 | https://github.com/gm2211/turbol , https://github.com/gm2211/turbol/pull/19 |
| **Jetcalm** (`JuicyPasta/jetcalm-data`, live) | Passengers | Y (global 0.5°, WAFS + GFS Ellrod) | – (CB extent only) | Custom one-byte global grid ("Jetcalm tile format v1": manifest + step files), **not XYZ/PNG/TileJSON** | MIT; automated PIREP verification every 6 h | Unchanged in substance; pushed 2026-12-12 | https://github.com/JuicyPasta/jetcalm-data , https://github.com/JuicyPasta/jetcalm-data/blob/main/FORMAT.md |
| **NOMADS GTG-N** (live) | Devs | Y (EDR, 51 levels, every 15 min) | – | Raw GRIB2 only, about 31 MB/file, jpeg2000 + bitmap | Free | Official since **2026-06-29** (SCN 26-46). **GTGN assimilates PIREPs, in-situ EDR, NTDA radar EDR, lightning and METARs** | https://www.weather.gov/media/notification/pdf_2026/scn26-46_gtgn_implementation.pdf , https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/ |
| **NOMADS DAFS GTG v4 / IFI v2** (live) | Devs | Y | Y | Raw GRIB2 + idx | Free | Unchanged | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ |
| NOAA ArcGIS `aviation/awc_aviation_weather` (live) | GIS devs | PIREP points only | PIREP points only | WMS / export / GeoJSON. Layers: PIREPs, CONUS + intl SIGMET, G-AIRMET, CWA, TCF, METAR/TAF, ARTCC. **Still no GTG/IFI**; the `aviation` folder holds only this service | Free | Unchanged (raster tree gained only a `Utilities` folder) | https://mapservices.weather.noaa.gov/vector/rest/services/aviation/awc_aviation_weather/MapServer , https://mapservices.weather.noaa.gov/raster/rest/services |
| The Weather Company GTG3 Tiler (live) | Enterprise | Y (global 13 km) | – (other packages) | 256×256 tiles + GeoJSON Featurizer | Commercial | Unchanged | https://developer.weather.com/docs/openapi/gtg3-turbulence-forecast-2-0 |
| GribStream DAFS GTG (live) | Devs | Y | – | JSON data API, 3-day archive | Unclear (round 2) | Unchanged | https://gribstream.com/models/dafsgtg |
| Meteomatics, Tomorrow.io WAFS (live) | Enterprise | Y | Y | API / premium layers (tiles unverified) | Commercial | (round 2) | https://www.meteomatics.com/en/aviation-industry/ , https://support.tomorrow.io/hc/en-us/articles/16463183817876-WAFS-Data-Aviation-Premium-Layer |
| Xweather, OpenWeatherMap, MapTiler Weather, Google Weather maps (all live) | Web devs | – | – | XYZ tiles / SDK, no aviation hazard layers | Free tiers / paid | (round 2) | https://www.xweather.com/docs/maps/layers , https://openweathermap.org/api/weather-map-2 , https://docs.maptiler.com/sdk-js/modules/weather/ , https://developers.google.com/maps/documentation/weather/weather-map |

### B. Viewers (general and aviation)

| Product (live?) | Audience | Turb / Ice | Data | Pricing | Change since round 2 | Sources |
|---|---|---|---|---|---|---|
| **AWC GFA** (live) | US pilots | Y / Y, **plus GTGN 15-min nowcast** at `gfa/#obs` (display) | NWS | Free | GTGN display launched (NWS news, "July 30"; SCN effective 2026-06-29). No tile/WMS access announced, "raw data in GRIB2 on NOMADS" only | https://aviationweather.gov/gfa/ , https://weather.gov/news/260803-gtgn |
| Windy "Flight dangers" (live) | Public, GA | Y / Y (ECMWF 9 km, FL-range slider, max in range) | ECMWF; RRFS added for North America | Free layer | Nothing new found beyond round 2 | https://www.windy.com/articles/43928 , https://www.windy.com/articles/43927 |
| ForeFlight (live; web planner `plan.foreflight.com` 200) | Pilots | Y / Y on NOAA DAFS 3 km (US) | DAFS + vendor | Essential plan and up | Unchanged | https://foreflight.com/enhancements/enhanced-us-icing-turbulence-map-layers |
| Turbli (live) | Passengers | Y / – (NOAA + Met Office GTG, every 6 h) | GTG, UKMO | Free + Turbli+ | No new feature found | https://turbli.com/maps/interactive-turbulence-map/ |
| Flightradar24 (live) | Enthusiasts, business | Y / Y | ? | Business tier (round 2) | – | https://www.flightradar24.com/blog/inside-flightradar24/new-icing-and-turbulence-forecast-layers-now-available-on-flightradar24-com/ |
| SkyVector, Garmin Pilot web `fly.garmin.com` (live) | GA pilots | – / ? | FAA/NWS | Free / paid | No turbulence/icing news found | https://skyvector.com/ , https://fly.garmin.com/ |
| HeyTurbulence (`heyturbulence.com` live; repo `panshulbh16/heyturbulence-site`, **new**) | Passengers | Route turbulence | ? | ? | New passenger site; no data/API details found | https://heyturbulence.com/ , https://github.com/panshulbh16/heyturbulence-site |
| Ventusky, Zoom Earth, nullschool, RainViewer (live) | Public | – | – | – | (round 2) | https://www.ventusky.com/ , https://zoom.earth/ , https://earth.nullschool.net/ , https://www.rainviewer.com/api.html |
| SkyPath (live) | Airlines | Y / – | ADS-B/EDR | ? | (round 2) | https://skypath.io/ |

### C. Open source (GitHub search 2026-12-12: "gtg turbulence", "dafs gtg", "turbulence tiles", "icing tiles", "aviation weather tiles", "tilejson weather", "gtgn nowcast", "ifi icing", "turbulence forecast", "pirep", "clear air turbulence")

New hits: `gm2211/turbol` (above, found via web search, not GitHub search) and `Ox29Ba/serenair-meteo` (GFS turbulence-proxy tiles, round 2). Everything else is ML student projects, METAR/SIGMET viewers or LiveSectional LED maps. **No open project serves DAFS IFI icing as tiles, and none publishes TileJSON for any aviation-hazard layer.**

### This project

| Product | Turb | Ice | Adv./PIREP | Delivery | Hosting safety | OSS |
|---|---|---|---|---|---|---|
| **wogm `reactivate/M6` @ d2dcd9b** | DAFS GTG v4 EDR FL010–450, f000–018 | **DAFS IFI prob + severity FL010–300** | PIREP (half-hour windows), SIGMET, intl SIGMET, G-AIRMET GeoJSON | XYZ PNG z0–7, **TileJSON 3.0.0**, opt-in CORS, MapLibre/OL/Leaflet examples (SRI-pinned) | Run window, NOMADS/AWS/AWC budgets, single-flight, disk caps, per-client buckets, gzip, basic headers | MIT |

## Differentiation

**How unique is "embeddable NOAA aviation-hazard tiles" today? Honest answer: partly.**
- *Turbulence tiles from NOMADS GTG/GTG-N are no longer unique.* turbol does it (with GTG-N, which wogm has only planned). But turbol has no licence, it is an app rather than a tile API, and it documents no TileJSON or CORS. For a developer who wants to *embed* GTG legally, wogm is still the only open option found.
- *IFI icing tiles: still unique.* No free product, open project or NOAA service tiles IFI (turbol, Jetcalm and TWC GTG3 are turbulence-only; NOAA ArcGIS has no IFI layer).
- *TileJSON + CORS + copy-paste examples: unique in this niche*, but cheap to copy. It is a convenience, not a moat.
- *GTG-N (M4b):* AWC now shows GTGN in the GFA, and turbol tiles it. Adding it is catch-up for completeness, not a differentiator.
- *Verification (M7):* Jetcalm publishes scores for its own product, and turbol is starting PIREP calibration. Open **DAFS GTG and IFI** vs PIREP scores are still not published by anyone. **GTG-N must not be scored against PIREPs**, because SCN 26-46 says GTGN assimilates PIREPs; at most use it as an "analysis" reference.

**Already free elsewhere (duplicated here):** PIREP/SIGMET/G-AIRMET overlays (NOAA ArcGIS WMS/GeoJSON, AWC GFA); turbulence/icing display (GFA incl. GTGN, Windy Flight dangers, ForeFlight, Turbli, Flightradar24); 2 m temperature (everyone).

**Where it can win:** open, self-hosted, MIT **icing + turbulence tiles with a standard embedding contract**, plus honest open verification of DAFS GTG/IFI. **Where it can't:** consumer UX (Windy), passenger apps (Turbli, Jetcalm, turbol), authoritative briefing (AWC, ForeFlight), global coverage.

**Recommendation:** keep going. Lead the pitch with **icing**, which is the uniquely open piece. Make the hosted demo robust (M8c), then M7 (DAFS GTG + IFI only), and treat M4b as a parity feature.

## Build check

Machine: Windows 11, uv 0.13.13, Node 26.13.1, git 2.56.1, Chrome (headless, SwiftShader). Fresh clone of `origin/reactivate/M6` into `scratchpad/r3/wogm` (HEAD `d2dcd9b`, equal to the remote ref). Processes I started, all stopped by PID with `taskkill /T`: API server PIDs 33196 (defaults), 43612 (hardened config), 22332 (CORS + small cold bucket); static server PID 24572 (port 8002); Chrome PID 41756 (port 9333). Afterwards no listener remained on 8000/8002/9333. The real `data/` was only read (`ls`, `stat`) and copied twice into the scratchpad (`datacopy`, `prunecopy`); all pruning ran on `prunecopy`.

| # | Step | Result | Evidence |
|---|---|---|---|
| 1 | Clone + `uv sync --locked` | PASS | clone at `d2dcd9b`; sync installed 47 packages in 17.6 s (uvicorn 0.56.0, xarray 2026.12.0) |
| 2 | `ruff check .` / `ruff format --check .` | PASS | `All checks passed!` / `41 files already formatted` |
| 3 | `uv run --offline pytest -q` with `HTTP(S)_PROXY=http://127.0.0.1:9` | PASS | `315 passed, 3 skipped in 24.95s` (matches README) |
| 4 | Node tests | PASS | `node --test tests/web/` → `tests 16, pass 16, fail 0` |
| 5 | CI | PASS | `gh run view 48897927833`: success; windows-latest + ubuntu-latest success; headSha `d2dcd9b…` |
| 6 | README `uv run uvicorn wogm.app:app --port 8000` (empty data dir) | PASS | startup logs `CORS off …` and `TileJSON tile URLs use the request's scheme and Host header …` |
| 7 | README HTTP API block | PASS (note) | `/api/layers`: t2m (fhrs 0–48), gtg_edr 45 levels `edge_mask {"east":12}`, ifi_* 30 levels f1–18. `/api/runs/latest?source=dafs` → `2026121200` in **11.65 s cold** (discovery); gfs → `2026121118` 0.40 s. Tile `1/4/3/5 FL340` → 200 PNG 256×256 alpha (0,255), 0.83 s. TileJSON exactly as documented (run `2026121200`). `/api/pireps … fl=FL340` → 200, 4 windows, upstream 307 → 33 after the FL filter. `/api/advisories?type=isigmet` → 127 features |
| 8 | README example pages (same origin, CDP 1400×900) | PASS | `?layer=gtg_edr&level=FL340&fhr=1&overlays=pireps,sigmet&flfilter=1`: 28 tiles 200, panel "Run 2026-12-12 00Z · Valid Sat 2026-12-12 01:00 UTC", "PIREPs 35 · SIGMET 4", legend and attribution visible, no JS exceptions (only the config stub warning and `favicon.ico` 404). `ifi_sev … gairmet`, `t2m&fhr=24&panel=0` (panel collapsed) and `/examples/maplibre.html`: all 200, no exceptions |
| 9 | EMBEDDING.md cross-origin (API with `WOGM_CORS_ORIGINS=http://127.0.0.1:8002`; `python -m http.server 8002 --bind 127.0.0.1 -d web/examples`) | PASS | maplibre: TileJSON 200, 12 tiles 200, 0 CORS failures, status "…run 2026121200 … 4 SIGMET polygon(s)…", screenshot shows GTG FL340 and SIGMET polygons. openlayers: 20 tiles; leaflet: 12 tiles; `openlayers…&layer=ifi_prob&level=FL100&fhr=3`: "Icing probability (IFI) at FL100, +3 h" |
| 10 | Known issue: example `?layer=t2m` without `&fhr=` | CONFIRMED (documented, misleading) | maplibre: TileJSON **404**, **30 tile 404s**. Status line says "TileJSON not readable (HTTP 404); **CORS off for this origin?**", which is the wrong diagnosis. EMBEDDING.md warns about it; the code still defaults `fhr=1` for every layer |
| 11 | Abuse probes (huge/negative z/x/y, odd levels, run ids, traversal) | PASS | `x=99999999999999999999`, `z=8`, `x=-1`, `7/128/0` → 404 "tile out of range". `FL3400`, `FL0340`, `%00` → 404. `fl340` and `fhr=001` → 200 (normalised). `run=9999999999` → 400 (message leaks a strptime detail: `unconverted data remains: 999`, harmless). `..%2f`, `%2e%2e`, `/examples/../../wogm/app.py`, `/config.local.js` → 404. Non-finite bbox → 400. `type=../pirep` → 400. POST → 405 |
| 12 | Tile bucket 429 incl. invalid requests | CONFIRMED (by design, documented) | 900 parallel requests for the 404 tile `1/9/0/0` → `{404: 315, 429: 585}`, all 429 with `Retry-After: 1`. A valid tile is 200 again about 1 s later |
| 13 | Cold-field bucket 429 (`WOGM_COLD_TILE_PER_MIN=3`, on-disk fields, nothing upstream) | PASS | f6, f7, f8 → 200; f9, f10 → **429 `Retry-After: 20`** "too many cold-tile requests"; another client → 200 |
| 14 | 503 + Retry-After (`WOGM_NOMADS_PER_MIN=6`) | PASS (note) | 5 cold DAFS levels → 503 `Retry-After: 35` "NOMADS request budget (6/min) exhausted"; after it a single request → 200. **The budget was already used up by DAFS latest-run discovery** (HEAD probes) on the cold data copy |
| 15 | AWC global guard starvation | **FAIL (new finding)** | One client, 3 requests: `/api/pireps?bbox=-90,-180,90,180&age=6` (12 windows) and 2 other bboxes → 20 upstream GETs (the global 20/min guard); 2nd bbox → `200 count 0 incomplete:true`; 3rd → **503**. Then `/api/advisories?type=gairmet` → **503 with no `Retry-After`** `{"detail":"AWC request budget exhausted, retry in a minute…"}`. The per-client AWC bucket (30/min) is larger than the global guard (20/min), and the upstream cost per request depends on the client's bbox and age. The `incomplete` response is sent with `Cache-Control: public, max-age=300` |
| 16 | uvicorn proxy headers vs `WOGM_TRUST_PROXY=0` | **CONFIRMED (stronger than documented)** | From loopback with `WOGM_TRUST_PROXY=0`, after draining the bucket, `X-Forwarded-For: 203.0.113.8` gave a **fresh bucket** (`{404: 630, 429: 70}`), and the access log shows `203.0.113.8:0`. uvicorn 0.56 `ProxyHeadersMiddleware` (`forwarded_allow_ips` default `127.0.0.1,::1`) walks XFF right-to-left and takes the first untrusted entry. That is safe behind a proxy that **appends** (`$proxy_add_x_forwarded_for`, Caddy), but any loopback client or a pass-through proxy can pick its bucket regardless of `WOGM_TRUST_PROXY`. README says "read from the uvicorn source, not tested"; it is now tested |
| 17 | `WOGM_PUBLIC_URL` vs spoofed Host | PASS | With `https://tiles.example.org`: `Host: attacker.example` → `tiles` and `wogm:legend` on `https://tiles.example.org/…`. Without it: `attacker.example`, `attacker.example:443`, punycode, `[::1]:8000` are reflected (200, `public, max-age=300`); `evil.example/x`, `a@b`, `:99999` → 400. `X-Forwarded-Proto: https` from loopback switches the scheme; `X-Forwarded-Host` ignored; `X-Forwarded-Proto: javascript`/`ws` ignored |
| 18 | `WOGM_DOCS=0` | PASS | `/docs`, `/redoc`, `/openapi.json` → 404 |
| 19 | CORS on/off | PASS | Listed origin → ACAO + `expose-headers: X-WOGM-Run, Retry-After`, also on 404. `http://evil.example`, `null`, `http://127.0.0.1:8002.evil.example`, `HTTP://127.0.0.1:8002` → no ACAO. `/`, `/examples/common.js` → no CORS. Preflight GET → 200; DELETE or `x-api-key` header → 400. **`Vary: Origin` is sent even without an `Origin` header**, so shared caches are safe |
| 20 | gzip + headers | PASS (gaps) | gzip on `/api/pireps`, `/api/advisories`, `/`, `/main.js`; never on PNG; `nosniff` + `Referrer-Policy` everywhere incl. 404. No CSP, `X-Frame-Options`/`frame-ancestors` or HSTS (proxy job; README says so for CSP/TLS only). `/api/runs/latest` has no `Cache-Control` (documented) |
| 21 | GFS manifest pins "latest" | **CONFIRMED** | On a scratch copy of the real `data/` (manifest `gfs/2026121012/manifest.json`): `/api/runs/latest?source=gfs` → `2026121012` `"from":"manifest"` while discovery says `2026121118`. `/tiles/t2m/2026121118/…` → **404** "outside the served window (4 newest GFS 0.25° runs: 2026120918..2026121012)". The Leaflet example then labels the 37 h old analysis "Temperature 2 m, +0 h: run 2026121012, valid 2026-12-10T12:00Z". Documented as a caveat in the README |
| 22 | Prune CLI (scratch copy only) | PASS | `du`: tiles 12.4 MB, grib 54.6 MB. `WOGM_TILE_CACHE_MB=1 WOGM_GRIB_CACHE_MB=5 … prune` → `tiles 12.4 → 0.9 MB (deleted 891 files, 360 out-of-window/stale)`, `grib 54.6 → 4.1 MB (58 files, 20 out-of-window/stale)`; the 35 loose files at the data root (screenshots, JSON) were untouched. Bad env value → `ValueError: WOGM_TILE_CACHE_MB must be an integer, got 'abc'`. (Which runs survived phase 2 reflects mtimes reset by my `cp`, not a bug) |
| 23 | Secrets | PASS (note) | `git grep` for Google/GitHub/OpenAI key patterns and PEM headers: none at HEAD or in the working tree incl. untracked; no key pattern in `git log -p 139d6e6..HEAD`; no tracked `.env`/`config.local.js`/`.pem`/`.key`; `docs/img/embed-maplibre.png` has no text chunks or user paths. `googlemap.key` is still on disk (ignored, deleted key) |
| 24 | Docs vs code | PASS (minor) | Test counts (318/316, 315+3, Node 16), CI run id, settings table, status-code table, Cache-Control table and the CORS behaviour all match what I observed. Gaps: README 503 row should name the per-request AWC cost; README "uvicorn … not tested here" (now tested, row 16); EMBEDDING's t2m caveat documents a bug rather than fixing it; DAFS discovery can take about 12 s cold (not mentioned) |
| 25 | TileJSON validity | PASS (manual) | Required `tilejson`/`tiles` present, `bounds`/`center` well-formed, extra keys namespaced. No test validates against the official 3.0.0 JSON schema (round-2 acceptance said "validates") |
| 26 | Google Maps mode | **UNVERIFIED** | no key |
| 27 | Global-lock fix and out-of-domain short-circuit, re-measured live | **NOT RE-MEASURED** | covered by tests and WORKLOG M8a timings; I did not repeat the timing runs |

**Summary (27 rows): 19 PASS (several with notes), 4 known issues CONFIRMED (rows 10, 12, 16, 21), 1 FAIL (row 15, the AWC guard starvation), 1 UNVERIFIED (Google), 1 not re-measured.**

### Round-2 recommendations: status

| # | Round-2 recommendation | Status | Evidence |
|---|---|---|---|
| 1 | M5b UX: colours, collapsible panel, valid time, debounce, PIREP cap, edge mask, docs | **Done** ("> 400 PIREPs" still unobserved) | rows 7–8; README features; WORKLOG M5b/M5c |
| 2 | M8a hardening: per-key locks, domain short-circuit, run window, cache cap, per-client limits, gzip | **Done**, with gaps | rows 12–22. Gaps: AWC global guard starvation (row 15), manifest pin (row 21), proxy-header interplay (row 16), cold allowance vs NOMADS budget (below) |
| 3 | M6 embeddable API: CORS, Cache-Control, TileJSON, MapLibre/OL examples | **Done** | rows 9, 17, 19; schema validation not automated (row 25) |
| 4 | M7 verification of DAFS GTG/IFI | **Not started** (planned) | – |
| 5 | M4b GTG-N | **Not started** (next in plan) | – |
| 6 | M4 FL winds/temp | **Not started** | – |
| 7 | User actions: push, Maps key, delete `googlemap.key` | **Partly**: pushed and CI green; no key; file still on disk | row 5, row 23 |

### Public-hosting readiness, open items

| Open item (from the brief) | Verdict |
|---|---|
| uvicorn proxy headers vs `WOGM_TRUST_PROXY` | **Confirmed**: uvicorn already rewrites the client from loopback peers, so two independent rules decide the client address. Safe behind an appending local proxy; unsafe for loopback clients and pass-through proxies. In containers (M8) the peer is a bridge IP, uvicorn will not rewrite, and only `WOGM_TRUST_PROXY` applies |
| Routes without per-client limits | **Confirmed** as documented (`/api/layers`, legends, `/api/runs/latest`, static, docs, preflights). Low risk: no upstream I/O except discovery (cached, budgeted) |
| 503 without `Retry-After` | **Confirmed** for the AWC guard (row 15) and "latest unknown". The AWC case is reachable by one client in seconds |
| 400/404 still charge the tile bucket | **Confirmed, and correct**: it is documented ("valid or not"), and charging invalid requests is the safer choice |
| GFS manifest pins "latest" | **Confirmed** (row 21) |
| Example pages break for `?layer=t2m` without `&fhr=` | **Confirmed** (row 10), with a misleading CORS hint |
| **New:** per-client allowances larger than shared budgets | Default cold allowance 30 loads/min per client vs NOMADS 60 hits/min per process (a DAFS load is an idx GET plus a range GET when the idx is not cached), so one or two clients can push everyone else into 503. Same pattern for AWC (30/min per client vs 20/min global) |
| **New:** discovery uses NOMADS budget | Cold DAFS discovery took 11.65 s and, with a small budget, used it all up before any field was loaded (row 14) |

## Recommendations for next round (prioritized; each phrased as a candidate milestone)

1. **M8c — Hosting fixes before more layers (small, do first).**
   - (a) Make the AWC upstream cost independent of the client: always fetch a fixed CONUS (and world, for intl SIGMET) window set upstream, filter bbox/FL locally, and key the cache on window only. Send `Retry-After` on every 503, including the AWC guard and "latest unknown". Do not send `public` caching on `incomplete:true` responses.
   - (b) One rule for the client address: document or launch with `--no-proxy-headers` (or `--forwarded-allow-ips=""`) so only `WOGM_TRUST_PROXY` decides, or detect and warn at startup. Add a test that a loopback XFF is ignored when `WOGM_TRUST_PROXY=0`.
   - (c) GFS "latest": prefer discovery when it is newer than the manifest, or ignore manifests older than one cycle.
   - (d) Cap per-client cold loads below the shared budget (for example 10/min), or reserve budget headroom for discovery.
   - (e) Example pages: default `fhr` to the layer's first hour from `/api/layers` or TileJSON (omit `fhr`), and report HTTP errors as such, not as "CORS off?".
   - (f) Add `frame-ancestors`/`X-Frame-Options` for the front-end.
   - Acceptance: re-run rows 15, 16, 21 and 10 of this table. Expect `/api/advisories` 200 after 10 distinct-bbox PIREP calls, a loopback XFF that does not change the bucket, GFS latest = discovery, `?layer=t2m` loading tiles, and every 503 carrying `Retry-After`.
2. **M7 (re-scoped) — Open verification of DAFS GTG and IFI against PIREPs.** Unchanged otherwise, but **exclude GTG-N from PIREP scoring** (SCN 26-46: GTGN assimilates PIREPs), or report it only as a dependent "analysis agreement" figure with that caveat. This is still the one thing nobody publishes openly, for IFI and DAFS GTG alike. Benchmark wording against Jetcalm's method, and watch turbol's calibration work.
3. **M4b — GTG-N layer (parity, not a differentiator).** Still cheap and useful next to PIREPs, but AWC shows GTGN and turbol tiles it. Keep the header-walk design. Note the official facts: 51 levels, 100 ft to 50,000 ft, about 31 MB, jpeg2000 with bitmap. **Order change: M8c → M7 → M4b**, or M4b alongside M7 if M7's spike stalls.
4. **M8 — Ingest loop, configurable basemap, container.** Needed for a real public demo: the OSM basemap is still the default, and prefetching removes most cold loads, which would make item 1(d) mostly moot. In the container, set `--forwarded-allow-ips` deliberately.
5. **Positioning (docs, no code):** lead the README pitch with "open IFI icing + GTG turbulence tiles with TileJSON". Acknowledge turbol, Jetcalm and AWC GFA/GTGN in a "related projects" section.
6. **M4, M7x — keep last.** Wind/temp aloft and the global GFS diagnostic are widely available elsewhere.
7. **User actions:** optionally a referrer-restricted Maps key to verify Google mode; delete the local `googlemap.key`; decide the hosting target (container vs bare host), which settles item 1(b).

### Could not verify (this round)
- Google Maps mode (no key). The live re-timing of the M8a lock fix and the out-of-domain short-circuit (tests and WORKLOG only).
- PIREP counts above 400 per 2 h (quiet hour, 307 upstream in 2 h).
- turbol's deployed instance and its tile URL scheme, CORS and licence intent (repo only; "no licence" means GitHub's API reports none).
- HeyTurbulence/FlightNudge details (site live, no data or API documentation found). Whether Turbli or Flightradar24 changed features since round 2 (no announcements found). SkyVector and Garmin turbulence/icing layers.
- Whether Meteomatics or Tomorrow.io expose turbulence/icing as XYZ tiles; pricing for GribStream and TWC (as round 2).
- The ADS-B GTG-N upgrade the FAA mentioned (beta Aug–Sep 2026): shipped or not.
- GitHub search may miss unindexed projects (turbol was found only through web search).


---

# Round 2 (2026-12-10, archived)

# Evaluation (round 2, 2026-12-10)

Scope: branch `reactivate/M5` at `df83194` (M2, M2b, M3, M4a, M5), working tree clean. README/docs are current through M4a; M5 is documented only in `harness/WORKLOG.md`.
Web sources were checked on **2026-12-10**. "Live" means HTTP 200 from a generic-UA `curl -L` probe that day, unless noted otherwise.
Where a row says "(round 1)", the details come from the round-1 evaluation and only liveness was re-probed.

## Verdict

Worth continuing, for developers, self-hosters and aviation-weather researchers. As of 2026-12-10, no free or open product serves NOAA's 3 km **GTG turbulence and IFI icing as XYZ tiles**, and that is the project's one clear differentiator. The only tile/raster APIs for turbulence or icing are commercial (The Weather Company GTG3 Tiler, Meteomatics, Tomorrow.io WAFS premium). AWC offers no tile or WMS endpoint for GTG/IFI.
Other parts are no longer unique. NOAA's own ArcGIS service already serves PIREPs, SIGMETs, G-AIRMETs and CWAs as WMS and CORS-enabled GeoJSON. The MIT project **Jetcalm** (started 2026-11-23) already publishes free global GFS/WAFS turbulence grids with automated PIREP verification, which erodes the planned M7.
The build is healthy: 160 offline tests, ruff, a fresh clone and every README example pass, and the UI works interactively. Biggest gaps: the server is **not safe to expose** (a global download lock, unbounded run/cache downloads) and **not yet embeddable** (no CORS, no TileJSON), and M5 is undocumented.

## Similar products

Legend: Y = yes (sourced), – = not offered / not found in the cited source, ? = not verified, P = planned. "Hazard tiles?" = turbulence/icing (or advisories) delivered as XYZ/WMS/tile API.
All URLs below were checked on 2026-12-10.

### A. Turbulence/icing as a tile or grid API (the question for the new positioning)

| Product (live?) | Audience | Turb | Ice | Advisories / PIREP | Delivery | Coverage / res. | Pricing / access | OSS | Sources |
|---|---|---|---|---|---|---|---|---|---|
| **aviationweather.gov Data API** (live) | Devs | – | – | Y: PIREP, SIGMET, G-AIRMET, CWA, TCF (JSON/GeoJSON/XML) | REST only. **No gridded, image, tile or WMS endpoint** for GTG/IFI. "Cross-origin resource sharing is not permitted". 100 req/min, 400 entries max. Bulk cache files (e.g. `aircraftreports.cache.csv.gz`, updated each minute; probe 200) | US + worldwide SIGMET | Free | No | https://aviationweather.gov/data/api/ , https://aviationweather.gov/data/cache/aircraftreports.cache.csv.gz |
| **NOAA ArcGIS `aviation/awc_aviation_weather` MapServer** (live; **new to this table**) | GIS devs | Y (PIREP turbulence intensity/type only) | Y (PIREP icing only) | Y: PIREPs, CONUS SIGMET, International SIGMET, G-AIRMET, CWA, TCF, METAR/TAF | **WMS 1.3.0** (capabilities list CRS:84/EPSG:4326), ArcGIS export (PNG), query → GeoJSON/PBF. My probe got `Access-Control-Allow-Origin` echoed on the GeoJSON query. Updates every 10 min. **No GTG/IFI layer** | US/world | Free | No | https://mapservices.weather.noaa.gov/vector/rest/services/aviation/awc_aviation_weather/MapServer , https://mapservices.weather.noaa.gov/vector/services/aviation/awc_aviation_weather/MapServer/WMSServer?request=GetCapabilities&service=WMS |
| NOAA `raster` map services (live) | GIS devs | – | – | – | Folders: air_quality, climate, hazards, NDFD, obs, outlooks, precip, snow. Nothing aviation-specific at the top level | – | Free | No | https://mapservices.weather.noaa.gov/raster/rest/services |
| **NOMADS DAFS GTG v4 / IFI v2** (live; `dafs.20261209`, `dafs.20261210` only) | Devs | Y (EDR, CAT, MWT, CIT, 51 levels) | Y (prob, SLD, severity) | – | Raw GRIB2 + idx (no tiles) | CONUS 3 km (+AK IFI), f000–f018 hourly | Free | Public data | https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/ |
| **NOMADS GTG-N nowcast** (live; **new**) | Devs | Y (GTG nowcast) | – | – | Raw GRIB2 `gtgn.tHHMMz.3km.grib2`, about 28 MB each, every 15 min. No `.idx` listed | CONUS 3 km | Free | Public data | https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/ , https://testbed.aviationweather.gov/gtgn/ |
| **GribStream: NOAA DAFS GTG** (live; **new**) | Devs | Y (CATEDR, CITEDR, EDPARM, MWTURB, MXEDPRM) | – (on this page) | – | Data/Catalog API (JSON selectors, OpenAPI). Page does not mention tiles or PNG | "3 km CONUS GTG feed mirrored from NOMADS", 3-day archive | Not stated on the page. Third-party listings mention a free tier and "Pro Plan Starting at $9.90 Per Month" (unverified) | No | https://gribstream.com/models/dafsgtg , https://g2.com/products/gribstream/pricing |
| **The Weather Company GTG3 Turbulence Forecast** (live; **new**) | Airline / enterprise | Y (0–7 scale, FL010–FL500) | – (icing is in other TWC aviation packages) | – | **Tiler: 256×256 raster tiles (JSON-encoded)**; Featurizer: GeoJSON polygons/lines, tiled or native | Global 13 km, hourly to 3 days, refreshed every 6 h | API key, commercial (price not stated) | No | https://developer.weather.com/docs/openapi/gtg3-turbulence-forecast-2-0 , https://developer.weather.com/docs/aviation-enroute |
| **Meteomatics** (live) | Enterprise | Y (EDR, global, FL10–FL500) | Y | ? | Weather API (WMS not re-verified this round) | Global | Commercial; free-tier access to EDR not verified | No | https://www.meteomatics.com/en/api/available-parameters/weather-parameter/derived-weather-parameters-turbulence/ , https://www.meteomatics.com/en/aviation-industry/ |
| **Tomorrow.io** (live) | Enterprise | Y (WAFS EDR, "premium layer") | Y (WAFS icing) | Y (SIGMET layers in the Aviation Suite) | Weather Maps API tiles. Whether WAFS layers are exposed as tiles was not verified | Global | Premium: contact sales | No | https://support.tomorrow.io/hc/en-us/articles/16463183817876-WAFS-Data-Aviation-Premium-Layer , https://support.tomorrow.io/hc/en-us/articles/38328817932692-Aviation-Suite-Overview , https://docs.tomorrow.io/reference/get-map-tile |
| **Xweather Raster Maps** (live) | Enterprise | – | – | – | Raster tiles. The layer list has **no** turbulence, icing, SIGMET, AIRMET or PIREP layer (closest: `fjet-stream` 250 mb) | Global | Paid | No | https://www.xweather.com/docs/maps/layers |
| **OpenWeatherMap / MapTiler Weather / Google Weather maps** (all live) | Web devs | – | – | – | XYZ tiles / SDK / `ImageMapType` (round 1) | Global | Free tiers (round 1) | MapTiler SDK on npm | https://openweathermap.org/api/weather-map-2 , https://docs.maptiler.com/sdk-js/modules/weather/ , https://developers.google.com/maps/documentation/weather/weather-map |
| **SkyLink API** (live; **new**) | Devs | – | – | Y: PIREP, AIRMET/SIGMET, winds aloft as JSON | REST via RapidAPI | US / global SIGMET | "Free Trial by application" | Client samples MIT | https://github.com/SkyLink-API/aviation-weather-api |
| **SkyPath** (live; **new**) | Airlines, pilots | Y (observed + ADS-B + EDR + nowcast) | – | Y (turbulence PIREPs) | App, REST API and Web SDK | Global | Not found | No | https://skypath.io/ , https://docs.skypath.io/docs/ , https://apps.apple.com/us/app/id1504870778 |

### B. Map viewers (general and aviation)

| Product (live?) | Audience | Turb | Ice | SIGWX / adv. | PIREP | Aloft | Data | Map tech | Time anim. | Pricing | OSS | Sources |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Windy.com** (live) | Public, GA pilots | Y | Y | ? | ? | Y | "Flight dangers" layer (icing + turbulence + thunderstorms) on ECMWF 9 km, **free to all users**, level slider (default FL300) | Web map | Timeline | Free site + Premium. Map Forecast API has no turbulence layer (round 1) | No | https://www.windy.com/articles/43928 , https://www.windy.com/articles/43927 , https://api.windy.com/map-forecast/pricing |
| Ventusky, Zoom Earth, earth.nullschool, RainViewer, MSN maps, meteoblue (all live) | Public | meteoblue only (round 1) | meteoblue only | meteoblue SIGMET | – | nullschool, Ventusky | see round 1 | – | Y | Free / premium (round 1) | nullschool old code MIT | https://www.ventusky.com/ , https://zoom.earth/ , https://earth.nullschool.net/about , https://www.rainviewer.com/api.html , https://www.msn.com/en-us/weather/maps , https://www.meteoblue.com/en/weather/maps |
| **AWC GFA** (live) | US pilots | Y (GTG EDR) | Y | Y | Y | Y | NWS/AWC | Web map | Y | Free | No | https://aviationweather.gov/gfa/ , https://aviationweather.gov/gfa/help/?page=turb |
| **AWC WAFS / SigWx** (live; `/wifs/faq.html` cited in round 1 now 404, `/wifs/` 200) | Intl ops | Y (global) | Y (global) | Y | – | Y | WAFC | Web map + static display PNGs | Y | Display free; grids via WIFS account | No | https://aviationweather.gov/wafs/ , https://aviationweather.gov/sigwx/help.html , https://aviationweather.gov/wifs/ |
| **Jetcalm** (live; **new**, repo created 2026-11-23) | Airline passengers | Y (global, 0.5°) | – | – | Y ("turbulence tracker", last 3 h of PIREPs) | – | WAFS display PNGs decoded back to EDR (6–48 h) + GFS 0.5° Ellrod TI1 quantile-mapped to WAFS (54–120 h) | Static files on GitHub Pages (custom byte grid, **not** XYZ PNG) | Hourly builds | Free | **Yes: MIT** (`JuicyPasta/jetcalm-data`), with **automated PIREP verification every 6 h** | https://github.com/JuicyPasta/jetcalm-data , https://jetcalm.app/turbulence-map/ |
| **Turbli** (live) | Passengers | Y (GTG + Met Office) | – | – | – | Y | NOAA GTG, UKMO, GFS | Web map | ? | Free + paid app (round 1) | No | https://www.turbli.com/ |
| **ForeFlight** (live) | Pilots (EFB) | Y (US on **NOAA DAFS 3 km**) | Y | ? | ? | Y | DAFS + vendor | Native app | Y | Paid (Essential+) | No | https://foreflight.com/enhancements/enhanced-us-icing-turbulence-map-layers |
| **Flightradar24** (live; **new**) | Enthusiasts, business | Y (in-cloud turbulence, CAT) | Y | ? | – | – | Not named in the snippet | Web map | 3-h blocks to 36 h | **Business** subscription (free for ADS-B feeders). Blog returned 403 to the fetcher, so this comes from a search snippet | No | https://www.flightradar24.com/blog/inside-flightradar24/new-icing-and-turbulence-forecast-layers-now-available-on-flightradar24-com/ |
| SkyVector, Garmin Pilot (live) | GA pilots | – / ? | – / ? | Y | Y (Garmin) | ? | FAA/NWS | Chart tiles / native | ? | Free / paid (round 1). Round-1 Garmin product URL `garmin.com/en-US/p/pilot-app` now 404; App Store listing 200 | No | https://skyvector.com/ , https://apps.apple.com/us/app/garmin-pilot/id340917615 |

### C. Open-source projects (GitHub search `gh search repos`, 2026-12-10)

| Project | What it does | License | Last push | Aviation layers | Source |
|---|---|---|---|---|---|
| **`JuicyPasta/jetcalm-data`** (new) | Hourly GitHub Actions: WAFS images + GFS → global 0.5° turbulence byte grids; PIREP scoring every 6 h, published in `docs/verification.md` (e.g. 2026-11-25: 2694 reports matched, 53 % agreed) | MIT | 2026-12-10 | Turbulence (global), PIREPs | https://github.com/JuicyPasta/jetcalm-data |
| `Ox29Ba/serenair-meteo` (new) | GFS 0.5° → shear/jet/CAPE/gust as 30°×30° binary tiles, every 6 h | none stated | 2026-12-10 | Turbulence proxies | https://github.com/Ox29Ba/serenair-meteo |
| `cyanheads/aviation-weather-mcp-server` (new) | AWC METAR/TAF/PIREP/SIGMET/CWA via MCP (text/JSON, no map) | Apache-2.0 | 2026-12-06 | PIREP, SIGMET | https://github.com/cyanheads/aviation-weather-mcp-server |
| `danielgutfrajnd-cmd/gtg-proxy` | "GTG turbulence proxy", 20 KB repo, README one line | none | 2026-01-05 | ? | https://github.com/danielgutfrajnd-cmd/gtg-proxy |
| `open-meteo/weather-map-layer`, `weatherlayers/weatherlayers-gl`, `developmentseed/titiler`, `blaylockbk/Herbie`, `cambecc/earth` | As round 1 (all live) | GPL-2.0 / MPL-2.0 / MIT / MIT / MIT | – | – | https://github.com/open-meteo/weather-map-layer , https://github.com/weatherlayers/weatherlayers-gl , https://github.com/developmentseed/titiler , https://github.com/blaylockbk/Herbie , https://github.com/cambecc/earth |
| Searched, none found | "dafs gtg", "turbulence tiles", "nomads tiles", "grib tile server", "icing turbulence map", "graphical turbulence guidance": **no open project serving DAFS GTG/IFI as XYZ tiles** | – | – | – | (GitHub search 2026-12-10) |

### This project

| Product | Audience | Turb | Ice | Adv. | PIREP | Aloft | Delivery | Coverage | Time | Pricing | OSS |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **wogm (`reactivate/M5` @ df83194)** | Devs, self-hosters, aviation-wx researchers | **Y: DAFS GTG v4 EDR, FL010–FL450** | **Y: DAFS IFI prob + severity, FL010–FL300** | Y (US SIGMET, intl SIGMET, G-AIRMET as GeoJSON) | Y (GeoJSON, ±2000 ft FL filter; 400 cap) | P (M4) | **XYZ PNG z0–7** + JSON legends + GeoJSON; Leaflet/OSM default, Google optional (unverified). No CORS, no TileJSON | CONUS 3 km (DAFS), global 0.25° (GFS t2m) | Slider f000–f018 hourly (DAFS), f000–f048 3-hourly (GFS) | Free, self-host | **Yes, MIT** |

## Differentiation

**Re-verified answer to the key question.** No free or open product or API found on 2026-12-10 offers GTG or IFI (or any turbulence/icing grid) as **XYZ tiles or a tile API**:
- AWC: the Data API has no gridded/image/tile/WMS endpoints and forbids CORS (https://aviationweather.gov/data/api/). The NOAA ArcGIS AWC service has WMS, but only for PIREPs, SIGMETs, G-AIRMETs, CWAs, TCF and METAR/TAF; it has no GTG or IFI layer (https://mapservices.weather.noaa.gov/vector/rest/services/aviation/awc_aviation_weather/MapServer). The GFA and WAFS pages are displays. Jetcalm's README shows the WAFS display draws from static `…_m.png` images, not a tile service (https://github.com/JuicyPasta/jetcalm-data).
- Commercial tile/raster APIs for turbulence exist: TWC GTG3 Tiler (https://developer.weather.com/docs/openapi/gtg3-turbulence-forecast-2-0), Meteomatics EDR, and Tomorrow.io's WAFS premium layer.
- Free grids exist only as raw GRIB2 (NOMADS DAFS, GTG-N), a point/JSON API (GribStream, pricing unclear), or a custom global byte grid (Jetcalm).

**What already exists for free and is duplicated here:**
- *PIREP + SIGMET/G-AIRMET overlays (M5):* the AWC GFA shows them (https://aviationweather.gov/gfa/). NOAA's ArcGIS service serves them as WMS plus CORS-enabled GeoJSON (probe 2026-12-10), so any MapLibre/Leaflet/OpenLayers developer can overlay them without this server. wogm's added value here is small: FL filtering, hazard categorisation, caching and stale fallback.
- *Turbulence/icing display:* AWC GFA, Windy "Flight dangers" (free, ECMWF, https://www.windy.com/articles/43928), ForeFlight (DAFS), Flightradar24 Business, Turbli, Jetcalm.
- *Global GFS-derived turbulence plus PIREP verification (planned M7):* **Jetcalm already does this openly** (MIT). It computes GFS Ellrod TI1 calibrated to WAFS and publishes automated PIREP scores every 6 h (https://github.com/JuicyPasta/jetcalm-data). M7 as written would duplicate it at lower maturity.
- *2 m temperature:* everyone (round 1).

**Where wogm can still win:**
1. **CONUS DAFS GTG + IFI as standard XYZ tiles, self-hosted, MIT.** This is the one capability nobody offers for free (see above). It is also the source ForeFlight switched to in 2026 (https://foreflight.com/enhancements/enhanced-us-icing-turbulence-map-layers). Icing in particular has no open tile equivalent anywhere: Jetcalm and TWC GTG3 are turbulence-only.
2. **Verification of the official 3 km products against PIREPs** (DAFS GTG and IFI, by flight level and hour, over CONUS). Jetcalm verifies its own 0.5° WAFS/GFS product; nobody publishes open DAFS GTG/IFI-vs-PIREP scores. wogm already has the parts: DAFS ingest, the PIREP client and the FL matcher.
3. **Developer ergonomics:** a single `uv run` service, per-layer JSON legends, layer/level/fhr metadata and a provider-neutral front-end. This only pays off once the API is actually embeddable: CORS, TileJSON, examples for MapLibre/OpenLayers.
4. **New free data not yet tiled by anyone:** GTG-N 15-minute 3 km nowcast on NOMADS (https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/).

**Where it cannot win:** consumer UX (Windy, Flightradar24); passenger turbulence apps (Turbli, Jetcalm, SkyPath); authoritative briefing (AWC, ForeFlight, Garmin); global turbulence coverage of WAFS quality (WAFS grids need WIFS; Jetcalm already decodes the display); and PIREP/SIGMET-only overlays (NOAA WMS).

**Recommendation:** re-activation remains worth it, but **narrow the pitch** to "open, self-hosted NOAA 3 km turbulence and icing tiles (GTG, IFI, GTG-N) plus PIREP verification of those products". Drop or shrink the global GFS-diagnostic M7, or reframe it as a benchmark against Jetcalm's open method. Do not invest in more generic overlays. Before showing it publicly, fix the exposure risks and add CORS/TileJSON so developers can actually embed it.

## Build check

Machine: Windows 11, uv 0.13.13, Node 26.13.1, Chrome 158 (headless). The README says port 8000; per instructions I ran the **same command on port 8001** from a **fresh clone of `df83194`** in the scratchpad, with an empty `data/`. That one server (PID tree 23588 → 37160) and one headless Chrome (PID 15752, fresh `--user-data-dir`) were the only processes I started, and both were stopped by PID afterwards. Nothing was listening on 8000/8001 before.

| # | Step | Result | Evidence |
|---|---|---|---|
| 1 | Prerequisite uv | PASS | `uv 0.13.13 (f213d1e48 2026-12-04 x86_64-pc-windows-msvc)` |
| 2 | `uv sync` (README) and `uv sync --locked` (working tree) | PASS | `Resolved 48 packages … Checked 47 packages`, exit 0 (both) |
| 3 | `uv run ruff check .` / `ruff format --check .` | PASS | `All checks passed!` / `34 files already formatted` |
| 4 | `uv run pytest -q` | PASS | `160 passed in 3.18s` |
| 5 | Fresh clone → `uv sync --locked` → `uv run --offline pytest -q` with `HTTP(S)_PROXY=http://127.0.0.1:9` | PASS | sync exit 0; `160 passed in 5.00s`. `git ls-files --eol`: 362 `i/lf`, 7 `i/-text`, 1 `i/none`, no CRLF |
| 6 | `uv run uvicorn wogm.app:app --port 8001` | PASS (port 8001) | `Uvicorn running on http://127.0.0.1:8001` (default bind 127.0.0.1) |
| 7 | README API examples | PASS | `/api/layers`: 4 layers (t2m 17 fhrs α0.6; gtg_edr 45 levels f0–18 α0.7; ifi_prob/ifi_sev 30 levels f1–18 α0.7). `/api/runs/latest?source=dafs` → `2026121022` (discovery, 0.63 s); `?source=gfs` → `2026121018` |
| 8 | README tile example `/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340` (cold) | PASS | `200 image/png 1.06 s`, alpha `(0, 255)`, 6180 px ≥ light |
| 9 | DAFS rules | PASS | Out-of-domain 4/8/8 → 200, alpha `(0, 0)`. `ifi_prob` f000 → 404 `{"detail":…}`. `ifi_prob`/`ifi_sev` f001 FL100 → 200 (4140/4167 px). `t2m` f024 → 200 (1.75 s cold). Old DAFS run `2026120100` → 404 "not found on NOMADS". Future GFS `2030010100` → 404 |
| 10 | Static, config, docs | PASS (nit) | `/`, `/main.js`, `/overlays.js`, `/style.css`, `/img/pirep-turb-severe.svg`, `/docs`, `/openapi.json` → 200; `/config.js` stub with `MAP_PROVIDER: ""`; `/favicon.ico` 404 |
| 11 | M5 API (WORKLOG "How to run"; not in README) | PASS | `/api/pireps?bbox=20,-130,55,-60&age=2` → 200, 400 features, `truncated: true`, 0.39 s; repeat `/api/pireps` → `cached: true`, 0.01 s; `?fl=FL340` → 71. `/api/advisories?type=sigmet|isigmet|gairmet` → 3 / 153 / 44 features; repeat isigmet cached |
| 12 | One upstream request per endpoint per 5 min | PASS | Server log: one `AWC upstream GET` per endpoint, then `AWC cache hit … (age 1 s)` lines |
| 13 | Input validation | PASS | `bbox=1,2,3` → 400; `age=99` → 400; `age=abc` → 422; `fl=FL9999` → 400; `bbox=nan,…` → 400; `type=metar` → 400; `/tiles/..%2f..%2fx/…` → 404; `?level=../../` → 404 "level not available" |
| 14 | UI initial load (CDP, 1400×900) `?layer=gtg_edr&level=FL340&fhr=1` | PASS | Panel "DAFS run 2026-12-10 22Z", f001, "Valid Thu 2026-12-10 23:00 UTC", opacity 70 %, binned legend, DAFS attribution. No JS exceptions; only console line is the config stub warning |
| 15 | Drag forecast slider (real mouse events) | PASS (with issue) | f001 → f013, URL `fhr=13`, valid time updated. **Each intermediate hour requested tiles** (f2, 3, 5–10, 12, 13). The browser aborted 56 tiles per hour, but **the server still downloaded each field**: after the session, `data/dafs/2026121022/` held `gtg_EDPARM_FL340_f001…f016` (≈1.06 MB each). There is no debounce |
| 16 | Arrow keys | PASS | Slider focused: ArrowRight → f014 (native). After clicking the map: →, →, ← → f015. 30× ← clamps at f000, then PageUp → f001 |
| 17 | Opacity slider | PASS | 20 % → tile layer `style.opacity = 0.2` |
| 18 | Layer switching | PASS (with issues) | gtg FL340 → ifi_prob FL100 (FL340 not offered) → t2m (level row hidden, GFS run, GFS attribution) → ifi_sev → gtg_edr (**stays on FL100**, not its default FL340). **Opacity is kept at 20 % across all switches** (not reset to the layer `alpha`). **Valid time drifts**: gtg f001 (valid 23:00Z, DAFS 22Z run) → t2m f000 (valid 18:00Z, GFS 18Z run), because the fhr index is kept, not the valid time |
| 19 | Level change | PASS | FL300 → URL `level=FL300`, new tiles |
| 20 | Overlay toggles (real clicks) | PASS | PIREPs → 237 icons + 163 dots, "PIREPs 400 (AWC limit, newest only)", AWC attribution added. FL filter → 71 (51 icons + 20 dots), `flfilter=1`. SIGMET/Intl/G-AIRMET → "SIGMET 3 · Intl SIGMET 153 · G-AIRMET 44". Untick PIREPs + switch to t2m keeps the advisories; `flfilter=1` stays in the URL although the filter is disabled (nit). Reload with `?overlays=pireps,sigmet,gairmet` restores the toggles |
| 21 | Popups | PASS (with issue) | A real click on a marker opens "PIREP · B738 · FL330 / Observed … / Turbulence LGT CONT CAT FL330–FL350 / raw". Popups of markers next to the panel overlap it by only 4–5 % (popup centre still visible, close button at the panel edge). The real problem is **markers hidden under the panel and unclickable**: 2 at 1400×900, **29 at 1280×720**, **65 at 390×844**. The panel is 441×386 px (14–18 % of the screen; 48 % on a phone) and cannot be collapsed. On a phone the disclaimer overlaps the attribution |
| 22 | Known issue: PIREP vs GTG colours | CONFIRMED | Screenshot: GTG legend light-blue/yellow/**orange = severe**/magenta. PIREP icons green/**orange = moderate**/red. Dense PIREP icons (22 px) also hide the GTG field they are meant to verify |
| 23 | Known issue: field-cache lock blocks during downloads | CONFIRMED | A new tile of an already-loaded GTG field normally takes 0.025–0.031 s. Started 0.15 s after a cold download, it took **0.62 / 0.62 / 0.55 s** (three runs), finishing together with the cold request (0.70–0.78 s). `get_field` holds the global `_lock` across `load_field`, and upstream timeouts are 30 s (GFS) / 60 s (DAFS) per operation |
| 24 | Known issue: out-of-domain tiles still load the DAFS field | CONFIRMED | `/tiles/gtg_edr/latest/2/4/8/8.png?level=FL300` (Africa) → 200 transparent in 0.48 s, and `gtg_EDPARM_FL300_f002.grib2` (1,063,504 B) was downloaded |
| 25 | Known issue: 400-PIREP cap | CONFIRMED | 2 h CONUS request: 400 reports spanning only 22:04–23:37Z (≈93 of 120 min). AWC's bulk `aircraftreports.cache.csv.gz` (updated each minute) is reachable (200); Jetcalm splits windows to stay under the cap |
| 26 | Google Maps mode | **UNVERIFIED** | No key. Code review only: `Data` layers, shared `InfoWindow`, attribution control; `dashArray` is not supported by `Data` (G-AIRMET dashes lost) |
| 27 | CI on GitHub | **UNVERIFIED** | `git ls-remote --heads origin` lists only `main`; `gh run list` is empty (branch never pushed) |
| 28 | Arbitrary historic run download | PASS (works) / security finding | `/tiles/t2m/2024060100/0/0/0/0.png` → 200 in 0.84 s and created `data/gfs/2024060100/` |
| 29 | Secrets scan | PASS (note) | `git grep -E "AIza[0-9A-Za-z_-]{35}"` at HEAD and in the working tree incl. untracked → exit 1. No key pattern in any commit `e07fcfc..HEAD`. No `private_key`/PEM/`ghp_`/`sk-` hits outside the round-1 prose. No tracked `.key`/`.env`/`config.local.js`/`.pem`. `googlemap.key` is still on disk locally (git-ignored, 41 B); `web/config.local.js` absent |
| 30 | README/docs current | **FAIL (doc gap, as expected)** | README feature row "Live PIREPs + SIGMET … overlays (M5) — Planned"; "Offline test suite (123 tests)" (actual 160); `/api/pireps`, `/api/advisories`, `?overlays=`/`flfilter=` and `.gitattributes` are undocumented; README row "slider/keys not exercised interactively" is now verified (rows 15–16). `docs/DEVELOPMENT.md` "123 tests"; `docs/DATA_SOURCES.md` "planned M5" ×4; `docs/LEGACY.md` "PIREPs + verification — Not started"; `CHANGELOG.md` lists M5 as planned |

**Summary (30 checks): 23 PASS (one on substitute port 8001; 6 of them with issues or notes: rows 10, 15, 18, 21, 28, 29), 4 generator-reported issues CONFIRMED (rows 22–25), 1 FAIL (row 30, the M5 docs gap: a doc issue, not a build failure), 2 UNVERIFIED (Google mode, CI).** Everything runnable without a key works as the WORKLOG describes.

**Additional findings (not reported by the generator):**
- **GTG eastern-boundary artifact.** In the DAFS 22Z f001 FL340 field the easternmost columns are ≥ light (EDR ≥ 0.15) at 45 % (col −1), 31 % (−6) and 9 % (−10), against 1–4 % from col −15 inward. This shows as a thin light-blue line off Nova Scotia (UI screenshot). FL300: 39 % at the edge vs 8–14 % inside. At f010 the effect is gone. It is likely an upstream boundary effect, so consider masking about 10 edge cells.
- **No CORS headers** on `/api/*` or `/tiles/*`, and no `Cache-Control` on `/api/pireps`/`/api/advisories`. Tiles work in `<img>`-based Leaflet from any origin. GeoJSON from another origin is blocked. MapLibre GL raster sources normally also need CORS because tiles become WebGL textures (not tested).
- **No gzip:** `/api/pireps` sends 231 KB of uncompressed JSON per request.

**Security posture for an eventual public deployment (findings only):**
1. **Unbounded upstream downloads (high).** Any well-formed `run` is accepted. One request per (run, fhr, level) costs about 1 MB of upstream traffic plus disk. GFS runs come from AWS's multi-year archive (2024 run verified). DAFS has about 48 hourly runs × (19 fhrs × 45 GTG levels + 2 × 18 × 30 IFI) ≈ 93,000 records ≈ 90 GB inside NOMADS's 2-day window. NOMADS throttles heavy clients (PLAN risk "NOMADS throttling"), so abuse would get the host's IP blocked for every user.
2. **Unbounded disk tile cache (high).** z0–z7 is 21,845 tiles per (layer, run, fhr, level), and there is no pruning. Expired runs are kept forever.
3. **Global lock → trivial DoS (high).** Every field download holds one process-wide lock (row 23) for up to 30–60 s per upstream operation. A few cold requests per second stall all tile rendering and tie up the worker thread pool.
4. **Out-of-domain tiles trigger downloads (medium).** This multiplies item 1 and is cheap to fix with a bbox check.
5. **AWC proxy (low–medium).** It is well guarded: endpoint allow-list, 5 min TTL, 64-entry cache, 20 upstream/min global budget, bbox rounded to whole degrees, `age` 1–6, stale fallback up to 1 h. Remaining risk: anyone can spend the global 20/min budget with distinct bboxes (whole-degree boxes give thousands of keys), and legitimate users then get stale data and, after 1 h, 503. There is no per-client limit.
6. **Input validation (good).** Layer/level/fhr allow-lists, `\d{10}` run plus cycle check, z/x/y bounds, Pydantic ints; traversal probes return 404. Popups use `textContent` (no HTML injection from report text). Leaflet is loaded with SRI. Default bind is 127.0.0.1.
7. **Other.** No rate limiting, no CSP/security headers, and `/docs` exposed (fine for local use). The OSM tile policy still forbids heavy use (round 1). `web/` is mounted at `/`, so `web/config.local.js` is also served directly. That is by design: the Maps key is browser-public and must be referrer-restricted.

## Recommendations for next round (prioritized; each phrased as a candidate milestone)

1. **M5b — Verification-overlay UX fixes plus the M5 docs.** (a) Align PIREP colours with the GTG/IFI bins (same hue = same category), or switch PIREP icons to a distinct shape-only scheme. Make icons smaller or outlined so the field stays visible. (b) Make the panel collapsible, or move the overlay fieldset into its own collapsible box, so it hides less of the map. (c) Keep the **valid time** (not the fhr index) when switching layers, and show both run and valid time. (d) Debounce the slider: update the tile URL on `change` or after about 250 ms idle. (e) Lift the 400-PIREP cap by splitting the window (for example 4 × 30 min, still cached and inside the 20/min budget) or by reading AWC's `aircraftreports.cache.csv.gz`. (f) Mask the GTG eastern-boundary cells. (g) The documenter updates README/CHANGELOG/docs for M5 (endpoints, URL parameters, test count 160, `.gitattributes`). Acceptance: the PIREP and GTG legends share colours per category; a 2 h CONUS request returns more than 400 reports, or `metadata.window` covers the full 2 h; a CDP drag f001→f013 downloads ≤ 2 DAFS fields; README has no "Planned" for M5.
2. **M8a (pulled forward) — Concurrency and exposure hardening.** Replace the global `_lock` with per-key single-flight locks. Add a domain-bbox short-circuit for DAFS tiles (no download outside CONUS). Restrict explicit runs to the latest N per source (404 otherwise). Cap the tile/GRIB disk cache with pruning. Add a per-client request limit on `/tiles` and `/api/pireps`, plus GZip. Acceptance: a warm-field tile served during a cold download takes < 100 ms; `/tiles/gtg_edr/latest/2/4/8/8.png` creates no file under `data/dafs/`; `/tiles/t2m/2024060100/…` → 404; tests cover each item.
3. **M6 (new) — Embeddable tile API for developers.** Opt-in CORS (`WOGM_CORS_ORIGINS`), `Cache-Control` on GeoJSON, a TileJSON 3.0 document per layer/level/fhr (`/tilejson/{layer}.json?level=&fhr=`), and documented URL templates. Add minimal example pages for MapLibre GL and OpenLayers next to Leaflet. Acceptance: a MapLibre example served from another origin shows `gtg_edr` FL340 and the SIGMET GeoJSON in headless Chrome; the TileJSON validates. This turns the one unique capability (open GTG/IFI tiles) into something developers can use.
4. **M7 (re-scoped again) — Open verification of DAFS GTG and IFI against PIREPs.** Match PIREPs (±1 h, ±2000 ft, nearest 3 km cell or 3×3 max) to DAFS GTG EDR and IFI severity/probability. Publish daily contingency tables (POD/FAR/CSI at light/moderate thresholds) as JSON and a small "verification" page. Use Jetcalm's published method and limits (https://github.com/JuicyPasta/jetcalm-data) as the benchmark. Keep the global GFS diagnostic only as an optional, clearly labelled comparison, since Jetcalm already offers an open global GFS/WAFS product. Acceptance: `python -m wogm.verify --date <inside NOMADS retention>` writes `data/verify/<date>.json` with counts and scores for GTG and IFI; the WORKLOG reports the numbers honestly.
5. **M4b (new) — GTG-N 15-minute nowcast layer.** Ingest `nomads…/gtgn/prod/gtgn.YYYYMMDD/HH/gtgn.tHHMMz.3km.grib2` (about 28 MB per file; no `.idx` seen, so verify the records and range strategy first) as a `gtgn_edr` layer at the latest 15-minute time. It is cheap given the M4a sampler, it is free data nobody tiles, and it pairs naturally with live PIREPs. Acceptance: `/api/layers` lists `gtgn_edr` with levels; a z4 CONUS tile returns 200 with alpha > 0 in non-quiet weather (or UNVERIFIED in quiet weather).
6. **M4 (unchanged, lowest) — FL winds/temperature from GFS.** Free everywhere (Windy, nullschool, AWC); do it only as context under the hazard layers.
7. **User actions (not milestones).** Push `reactivate/M5` (or merge to `main`) so CI runs on Ubuntu and Windows; optionally provide a referrer-restricted Maps key to verify Google mode; delete the local `googlemap.key`.

### Could not verify (this round)
- Google Maps mode (no key) and the CI run (branch not pushed).
- Pricing and free-tier contents for GribStream (pricing page 404; only third-party listings), Meteomatics (whether a free account includes EDR/icing), Tomorrow.io WAFS layer (contact sales), TWC GTG3, SkyPath, Flightradar24 Business (blog 403 to the fetcher; details from a search snippet).
- Whether Meteomatics or Tomorrow.io expose turbulence/icing as **tiles** (as opposed to grid/point API); whether the NOAA ArcGIS WMS accepts EPSG:3857 requests (capabilities list only CRS:84/EPSG:4326).
- GTG-N file contents (records, levels, whether byte ranges work without an `.idx`).
- Whether the GTG eastern-edge band is a documented property of DAFS GTG or a transient; only two runs/levels were inspected.
- MapLibre's CORS requirement for raster tiles was reasoned from how WebGL textures work, not tested.
- Windy's "Flight dangers" details and Flightradar24 tier details come from search summaries of their own pages; GitHub search may miss unindexed or private projects.


---

# Round 1 (2026-12-09, archived)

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
