# The 2015 system and what happened to it

## What it was

An aviation-weather tile system built around 2015. It took gridded NOAA GFS
data, computed turbulence and other diagnostics, drew them with NCL into
Google-Maps-compatible tiles, and showed them in jQuery/Knockout web front-ends.

Since M2 all of it lives under [`legacy/`](../legacy/README.md); the paths in
the table below are relative to `legacy/`. The `gfs/` part has since moved to its
own repository, checked out as the submodule [`genImgOnTile/`](../genImgOnTile)
(`legacy/gfs/<file>` is now `genImgOnTile/<file>`), where it is developed again.

| Part | Where | How it worked |
|---|---|---|
| GFS ingest | `gfs/get_gfs_data.py` / `.sh`, `gen_nc.sh`, `convert2netcdf.ncl`, `gen_netcdf_file.ncl` | Python 2 + wget fetched GRIB2 from the old NCEP FTP host and converted it to NetCDF with NCL. Paths were hard-coded to the author's machines. |
| **GTG turbulence** | `gfs/gtg.f90`, `gtg.stub`, `gen_so.sh`, `gtg.so`, `gtg_utils.ncl`, `gtg_scale_utils.ncl`, `turbulence.ncl` | Graphical-Turbulence-Guidance-style diagnostics in Fortran 90: smoothing, (absolute) vorticity, divergence, shearing/stretching deformation, CCAT, gradient flow, Jacobian, temperature gradient, vertical wind shear, DTF, structure functions and scaled indices. Wrapped for NCL with WRAPIT into `gtg.so`, which is a **macOS Mach-O binary**. |
| **PIREP verification** | `gfs/get_pirep.sh`, `decode_pirep.ncl`, `plot_pirep.ncl`, `pirep_scale.ncl`, `verify_turb.sh`, `turb_verification.ncl`, `score_turb.sh`, `turb_score.ncl`, `scatter_turb.sh`, `record_pirep_stats.ncl` | Pulled PIREP CSV from the ADDS data server, decoded turbulence reports and scored the GTG diagnostics against them (stats files, scatter plots). |
| Tile pre-generation | `gfs/plot_a_tile.ncl`, `tile_scalar.ncl`, `tile_vector.ncl`, `pregen4domain.ncl`, `run_pregen_in_pool.py`, `queue4pregen.py`, `delete_image.py`, `update_json_files.py`, `eKeys*.json` | NCL drew a domain per product, zoom and forecast hour, and a Python 2 multiprocessing pool parallelized it. `eKeys*.json` listed the available issue times, valid times, forecast hours and zoom levels for the front-end. |
| **Tile on demand (ToD)** | `tod/`, `tod/shmNsem/*.c`, `gfs/nclInstance.ncl`, `gfs/tod_driver.ncl`, `sigwx.ngwx/tod/` | A G-WAN C++ servlet (not in this repo) wrote tile requests into a **SysV shared-memory ring buffer** guarded by semaphores (`ncl_shared_memory.h`: 1024 slots, up to 16 workers). Long-running NCL instances waited on the semaphore, rendered the requested tile and linked the image into the web directory. |
| **SIGWX** | `sigwx.ngwx/` (bin, modules, installation, deploy scripts), `sigwx/` (prototype + 2015 sample data) | Significant-weather layers (jets, fronts, icing, turbulence, thunder, highs/lows, echo tops, fog, precipitation) from a commercial feed and GFS. They were drawn by NCL modules through `multiTiler`, then sliced into 256-px tiles with GraphicsMagick, run by cron. It was deployed to CentOS 6 with G-WAN. Two binaries (`utilities.so`, `toolsUI-4.6.jar`) are only git-fat placeholders. |
| Front-ends | `uvmap/`, `weather-map-tool/` (+ `.zip`), root `index.html`/`main.html`/`cntr.html`, `src/overlay.js`, `jsf/` | Google Maps v3 with jQuery 1.11, Knockout 3.2, Bootstrap 3 and ion.rangeSlider. They used `HeatmapLayer`, `FusionTablesLayer` and `KmlLayer`, plus a custom `ImageMapType` (`src/overlay.js`) that requested **TMS** tiles `z_<z>/tile_<x>_<2^z-1-y>.png`. |
| Misc | `app.py` (Flask stub), `test/`, `tst/`, `tmp/`, `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info`, `._*` files | Experiments, notes, macOS metadata |

