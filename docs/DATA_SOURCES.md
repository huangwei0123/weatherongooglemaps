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
| AWC GFA turbulence help (EDR thresholds) | `https://aviationweather.gov/gfa/help/?page=turb` | `wogm/layers.py` (`gtg_edr` bins, cited in a comment) | Reference |
| GRIB2 code tables 4.2-0-19 and 4.228 (NCEP) | `https://www.nco.ncep.noaa.gov/pmb/docs/grib2/grib2_doc/` | `wogm/layers.py`, `wogm/dafs.py` (parameter numbers, severity codes) | Reference |
| OpenStreetMap standard tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | `web/main.js` (Leaflet mode) | Used (default) |
| Leaflet 1.9.4 via unpkg (SRI-pinned) | `https://unpkg.com/leaflet@1.9.4/dist/` | `web/main.js` | Used (default) |
| Google Maps JavaScript API | `https://maps.googleapis.com/maps/api/js` (dynamic `importLibrary` loader, `v=weekly`) | `web/main.js` (Google mode) | Used when configured; **UNVERIFIED in a browser** |
| AWC Data API: PIREPs, SIGMETs, international SIGMETs, G-AIRMETs | `https://aviationweather.gov/api/data/{pirep,airsigmet,isigmet,gairmet}?format=json` | — | Planned (M5) |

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

## Update cadence

| Source | Cadence |
|---|---|
| GFS | 4 cycles a day (00, 06, 12, 18 UTC), each published over a few hours. AWS can lag NOMADS slightly. `wogm` polls for the newest f000 `.idx` (or uses a fresh local manifest) and caches the answer for 10 min. |
| DAFS GTG / IFI CONUS | Hourly cycles. `wogm`'s `latest` is the newest cycle with both GTG f018 and IFI f018 published (cached 10 min), usually one or two hours behind the newest partial cycle. |
| AWC PIREPs / SIGMETs | Continuous (planned M5; server-side cache planned). |
| OSM tiles | Updated continuously by OSM. The browser caches tiles. |

## Licensing and attribution

| Source | Terms | What `wogm` does |
|---|---|---|
| NOAA GFS (NCEP) | US Government work, generally no copyright restrictions. NOAA asks to be credited as the source and that use does not imply NOAA endorsement. | Attribution "Weather: NOAA GFS" (linked to the NCEP GFS page) in Leaflet's attribution control and in a custom Google control. |
| NOAA/NWS DAFS (GTG v4, IFI v2) | Same as other NWS/NCEP data: public, credit NOAA/NWS, no endorsement implied. Not a certified briefing product as served here. | Attribution "Weather: NOAA/NWS DAFS (GTG v4, IFI v2)" for DAFS layers. The page footer says "Not for operational use. Data: NOAA." |
| AWS Open Data (NODD) | Data stays under NOAA's terms. Access is anonymous and free. | Anonymous HTTPS, User-Agent `wogm/0.1 (GFS tile viewer)` |
| NOMADS | Public. Heavy or abusive clients get throttled or blocked. | GFS: fallback only. DAFS: one ~1 MB Range request per (run, product, fhr, variable, level), cached on disk. User-Agent `wogm/0.1 (aviation weather tile viewer)`. Never fetches whole files. |
| aviationweather.gov (NWS AWC) | US Government data. API limits: 100 req/min, max 400 entries per response. AWC asks for a custom User-Agent. | GFA EDR thresholds cited. Data API planned (M5). |
| OpenStreetMap | Data under ODbL. Attribution "© OpenStreetMap contributors" is required. The tile usage policy allows light use and forbids heavy or production use of `tile.openstreetmap.org`. | Attribution shown. Switch to a hosted provider or self-hosted tiles before any public deployment (configurable basemap planned M8). |
| Leaflet | BSD-2-Clause | Loaded from unpkg with Subresource Integrity hashes |
| Google Maps Platform | Google Maps Platform Terms of Service. Needs a billing-enabled key. Google's logo and attribution must stay visible. Content caching is restricted. Free monthly usage is set per SKU. | Key only in git-ignored `web/config.local.js`. Restrict it by HTTP referrer and to the Maps JavaScript API. |

## Dead sources from the 2015 system (not used)

| Old source | Replacement |
|---|---|
| NCEP FTP `www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod` (old path `gfs.YYYYMMDDHH/`) | AWS Open Data / NOMADS (`gfs.YYYYMMDD/HH/atmos/`) |
| ADDS `aviationweather.gov/adds/dataserver_current/httpparam` (PIREP CSV, now 403) | AWC Data API `/api/data/pirep` (planned M5) |
| Yahoo YQL (retired 2019) | Not needed |
| Former employer's internal hosts and a commercial SIGWX feed (unreachable) | DAFS GTG/IFI tiles (done, M4a); public AWC SIGMET/G-AIRMET (planned M5) |
| Third-party PIREP icon host (unreachable) | Self-made SVG icons (planned M5) |
| Google Maps `HeatmapLayer`, `FusionTablesLayer`, `signed_in`, `sensor` | Server-rendered tiles; current loader |
| WAFS gridded global turbulence/icing | Needs an approved WIFS account; no anonymous source. Global GFS-derived diagnostics planned (M7) |
