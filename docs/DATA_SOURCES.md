# Data sources and third-party services

"Used" means the current code calls the source. "Planned" means only the plan
mentions it.

| Source | URL | Used by | Status |
|---|---|---|---|
| NOAA GFS on AWS Open Data | `https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.fFFF[.idx]` | `wogm/gfs.py` (primary) | Used |
| NOAA NOMADS GFS GRIB filter | `https://nomads.ncep.noaa.gov/cgi-bin/filter_gfs_0p25.pl` | `wogm/gfs.py` (fallback) | Used |
| NOAA/NWS DAFS GTG v4 (turbulence, CONUS 3 km) | `https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/dafs.YYYYMMDD/dafs.tHHz.gtg.3km.conus.fFFF.grib2[.idx]` | `wogm/dafs.py` (`gtg_edr`) | Used |
| NOAA/NWS DAFS IFI v2 (icing, CONUS 3 km) | `.../dafs.YYYYMMDD/dafs.tHHz.ifi.3km.conus.fFFF.grib2[.idx]` | `wogm/dafs.py` (`ifi_prob`, `ifi_sev`) | Used |
| NOAA/NWS DAFS IFI v2 (icing, Alaska 3 km) | `.../dafs.YYYYMMDD/dafs.tHHz.ifi.3km.ak.fFFF.grib2[.idx]` | `wogm/dafs.py` CLI (`--product ifi_ak`) | Ingest only, no layer |
| NOAA/NWS GTG-N nowcast (turbulence, CONUS 3 km, every 15 min, no `.idx`) | `https://nomads.ncep.noaa.gov/pub/data/nccf/com/gtgn/prod/gtgn.YYYYMMDD/HH/gtgn.tHHMMz.3km.grib2` | — | Planned (M4b) |
| AWC GFA turbulence help (EDR thresholds) | `https://aviationweather.gov/gfa/help/?page=turb` | `wogm/layers.py` (`gtg_edr` bins, cited in a comment) | Reference |
| GRIB2 code tables 4.2-0-19 and 4.228 (NCEP) | `https://www.nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/` | `wogm/layers.py`, `wogm/dafs.py` (parameter numbers, severity codes) | Reference |
| OpenStreetMap standard tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | `web/main.js` (Leaflet mode), `web/examples/common.js` | Used (default; development use only) |
| Leaflet 1.9.4 via unpkg (SRI-pinned) | `https://unpkg.com/leaflet@1.9.4/dist/` | `web/main.js`, `web/examples/leaflet.html` | Used (default) |
| MapLibre GL JS 6.22.0 via unpkg (SRI-pinned) | `https://unpkg.com/maplibre-gl@6.22.0/dist/` | `web/examples/maplibre.html` | Used (example only, M6) |
| OpenLayers 10.11.0 via unpkg (SRI-pinned) | `https://unpkg.com/ol@10.11.0/` | `web/examples/openlayers.html` | Used (example only, M6) |
| Google Maps JavaScript API | `https://maps.googleapis.com/maps/api/js` (dynamic `importLibrary` loader, `v=weekly`) | `web/main.js` (Google mode) | Used when configured; **UNVERIFIED in a browser** |
| AWC Data API: PIREPs, US SIGMETs, international SIGMETs, G-AIRMETs | `https://aviationweather.gov/api/data/{pirep,airsigmet,isigmet,gairmet}?format=json` | `wogm/awc.py` (`/api/pireps`, `/api/advisories`) | Used (M5, M5c) |

## DAFS details

DAFS (Domestic Aviation Forecast System) files sit **flat** in one directory per
day (no `HH/` subdirectory). `wogm` never downloads a whole file. It reads the `.idx` inventory and
fetches one record (one variable on one level) with an HTTP Range request.

| Product | Cycles | Forecast hours | File size | Records used |
|---|---|---|---|---|
| GTG v4 CONUS | hourly | f000–f018 | ~157 MB (205 records) | `EDPARM` (combined EDR) per level; also available via the CLI: `CATEDR`, `MWTURB`, `CIT` (`parmcat=19 parm=50`), `MXEDPRM` (column max, `--column`) |
| IFI v2 CONUS | hourly | **f001–f018** (no f000) | ~30 MB (180 records) | `ICPRB` (probability 0–1), `ICESEV` (`parmcat=19 parm=37`, codes 0–4); `SIPD` via the CLI only |
| IFI v2 Alaska | every 3 h | f001–f018 | — | CLI only |

