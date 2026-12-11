# Development

## Setup

```sh
uv sync                 # .venv with Python 3.12, pinned deps and the dev group (pytest, ruff, httpx2)
uv run python -c "import cfgrib, eccodes, pyproj; print('ok')"   # native libs come as wheels
```

Dependencies are pinned exactly in `pyproject.toml` and locked in `uv.lock`
(`uv sync --locked` fails if they disagree).

| Platform | ecCodes binary | PROJ |
|---|---|---|
| Windows | bundled in the `eccodes` wheel (`cp312-win_amd64`) | `pyproj` wheel |
| Linux x86_64/aarch64, macOS | separate `eccodeslib==2.50.0.34` (+ `eckitlib`), installed by the marker `sys_platform != 'win32'`; the `eccodes` wheel there is pure Python | `pyproj` wheel |

Without `eccodeslib`, Linux fails with `RuntimeError: Cannot find the ecCodes library` (the
first Ubuntu CI run did). No system ecCodes or PROJ is needed. On Windows the first
`uv sync` after a change sometimes fails with `Access is denied (os error 5)` on
`.venv\...\wogm-0.1.0.dist-info`. Running it again fixes it.

Optional: Node.js 22+ for the front-end unit tests (no npm packages are used).

## Tests

```sh
uv run pytest -q                    # 186 tests, no network needed (incl. the Node tests if Node 22+ is present)
uv run pytest --collect-only -q     # list them
uv run --offline pytest -q          # also refuses to resolve packages online
node --test tests/web/*.test.mjs    # the 8 front-end unit tests directly (Node 22+)
```

| File | Tests | Covers |
|---|---|---|
| `tests/test_app.py` | 36 | FastAPI `TestClient`: layer metadata, legends, `/api/runs/latest` (discovery, manifest, stale manifest, DAFS, unknown source), tile 200 + disk cache (`cache_name()` path), 400/404 rules (fhr, level, run), DAFS inside/outside domain, `load_field` routing, RunNotFound → 404 vs 502, byte-bounded LRU cache, `/config.js`, index page |
| `tests/test_awc.py` | 39 | AWC normalisation of all four products, categories, geometry edge cases, FL filter, bbox/FL parsing, PIREP window list/URLs (`age` 1–6), closed vs open TTL, merge + de-dup + clip + `metadata.window`, partial truncation, partial failure (`incomplete`), cache TTL with a fake clock, stale copy, 429/204, rate guard, 8 concurrent calls → 1 upstream request, User-Agent, HTTP endpoints 400/422/502/503 |
| `tests/test_gfs.py` | 32 | `parse_idx` (LF/CRLF/CR), URLs, cache paths, NOMADS params, run ids, `parse_fhrs`, manifests, `RunNotFound` (`httpx.MockTransport`), CLI `--fhrs` |
| `tests/test_dafs.py` | 27 | idx parsing with spaces in var strings and CRLF, FL ↔ metres matching, URLs, fhr/run rules, Range fetch (mocked), refusal of full-file responses, truncated GRIB, latest-run step-back, `open_field` on a synthetic Lambert GRIB2, CLI |
| `tests/test_render.py` | 18 | Tile bounds, dateline wrap, lat clip, PNG output, NaN → transparent, GTG bins, IFI thresholds and codes, projected tiles, edge-masked tile (alpha 0), `cache_name`, `WOGM_GTG_EAST_EDGE_MASK` parsing |
| `tests/test_grids.py` | 14 | CONUS and AK corner points → grid indices (≤ 1e-6 cells), synthetic Lambert field, NaN outside the domain, bilinear/nearest, edge mask on each side |
| `tests/test_web_assets.py` | 12 | Each PIREP SVG's stroke equals the `gtg_edr`/`ifi_sev` bin colour from `wogm.layers`, 16 px, no fill; every icon referenced in `web/overlays.js` and `web/index.html` exists; symbol-key text |
| `tests/test_sources.py` | 7 | GFS/DAFS run rules, unknown source, manifest age guard |
| `tests/test_web_js.py` | 1 | Runs `node --test tests/web/*.test.mjs`; **skipped** when Node 22+ is not installed |
| `tests/web/util.test.mjs` | 6 (Node) | Valid-time formatting, nearest index, valid-time-preserving layer switch, panel precedence, opacity parsing, debounce with mock timers |
| `tests/web/overlays.test.mjs` | 2 (Node) | EXTM → extreme, TRC → trace; icons and ranks |
| `tests/conftest.py` | — | Autouse fixture replacing `awc.client` with one whose transport refuses every request; `make_global_field()`, `CONUS_ATTRS`, `AK_ATTRS`, `make_lcc_field()` |

