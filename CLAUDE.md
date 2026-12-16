# weatherongooglemaps — project context

A 2015 aviation-weather tile system (GFS → NCL tiles → Google Maps), now being
**re-activated** as open, self-hosted **aviation-hazard map tiles from public
NOAA data** (Python + FastAPI, Leaflet by default, Google Maps optional).
Audience: developers, self-hosters, aviation-weather hobbyists/researchers.
Not for operational use. License: **MIT**.

## Repo layout

| Path | What it is |
|---|---|
| `wogm/` | Python 3.12 package: GFS fetch (`gfs.py`), NOAA DAFS GTG/IFI fetch (`dafs.py`), AWC PIREP/SIGMET client (`awc.py`), all `WOGM_*` settings (`config.py`), single-flight locks / upstream budgets / per-client buckets (`limits.py`), disk-cache pruning (`cache.py`), run sources (`sources.py`), lat/lon + projected samplers via pyproj (`grids.py`), layer registry (`layers.py`), XYZ tile renderer (`render.py`), FastAPI app (`app.py`: tiles, TileJSON, AWC API, opt-in CORS) |
| `web/` | Front-end: `index.html`, `main.js` (Leaflet + OSM by default; Google Maps when `MAPS_API_KEY` / `MAP_PROVIDER` set), `overlays.js` (AWC overlays), `util.js` (pure helpers), `style.css`, `img/` (PIREP SVGs, colours tied to layer legends), `config.example.js`, `examples/` (MapLibre / OpenLayers / Leaflet embedding pages, SRI-pinned; see `docs/EMBEDDING.md`) |
| `tests/` | pytest suite (offline; network calls monkeypatched) + `tests/web/*.test.mjs` (Node built-in test runner, no npm) |
| `docs/`, `README.md`, `CHANGELOG.md` | Documentation (maintained by the documenter agent) |
| `harness/` | Agent hand-off files: `PLAN.md`, `WORKLOG.md`, `EVALUATION.md` |
| `genImgOnTile/` | Git submodule → `https://github.com/huangwei0123/generate-image4google-maps-on-tile` (the former `legacy/gfs/`: NCL GFS tile generation `gen_gfs_tiles.sh` / `plot_gfs_tiles.ncl`, `view.html`, GTG `gtg.f90`, PIREP scripts). Active work happens here; commit inside the submodule, then bump the pointer in this repo |
| `legacy/` | Archived 2015 code (since M2; `gfs/` moved to the `genImgOnTile/` submodule): PIREP verification, SIGWX, tile-on-demand (NCL + G-WAN + C shared memory), old front-ends (`uvmap/`, `weather-map-tool/`). Python 2 / NCL — reference only, not run |
| `data/` | Git-ignored download and tile cache |
| `.github/workflows/ci.yml` | CI: `uv sync --locked`, `ruff check`, `pytest` (incl. Node tests, Node 24) on Ubuntu + Windows; green on every milestone since 157e9a1 |


## Ground rules for every agent

- **Never commit secrets.** API keys go only in the git-ignored
  `web/config.local.js` (no `.env` is used yet). The old Google key was
  deleted by the user (2026-12-09); no rotation is pending.
- **Ownership:** the user confirmed (2026-12-09) that all code in this repo is
  their own and may be ported and reused. The `universalweather` / `wdtinc`
  endpoints are still unreachable, so re-implement those layers from public data sources.
- **Map provider:** free Leaflet + OpenStreetMap is the default; Google Maps is
  optional and must keep working. Keep wording provider-neutral.
- Preserve history: move legacy code to `legacy/` with `git mv` rather than deleting it.
- Public data sources: NOAA GFS via AWS Open Data (`noaa-gfs-bdp-pds`) with
  NOMADS fallback; NOAA DAFS GTG/IFI via NOMADS; PIREPs/SIGMETs via
  `https://aviationweather.gov/api/data/`.
- Before finishing any code change: `uv run ruff check .` and `uv run pytest -q` must pass; tests stay offline.
- Branches: one per milestone, `reactivate/M<n>`, stacked on the previous
  milestone's branch. Never commit, merge, or push unless the user asks.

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
