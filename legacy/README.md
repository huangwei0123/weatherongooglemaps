# legacy/ — archived 2015 code (reference only)

Everything in this directory is the original 2015 aviation-weather tile system
(GFS → NCL → tiles → Google Maps). It was moved here with `git mv` in M2, so
`git log --follow legacy/<path>` still shows the full history. **None of it is
run, imported or tested** by the new `wogm/` package. It needs Python 2, NCL,
G-WAN, SysV IPC and data hosts that no longer exist. See
[`docs/LEGACY.md`](../docs/LEGACY.md) for how it worked and why it stopped.

The former `legacy/gfs/` now lives in its own repository,
[generate-image4google-maps-on-tile](https://github.com/huangwei0123/generate-image4google-maps-on-tile),
checked out as the submodule [`genImgOnTile/`](../genImgOnTile) at the repo root. The `gfs/…`
paths below refer to that repository; their history before the move is in
`git log -- legacy/gfs` here.

The code is the repository owner's own and is MIT-licensed with the rest of the
repo. Third-party libraries vendored inside the old front-ends keep their own
licences.

## Where each part went

| Legacy path | What it was | Replacement |
|---|---|---|
| `app.py` | Flask stub (broken) | `wogm/app.py` (FastAPI) |
| `gfs/get_gfs_data.py`, `get_gfs_data.sh`, `gen_nc.sh`, `convert*.ncl`, `gen_netcdf_file.ncl` | GFS download from the dead NCEP FTP host + NetCDF conversion | `wogm/gfs.py` (AWS Open Data `.idx` byte ranges, NOMADS fallback, cfgrib) |
| `gfs/gtg.f90`, `gtg.stub`, `gen_so.sh`, `gtg.so`, `gtg_utils.ncl`, `gtg_scale_utils.ncl`, `turbulence.ncl` | GTG-style turbulence diagnostics (Fortran via NCL WRAPIT) | NOAA DAFS GTG v4 tiles over CONUS (done, M4a: `wogm/dafs.py`, layer `gtg_edr`); numpy port of the diagnostics for global GFS (optional comparison product, M7x). `gtg.f90` is the reference |
| `gfs/get_pirep.sh`, `decode_pirep.ncl`, `plot_pirep.ncl`, `turb_verification.ncl`, `turb_score.ncl`, `score_turb.sh`, `scatter_turb.sh`, ... | PIREP download (retired ADDS `httpparam`) and turbulence verification | AWC Data API PIREPs (done, M5/M5c: `wogm/awc.py`, `web/overlays.js`); verification of DAFS GTG/IFI against PIREPs (planned M7) |
| `gfs/plot_a_tile.ncl`, `tile_scalar.ncl`, `tile_vector.ncl`, `pregen4domain.ncl`, `run_pregen_in_pool.py`, `queue4pregen.py`, `delete_image.py`, `update_json_files.py`, `eKeys*.json` | NCL tile pre-generation (TMS naming) | `wogm/render.py` + `wogm/app.py` (on-demand XYZ tiles, disk cache); scheduled pre-render planned (M8) |
| `gfs/nclInstance.ncl`, `tod_driver.ncl`, `tod_utils.ncl`, `parseRequest.ncl`, `tod/` (incl. `tod/shmNsem/*.c`) | Tile-on-demand: G-WAN + C shared-memory ring buffer + long-running NCL workers | `wogm/app.py` (FastAPI, in-process rendering) |
| `sigwx.ngwx/` | SIGWX production pipeline (bash, NCL modules, `multiTiler`, G-WAN deploy scripts, cron) fed by a commercial source | DAFS GTG/IFI tiles (done, M4a) and public SIGMET / G-AIRMET polygons (done, M5) |
| `sigwx/` | SIGWX prototype page + 2015 sample data | none (same replacements as `sigwx.ngwx/`) |
| `uvmap/`, `weather-map-tool/`, `weather-map-tool.zip` | jQuery / Knockout / Bootstrap Google Maps front-ends | `web/` (plain ES module, Leaflet/OSM default, Google Maps optional). UX ideas only |
| `index.html`, `main.html`, `cntr.html`, `t.html`, `tbl.html`, `loging.html`, `helpers.js`, `jsf/`, `src/` (`src/overlay.js` = TMS `ImageMapType`) | Root prototype pages | `web/` |
| `genimg.ncl`, `cutNslice.sh`, `info`, `gwan.info` | Image/slicing experiments and notes | none |
| `test/`, `tst/`, `tmp/` | Scratch experiments | none (the new test suite is `tests/`) |

## Things to know

- **git-fat placeholders.** `sigwx.ngwx/lib/utilities.so` and
  `sigwx.ngwx/modules/toolsUI-4.6.jar` are not binaries: each is a one-line
  `#$# git-fat <sha> <size>` placeholder. The real files lived on an internal
  rsync host that is unreachable. `sigwx.ngwx/.gitfat` and
  `sigwx.ngwx/.gitattributes` are kept for the record but are inert: nothing in
  this repo invokes git-fat, and git ignores the undefined `fat` filter.
- **`gfs/gtg.so` is a macOS Mach-O x86_64 bundle** built by NCL WRAPIT. It does
  not load on Linux or Windows; rebuild from `gtg.f90` if you ever need it.
- `sigwx.ngwx/test-bin/*-orig` files are old backups kept with their directory.
- macOS `._*` metadata files and `sigwx/sigwx.html.orig` were deleted in M2.