Network access is monkeypatched (`app.load_field`, `app.discover_latest_run`,
`app.data_dir`, `gfs.fetch_field`, `dafs.fetch_field`, `awc.client`, `awc.utcnow`) or replaced by
`httpx.MockTransport`. Keep new tests offline the same way. Put recorded fixtures in
`tests/fixtures/` (`awc_*_sample.json` were recorded 2026-12-10 and trimmed). `.gitignore`
ignores `*.idx` except `tests/fixtures/*.idx`; `.gitattributes` keeps them LF on every checkout.

## Lint and format

[ruff](https://docs.astral.sh/ruff/) 0.17.6 is configured in `pyproject.toml`:
line length 110, target py312, rules `E,F,I,UP,B`, `legacy/` excluded.

```sh
uv run ruff check .            # lint (CI runs this)
uv run ruff format --check .   # formatting check (not in CI)
uv run ruff format .           # apply formatting
node --check web/main.js       # JS syntax check (also web/overlays.js, web/util.js)
```

There is no type checker, JS linter or pre-commit hook.

## CI

`.github/workflows/ci.yml` runs on every push and pull request.

| Item | Value |
|---|---|
| Matrix | `ubuntu-latest`, `windows-latest` (`fail-fast: false`) |
| Actions | `actions/checkout@v7`, `astral-sh/setup-uv@v10.4.2` (uv 0.13.13; pinned to a full version because setup-uv has no moving major tag), `actions/setup-node@v7.2.0` (Node 24, so the Node tests run instead of being skipped) |
| Steps | `uv sync --locked`, `uv run ruff check .`, `uv run pytest -q` |
| Status | **Verified green**: run 48817014940 on `157e9a1` (`reactivate/M5c`), 186 passed on each OS, ruff clean. Earlier runs failed on the unresolvable `setup-uv@v10` tag and on the missing Linux ecCodes library (fixed in M5b and M5c) |

`ruff format --check` is not part of CI; run it locally.

## Running locally

```sh
uv run uvicorn wogm.app:app --port 8000            # add --reload while editing
WOGM_DATA_DIR=/some/scratch uv run uvicorn wogm.app:app --port 8001   # separate cache
```

Keep the default host `127.0.0.1`: the server is not hardened for public exposure yet (M8a/M8b).
FastAPI's interactive API docs are at `/docs`. Delete `data/tiles/` (rendered PNGs),
`data/gfs/` or `data/dafs/` (GRIB2) to reset the disk caches; AWC responses are cached in
memory only, so a restart clears them. Tile dirs are named by `Layer.cache_name()`
(`data/tiles/gtg_edr@e12/`, `data/tiles/t2m/`, …): changing the edge mask picks a new dir
automatically, but tiles are **not** invalidated when you change a colour scale, so clear
`data/tiles/<cache_name>/` after editing a layer's colours. The server log shows
`AWC upstream GET …` vs `AWC cache hit …` lines for checking the AWC traffic.

## Adding a new weather layer

A layer is one GRIB2 record per (run, fhr, level), declared in `wogm/layers.py`.
The front-end needs no change: the layer selector, level list, slider and legend come
from `/api/layers` and `/api/layers/{name}/legend`. Derived fields (for example wind speed
from U and V) and GFS pressure/flight levels are not supported yet (planned M4).

### A GFS surface layer

1. **Find the idx strings** in an inventory such as
   `https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.f000.idx`
   and note the exact `var` and `level` (e.g. `PRMSL` / `mean sea level`).
2. **Check the download:**
   ```sh
   uv run python -m wogm.gfs fetch --latest --fhr 0 --var PRMSL --level "mean sea level"
   ```
3. **Register it** in `LAYERS`. `source` defaults to `"gfs"`, `fhrs` to `GFS_FHRS`:
   ```python
   "mslp": Layer(
       name="mslp", title="Mean sea-level pressure", var="PRMSL", level="mean sea level",
       units="hPa", vmin=960.0, vmax=1050.0, cmap="viridis", alpha=0.6,
       transform=lambda v: v / 100.0,   # Pa -> hPa
   ),
   ```
4. Open `http://127.0.0.1:8000/?layer=mslp`.

### A DAFS flight-level layer

1. **Pick the record** from a DAFS idx (see [DATA_SOURCES](DATA_SOURCES.md#dafs-details)).
   If the idx shows only `var discipline=0 master_table=2 parmcat=.. parm=..`, add a
   short name to `dafs.VAR_ALIASES`.
2. **Check the download** (one ~1 MB record):
   ```sh
   uv run python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var CATEDR --fl 340
   ```
3. **Register it** with `source="dafs"`, a `product` key from `dafs.PRODUCTS`, matching
   `fhrs` (`DAFS_GTG_FHRS` or `DAFS_IFI_FHRS`), `levels=flight_levels(lo, hi)` and a
   `default_level`. `level` is informational for DAFS (records are matched by flight level).
   Use `bins` + `colors` + `labels` for categorical or thresholded data, or
   `transparent_below` for continuous data. Use `resample="nearest"` for category codes
   and `valid_max` to hide reserved codes. Set
   `attribution="NOAA/NWS DAFS (GTG v4, IFI v2)"`. `gtg_edr` and `ifi_sev` are the templates.
   If the field has a boundary artefact, set `edge_mask_cells` and `edge_mask_sides`
   (`"west"`, `"east"`, `"south"`, `"north"`; projected grids only). The tile cache dir then
   becomes `<name>@<side initial><cells>` on its own.
4. A new **product** (e.g. an Alaska layer with `ifi_ak`) also needs a `Source`, or a
   change to the `dafs` source: `sources.SOURCES["dafs"]` assumes hourly cycles and
   latest-run discovery for the CONUS products. The front-end's initial view and
   attribution are keyed by `layer.source`.

### Tests for a new layer

Add a `colorize` case in `tests/test_render.py` (thresholds and transparency), and a
metadata/legend case in `tests/test_app.py`. Then run `uv run pytest -q` and `uv run ruff check .`.
If you change the `gtg_edr` or `ifi_sev` bin colours, also update the stroke colour of the
matching `web/img/pirep-*.svg`; `tests/test_web_assets.py` fails otherwise.

## Adding an AWC overlay

Overlays are GeoJSON from an allow-listed AWC Data API endpoint, proxied and cached by the
server. The steps below add an advisory-style overlay (polygons/lines, fetched without
parameters), for example CWAs.

1. **Check the endpoint** once by hand (small request, generic User-Agent) and record a
   trimmed sample as `tests/fixtures/awc_<endpoint>_sample.json`.
2. **Server** (`wogm/awc.py`):
   - add the endpoint to `ENDPOINTS` (allow-list; it also gets its own single-flight lock),
   - write a normaliser `<endpoint>_feature(record) -> Feature | None` (reuse `_geometry`,
     `_fl_from_feet` / `_fl_from_hundreds`, `_iso`; set `kind`, `hazard`, `base_fl`, `top_fl`,
     `valid_from`, `valid_to`, `raw`) and register it in `_NORMALISERS`,
   - map a public type name to it in `ADVISORY_TYPES`. `/api/advisories?type=<name>` then works
     with the shared cache, guard and stale fallback; no change to `wogm/app.py` is needed
     (update the `type` description there for `/docs`).
3. **Front-end**:
   - `web/index.html`: a checkbox `<input type="checkbox" data-overlay="<name>">` in the
     "AWC reports and advisories" fieldset,
   - `web/overlays.js`: an entry `{ id: "<name>", label: "…" }` in `OVERLAYS` (status line and
     URL order), colours for new hazard codes in `HAZARD_COLORS`, and popup rows in
     `featureDetails` for the new `kind`.
   The Leaflet and Google adapters in `web/main.js` draw any FeatureCollection; points use
   the PIREP symbol logic, so a point overlay needs its own `pointToLayer` / style branch.
4. **Tests** (offline): normalisation of the fixture and one `/api/advisories?type=<name>`
   call in `tests/test_awc.py` through the `upstream` fixture there (an `httpx.MockTransport`
   that serves `tests/fixtures/awc_<endpoint>_sample.json` for any non-PIREP endpoint); keep `tests/conftest.py`'s
   network block in place.
5. **Docs**: add the endpoint, its limits and attribution to [DATA_SOURCES](DATA_SOURCES.md).

Stay inside the AWC limits: every new overlay adds one upstream request per 5 min
(the guard allows 20 per minute for the whole process).

## Harness

Changes are planned and logged through `harness/` (`PLAN.md`, `WORKLOG.md`,
`EVALUATION.md`) and run with `/reactivate`. Each milestone has its own branch, stacked:
`reactivate/M<n>`. Do not commit secrets: `web/config.local.js`, `.env` and
`googlemap.key` are git-ignored.