- Grid (verified 2026-12-10): CONUS Lambert conformal 1799 × 1059, 3 km,
  LaD = Latin1 = Latin2 = 38.5°, LoV = 262.5°, sphere R = 6371229 m. Alaska polar
  stereographic 1299 × 919, 3 km, LaD 60°, orientation 225°.
- Levels are `"<metres> m above mean sea level"`. GTG uses `int(ft × 0.3048)` (FL340 → 10363 m),
  IFI keeps one decimal (FL100 → 3048 m). `wogm` matches within 1 m.
- `tablesVersion=2`: eccodes/cfgrib name most fields `unknown`, so records are
  selected by idx string and level, not by cfgrib name.
- **Retention: about 2 days** on NOMADS (seen in the directory listing on 2026-12-10;
  not documented by NOAA). No AWS or other long-term mirror was found. Older runs answer 404.
- Product notice: <https://www.weather.gov/media/notification/pdf_2025/scn25-80_DAFS.pdf>

### Turbulence colour bins (`gtg_edr`)

EDR thresholds for **medium aircraft** from the AWC Graphical Forecasts for Aviation
turbulence help (EDR × 100: light 15, moderate 20, severe 44, extreme 79):

| Bin | EDR (m^(2/3) s^-1) | Colour |
|---|---|---|
| (none) | < 0.15 | transparent |
| light | 0.15–0.20 | `#7cc8f0` |
| moderate | 0.20–0.44 | `#f2d024` |
| severe | 0.44–0.79 | `#f07818` |
| extreme | ≥ 0.79 | `#c01c6c` |

Icing severity (`ifi_sev`) follows GRIB2 code table 4.228: 0 none (transparent),
1 trace, 2 light, 3 moderate, 4 severe. Codes above 4 (reserved/missing) are transparent.

### GTG eastern-boundary band

The DAFS GTG EDR field sometimes has a strip of elevated values along its eastern grid
boundary that does not look like weather. Evidence (round-2 evaluation and WORKLOG M5c;
share of a grid column ≥ 0.15 "light" at f001 FL340):

- Round-2 evaluation: 45 % in the last column vs 1–4 % inside the domain.
- 2026-12-10 runs 18Z, 19Z, 23Z: 38–41 % in the last column, decaying to the 6–9 % baseline
  by column −9 to −12; the excess sits in the mid/north-east rows.
- 2026-12-11 14Z: no band (edge columns at the same level as columns −20…−40). Not seen either
  at longer lead times of the older runs.
- One GTG-N nowcast field (2026-12-10 23:00Z) had no band.

