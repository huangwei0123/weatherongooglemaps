# Data sources and third-party services

"Used" means the current code calls the source. "Planned" means only the plan
mentions it.

| Source | URL | Used by | Status |
|---|---|---|---|
| NOAA GFS on AWS Open Data | `https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.fFFF[.idx]` | `wogm/gfs.py` (primary) | Used |
| NOAA NOMADS GRIB filter | `https://nomads.ncep.noaa.gov/cgi-bin/filter_gfs_0p25.pl` | `wogm/gfs.py` (fallback) | Used |
| OpenStreetMap standard tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | `web/main.js` (Leaflet mode) | Used (default) |
| Leaflet 1.9.4 via unpkg (SRI-pinned) | `https://unpkg.com/leaflet@1.9.4/dist/` | `web/main.js` | Used (default) |
| Google Maps JavaScript API | `https://maps.googleapis.com/maps/api/js` (dynamic `importLibrary` loader, `v=weekly`) | `web/main.js` (Google mode) | Used when configured; **unverified in a browser** |
| AWC Data API: PIREPs | `https://aviationweather.gov/api/data/pirep` | — | Planned (M5) |
| AWC Data API: SIGMET / G-AIRMET | `https://aviationweather.gov/api/data/airsigmet`, `/isigmet`, `/gairmet` | — | Planned (M6) |

## Update cadence

| Source | Cadence |
|---|---|
| GFS | 4 cycles a day (00, 06, 12, 18 UTC). Each cycle appears over a few hours after its nominal time. AWS can lag NOMADS slightly. `wogm` polls for the newest f000 `.idx` and caches the answer for 10 min. |
| AWC PIREPs / SIGMETs | Continuous (planned). AWC allows 100 requests/min, so the plan uses a server-side cache. |
| OSM tiles | Updated continuously by OSM. The browser caches tiles. |

## Licensing and attribution

| Source | Terms | What `wogm` does |
|---|---|---|
| NOAA GFS (NCEP) | US Government work, generally no copyright restrictions. NOAA asks for credit as the source and that use does not imply NOAA endorsement. | Leaflet attribution shows "Weather: NOAA GFS" linked to the NCEP GFS product page. **Google mode shows no GFS attribution yet.** |
| AWS Open Data (NODD) | Data stays under NOAA's terms. Access is anonymous and free. | Anonymous HTTPS, generic User-Agent `wogm/0.1 (GFS tile viewer)` |
| NOMADS | Public. Heavy or abusive clients get throttled or blocked. | Fallback only, one small subset per field |
| aviationweather.gov (NWS AWC) | US Government data. API limits: 100 req/min, max 400 entries per response. AWC asks for a custom User-Agent. | Planned (M5/M6) |
| OpenStreetMap | Data under ODbL. Attribution "© OpenStreetMap contributors" is required. The tile usage policy allows light use and forbids heavy or production use of `tile.openstreetmap.org`. | Attribution shown. Switch to a hosted provider or self-hosted tiles before any public deployment. |
| Leaflet | BSD-2-Clause | Loaded from unpkg with Subresource Integrity hashes |
| Google Maps Platform | Google Maps Platform Terms of Service. Needs a billing-enabled key. Google's logo and attribution must stay visible. Content caching is restricted. Free monthly usage is set per SKU. | Key only in git-ignored `web/config.local.js`. Restrict it by HTTP referrer and to the Maps JavaScript API. |

## Dead sources from the 2015 system (not used)

| Old source | Replacement |
|---|---|
| NCEP FTP `www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod` (old path `gfs.YYYYMMDDHH/`) | AWS Open Data / NOMADS (`gfs.YYYYMMDD/HH/atmos/`) |
| ADDS `aviationweather.gov/adds/dataserver_current/httpparam` (PIREP CSV, now 403) | AWC Data API `/api/data/pirep` (planned) |
| Yahoo YQL (retired 2019) | Not needed |
| Former employer's internal hosts and a commercial SIGWX feed (unreachable) | Public AWC SIGMET/G-AIRMET (planned) |
| Third-party PIREP icon host (unreachable) | Self-made SVG icons (planned) |
| Google Maps `HeatmapLayer`, `FusionTablesLayer`, `signed_in`, `sensor` | Server-rendered tiles; current loader |