## Why it stopped working

- **Data sources are gone.** The NCEP FTP host does not respond, ADDS
  `httpparam` returns 403, YQL was retired, and the internal and commercial
  hosts are unreachable.
- **The stack is obsolete.** It used Python 2, NCL (maintenance mode since
  2019), G-WAN (no maintained release), a macOS-only `gtg.so` and Linux-only
  SysV IPC.
- **Google Maps features were removed:** `signed_in`, `sensor`,
  `FusionTablesLayer`, `HeatmapLayer` (decommissioned May 2026) and `MarkerImage`.

## Status of each part (2026-12-11, after M8b)

| Legacy part | Status | Replacement |
|---|---|---|
| GFS ingest | **Rewritten** | `wogm/gfs.py`: Python 3, AWS `.idx` byte ranges, NOMADS fallback, cfgrib instead of NetCDF conversion |
| Tile pre-generation + ToD (NCL, G-WAN, shm/semaphores) | **Rewritten** | `wogm/render.py` + `wogm/grids.py` + `wogm/app.py`: in-process numpy/matplotlib/Pillow rendering on request, disk cache, XYZ addressing. The old shared-memory queue with a fixed pool of NCL workers is replaced by in-process single-flight locks per field and 4 bounded download slots (M8a), and the old `delete_image.py` clean-up by a size-capped background pruner (M8b) |
| `eKeys*.json` (available times, hours, zooms) | **Rewritten** | `/api/layers` (levels, fhrs, legend) and `/api/runs/latest?source=`; for third-party maps, a standard TileJSON 3.0.0 document per layer/level/hour (`/tilejson/{layer}.json`, M6) |
| Front-ends | **Rewritten** | `web/`: plain ES module, Leaflet/OSM by default, optional Google `ImageMapType` (UNVERIFIED). Layer, level, forecast-slider, opacity and legend controls (M3, M4a, M5b) and AWC overlay toggles (M5) take the place of the old `uvmap` menus and slider |
| `app.py` Flask stub | **Archived** | `git mv` to `legacy/app.py` (M1). `wogm/app.py` replaces it. |
| GTG turbulence | **Replaced over CONUS by NOAA's product** | M4a serves NOAA DAFS GTG v4 EDR (`gtg_edr`, CONUS 3 km; M5c masks an intermittent east-edge band). A numpy port of the legacy diagnostics as a global GFS layer is now only an optional comparison product (M7x, after M4), because the open Jetcalm project already publishes global GFS/WAFS turbulence with PIREP verification. `gtg.f90` stays as the reference. Fortran equivalence cannot be checked here (no gfortran; `gtg.so` is macOS-only). |
| SIGWX | **Partly replaced** | Icing and turbulence: DAFS IFI (`ifi_prob`, `ifi_sev`) and GTG tiles (M4a, CONUS). US SIGMET / international SIGMET / G-AIRMET polygons from the AWC Data API (M5). A public WAFS SIGWX source is not verified. |
| PIREPs + verification | **PIREPs rewritten; verification planned** | Live PIREPs from the AWC Data API as a map overlay with self-made symbols in the tile legend colours and a ±2000 ft filter (M5, M5b), fetched in cached half-hour windows (M5c). Scoring of DAFS GTG/IFI (and GTG-N) against PIREPs with contingency tables is planned (M7), benchmarked against Jetcalm's method rather than ported from the NCL scripts. |
| Everything else | **Archived** | `git mv` into `legacy/` in M2 (history kept); `._*` and `*.orig` junk deleted. |

All legacy code now sits under `legacy/` with its original relative paths
(for example `legacy/tod/shmNsem/`), except `gfs/`, now the `genImgOnTile/` submodule
(for example `genImgOnTile/gtg.f90`). None of it is imported by `wogm`.

## Why archive instead of delete

- History is kept with `git mv`, so `git log --follow` still works.
- The user owns all of the code (confirmed 2026-12-09), so the GTG Fortran,
  the PIREP verification logic and the SIGWX styling can be ported later.
- `legacy/src/overlay.js` (the `ImageMapType` overlay) and the `uvmap` slider and
  menu UX are the ancestors of the new front-end.

## Secrets note

`googlemap.key` was untracked in M1 (`git rm --cached`) and is now git-ignored.
The old Google key was **deleted by the user** on 2026-12-09, so the copies in
git history are no longer usable. New keys belong only in `web/config.local.js`.