`wogm` therefore hides 12 columns (36 km) on the east edge of `gtg_edr` for every run
(`WOGM_GTG_EAST_EDGE_MASK`, see [ARCHITECTURE](ARCHITECTURE.md#gtg-east-edge-mask)). Whether
the band persists is not known; re-measure after DAFS changes. IFI was not examined.

## AWC Data API details

Base URL `https://aviationweather.gov/api/data/`, always `format=json`. Docs:
<https://aviationweather.gov/data/api/>. Verified 2026-12-10/11 with a generic User-Agent.

| Endpoint | Used for | Parameters `wogm` sends | Notes |
|---|---|---|---|
| `pirep` | `/api/pireps` | `bbox=minLat,minLon,maxLat,maxLon`, `date=YYYYMMDD_HHMM`, `age=<hours>` | A bbox (or station + radius) is required (400 otherwise). `date` + `age` returns the window ending at `date`, both ends inclusive; fractional `age=0.5` and a `date` in the near future work. Newest first. History reaches at least 9 days back, not 30 |
| `airsigmet` | `/api/advisories?type=sigmet` | none | US domestic SIGMETs (incl. convective) and AIRMETs; altitudes in feet |
| `isigmet` | `/api/advisories?type=isigmet` | none | International SIGMETs; `coords` is one ring or a list of rings (`AREAS`) |
| `gairmet` | `/api/advisories?type=gairmet` | none | CONUS G-AIRMETs (SIERRA/TANGO/ZULU); lat/lon as strings; base/top in hundreds of feet, also `FZL`/`SFC`; freezing-level lines (`geom: LINE`) |

| Limit (AWC API page) | How `wogm` stays inside it |
|---|---|
| 100 requests/min | Own sliding-window guard of 20 upstream requests/min for the whole process; over budget → stale copy or HTTP 503 |
| At most 400 results per response | PIREPs fetched as half-hour windows (plus one hour at the old end), each with its own 400 cap; `metadata.truncated` per window |
| Custom User-Agent | `wogm/0.1 (aviation weather tile viewer)`; no personal data |
| Cache, keep requests small | 5 min cache per request (1 h for closed PIREP windows); bbox rounded outward to whole degrees so similar requests share an entry; the front-end always asks for the same CONUS / 2 h query |
| 204 = no data | Treated as an empty list |

Not used: the bulk cache file `https://aviationweather.gov/data/cache/aircraftreports.cache.csv.gz`
(an alternative to window splitting) and the AWC `level`/`inten`/`hazard` filters (filtering is done
locally so the cache stays shared).

## Upstream budgets (M8a)

How `wogm` bounds its own traffic per process (all limits configurable, see the README
[Configuration](../README.md#configuration)):

| Upstream | Budget | Other bounds |
|---|---|---|
| NOMADS (`ncep.noaa.gov` and subdomains: DAFS, GFS filter fallback) | 60 requests per sliding minute (`WOGM_NOMADS_PER_MIN`), half the published 120/IP | Run window: newest 6 DAFS cycles; timeout 30 s (DAFS) |
| AWS Open Data (`*.amazonaws.com`: GFS) | 120 requests per sliding minute (`WOGM_AWS_PER_MIN`), a `wogm` choice (no AWS limit was checked for this round) | Run window: newest 4 GFS cycles (the bucket holds a multi-year archive); timeout 20 s |
| Both | At most 4 concurrent field loads (`WOGM_MAX_CONCURRENT_DOWNLOADS`); single-flight per field; no download for tiles outside the DAFS domain | Exhausted → HTTP 503 + `Retry-After`; the request is not sent |
| aviationweather.gov | 20 requests per sliding minute (AWC allows 100) | Per client: 30 `/api/pireps` + `/api/advisories` calls per minute (`WOGM_API_RATE_PER_MIN`) |

Budgets are charged per real HTTP request by an httpx hook, so the GFS/DAFS CLIs count too
(within their own process). With several server processes each has its own budget.

## Update cadence

| Source | Cadence |
|---|---|
| GFS | 4 cycles a day (00, 06, 12, 18 UTC), each published over a few hours. AWS can lag NOMADS slightly. `wogm` polls for the newest f000 `.idx` (or uses a fresh local manifest) and caches the answer for 10 min. |
| DAFS GTG / IFI CONUS | Hourly cycles. `wogm`'s `latest` is the newest cycle with both GTG f018 and IFI f018 published (cached 10 min), usually one or two hours behind the newest partial cycle. |
| AWC PIREPs | Continuous; late reports keep arriving for minutes. `wogm` refreshes the open half-hour window every 5 min and closed windows (ended > 10 min ago) every hour. The browser polls every 5 min. |
| AWC SIGMETs / G-AIRMETs | Issued and amended as needed (G-AIRMETs on a fixed schedule). `wogm` caches each list 5 min. |
| OSM tiles | Updated continuously by OSM. The browser caches tiles. |

## Licensing and attribution

| Source | Terms | What `wogm` does |
|---|---|---|
| NOAA GFS (NCEP) | US Government work, generally no copyright restrictions. NOAA asks to be credited as the source and that use does not imply NOAA endorsement. | Attribution "Weather: NOAA GFS" (linked to the NCEP GFS page) in Leaflet's attribution control and in a custom Google control. |
| NOAA/NWS DAFS (GTG v4, IFI v2) | Same as other NWS/NCEP data: public, credit NOAA/NWS, no endorsement implied. Not a certified briefing product as served here. | Attribution "Weather: NOAA/NWS DAFS (GTG v4, IFI v2)" for DAFS layers. The page footer says "Not for operational use. Data: NOAA." |
| AWS Open Data (NODD) | Data stays under NOAA's terms. Access is anonymous and free. | Anonymous HTTPS, User-Agent `wogm/0.1 (GFS tile viewer)` |
| NOMADS | Public. Heavy or abusive clients get throttled or blocked; an NCEP notice of 2021 sets 120 hits/min per IP across the NOMADS/FTP hosts (whether that number is still current was not confirmed). | GFS: fallback only. DAFS: one ~1 MB Range request per (run, product, fhr, variable, level), cached on disk. Every request (idx, Range GET, HEAD probe) is charged to a process-wide budget of 60/min (`WOGM_NOMADS_PER_MIN`). User-Agent `wogm/0.1 (aviation weather tile viewer)`. Never fetches whole files. |
| aviationweather.gov (NWS AWC) | US Government data, public; credit NOAA/NWS AWC, no endorsement implied. API page: 100 requests/min, at most 400 results per response, a custom User-Agent requested, CORS not permitted (hence the server-side proxy). | Attribution "Reports: NOAA/NWS AWC" whenever an overlay is on. User-Agent `wogm/0.1 (aviation weather tile viewer)`. Own guard of 20 upstream requests/min, 5 min / 1 h caches. GFA EDR thresholds cited. |
| OpenStreetMap | Data under ODbL. Attribution "© OpenStreetMap contributors" is required. The tile usage policy allows light use and forbids heavy or production use of `tile.openstreetmap.org`. | Attribution shown. Switch to a hosted provider or self-hosted tiles before any public deployment (configurable basemap planned M8). |
| Leaflet | BSD-2-Clause | Loaded from unpkg with Subresource Integrity hashes (main front-end and `web/examples/leaflet.html`) |
| MapLibre GL JS 6.22.0 | BSD-3-Clause | Only in `web/examples/maplibre.html` (M6): unpkg, both ES modules fetched with `integrity`, CSS with SRI. Its attribution control shows "MapLibre" |
| OpenLayers (`ol`) 10.11.0 | BSD-2-Clause | Only in `web/examples/openlayers.html` (M6): unpkg with SRI |
| Your embedding pages (M6) | – | Whoever embeds `wogm` tiles must keep the TileJSON `attribution` (NOAA/NWS source + "Not for operational use") visible and follow the basemap's own terms; the example pages' OSM basemap is for development only. See [EMBEDDING](EMBEDDING.md) |
| Google Maps Platform | Google Maps Platform Terms of Service. Needs a billing-enabled key. Google's logo and attribution must stay visible. Content caching is restricted. Free monthly usage is set per SKU. | Key only in git-ignored `web/config.local.js`. Restrict it by HTTP referrer and to the Maps JavaScript API. |

## Dead sources from the 2015 system (not used)

| Old source | Replacement |
|---|---|
| NCEP FTP `www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod` (old path `gfs.YYYYMMDDHH/`) | AWS Open Data / NOMADS (`gfs.YYYYMMDD/HH/atmos/`) |
| ADDS `aviationweather.gov/adds/dataserver_current/httpparam` (PIREP CSV, now 403) | AWC Data API `/api/data/pirep` (done, M5) |
| Yahoo YQL (retired 2019) | Not needed |
| Former employer's internal hosts and a commercial SIGWX feed (unreachable) | DAFS GTG/IFI tiles (done, M4a); public AWC SIGMET/G-AIRMET (done, M5) |
| Third-party PIREP icon host (unreachable) | Self-made SVG icons in `web/img/` (done, M5/M5b) |
| Google Maps `HeatmapLayer`, `FusionTablesLayer`, `signed_in`, `sensor` | Server-rendered tiles; current loader |
| WAFS gridded global turbulence/icing | Needs an approved WIFS account; no anonymous source. A global GFS-derived diagnostic is only an optional comparison product (M7x) |
