# weatherongooglemaps — project context

Legacy (~2015) aviation-weather tile system: gridded model data (NOAA GFS) is
rendered into map tiles with NCL and overlaid on Google Maps in the browser.
This repo is being **re-activated** using the agent harness described below.

## What's in the repo (as checked out)

| Path | What it is | State in 2026 |
|---|---|---|
| `gfs/` | GFS download (`get_gfs_data.py/.sh`), GTG turbulence (`gtg.f90`, `gtg.so`), PIREP decoding/verification, tile plotting (`plot_a_tile.ncl`, `tile_scalar.ncl`, `tile_vector.ncl`) | Python 2, NCL (in maintenance mode since 2019), old NOMADS FTP URL |
| `tod/`, `sigwx.ngwx/tod/` | "Tile on Demand": NCL tile renderer + C shared-memory/semaphore server (`tod/shmNsem/`) behind G-WAN | G-WAN is effectively dead; prebuilt `.so` binaries |
| `sigwx/`, `sigwx.ngwx/` | Significant-weather (SIGWX) layers: jets, fronts, icing, turbulence, thunder; deploy scripts | Depends on internal `*.universalweather.*` / `wdtinc.com` hosts (unreachable/proprietary) |
| `uvmap/`, `weather-map-tool/` | Main front-ends: Google Maps + jQuery 1.11 + Knockout 3.2 + Bootstrap 3, time slider, layer menus | Map key placeholders; `config.js` points to internal hosts |
| `main.html`, `index.html`, `cntr.html`, `src/overlay.js` | Early prototype: frameset + custom `getTileUrl` overlay | Uses removed `signed_in=true` / `v=3.exp` |
| `app.py` | Flask stub | Broken (dangling `@app.route("/index")`) |
| `test/`, `tst/`, `tmp/` | Experiments (Brython, paper.js, map projection tests) | Scratch — candidates for archiving |
| `._*` files | macOS AppleDouble metadata | Junk, safe to delete |

## Ground rules for every agent

- **Never commit secrets.** `googlemap.key` holds a Google API key; keys go in
  an untracked `.env` / `config.local.js` and must be referenced, not inlined.
- **Ownership:** the user confirmed (2026-12-09) that all code in this repo is
  their own and may be ported and reused. The `universalweather` / `wdtinc`
  endpoints are still unreachable, so re-implement those layers from public data sources.
- Preserve history: move legacy code to `legacy/` with `git mv` rather than deleting it.
- Public data sources to prefer: NOAA GFS via NOMADS (`https://nomads.ncep.noaa.gov`)
  or AWS Open Data (`s3://noaa-gfs-bdp-pds`), PIREPs/SIGMETs via
  `https://aviationweather.gov/api/data/`.
- Work on a branch, never directly on `main`; commit only when the user asks.

## Harness

Four roles, run in order via `/reactivate`. Each role is a subagent in
`.claude/agents/` and communicates **only through files in `harness/`**:

| Phase | Agent | Reads | Writes |
|---|---|---|---|
| 1 Plan | `planner` | repo, `harness/EVALUATION.md` (if any) | `harness/PLAN.md` |
| 2 Build | `generator` | `harness/PLAN.md` | code + `harness/WORKLOG.md` |
| 3 Document | `documenter` | code, `PLAN.md`, `WORKLOG.md` | `README.md`, `docs/` |
| 4 Evaluate | `evaluator` | everything + the web | `harness/EVALUATION.md` |

The evaluator's findings feed the next planning round, making it a loop.
