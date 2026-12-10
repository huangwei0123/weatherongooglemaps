# Development

## Setup

```sh
uv sync                 # .venv with Python 3.12, pinned deps and the dev group (pytest, ruff, httpx2)
uv run python -c "import cfgrib, eccodes, pyproj; print('ok')"   # native libs: wheels bundle ecCodes and PROJ
```

Dependencies are pinned exactly in `pyproject.toml` and locked in `uv.lock`
(`uv sync --locked` fails if they disagree). On Windows the first `uv sync` after a
change sometimes fails with `Access is denied (os error 5)` on
`.venv\...\wogm-0.1.0.dist-info`. Running it again fixes it.

## Tests

```sh
uv run pytest -q                 # 123 tests, no network needed
uv run pytest --collect-only -q  # list them
uv run --offline pytest -q       # also refuses to resolve packages online
```

| File | Tests | Covers |
|---|---|---|
| `tests/test_app.py` | 36 | FastAPI `TestClient`: layer metadata, legends, `/api/runs/latest` (discovery, manifest, stale manifest, DAFS, unknown source), tile 200 + disk cache, 400/404 rules (fhr, level, run), DAFS inside/outside domain, `load_field` routing, RunNotFound → 404 vs 502, byte-bounded LRU cache, `/config.js`, index page |
| `tests/test_gfs.py` | 29 | `parse_idx` on `fixtures/sample.idx`, URLs, cache paths, NOMADS params, run ids, `parse_fhrs`, manifests, `RunNotFound` (`httpx.MockTransport`), CLI `--fhrs` |
| `tests/test_dafs.py` | 25 | idx parsing with spaces in var strings (`fixtures/dafs_gtg_sample.idx`, `dafs_ifi_sample.idx`), FL ↔ metres matching, URLs, fhr/run rules, Range fetch (mocked), refusal of full-file responses, truncated GRIB, latest-run step-back, `open_field` on a synthetic Lambert GRIB2, CLI |
| `tests/test_grids.py` | 11 | CONUS and AK corner points → grid indices (≤ 1e-6 cells), synthetic Lambert field reproduces latitude on a tile, NaN outside the domain, bilinear/nearest |
| `tests/test_render.py` | 15 | Tile bounds, dateline wrap, lat clip, PNG output, NaN → transparent, GTG bins, IFI thresholds and codes, projected tiles |
| `tests/test_sources.py` | 7 | GFS/DAFS run rules, unknown source, manifest age guard |
| `tests/conftest.py` | — | `make_global_field()` (GFS-shaped, °C = latitude), `CONUS_ATTRS`, `AK_ATTRS`, `make_lcc_field()` |

Network access is monkeypatched (`app.load_field`, `app.discover_latest_run`,
`app.data_dir`, `gfs.fetch_field`, `dafs.fetch_field`) or replaced by
`httpx.MockTransport`. Keep new tests offline the same way. Put recorded fixtures in
`tests/fixtures/`. `.gitignore` ignores `*.idx` except `tests/fixtures/*.idx`.

## Lint and format

[ruff](https://docs.astral.sh/ruff/) 0.17.6 is configured in `pyproject.toml`:
line length 110, target py312, rules `E,F,I,UP,B`, `legacy/` excluded.

```sh
uv run ruff check .            # lint (CI runs this)
uv run ruff format --check .   # formatting check (not in CI)
uv run ruff format .           # apply formatting
```

There is no type checker or pre-commit hook. `web/main.js` has no linter.
`node --check web/main.js` is a quick syntax check if Node is installed.

## CI

`.github/workflows/ci.yml` runs on every push and pull request, on `ubuntu-latest` and
`windows-latest` (`fail-fast: false`): `astral-sh/setup-uv` (uv 0.13.13), then
`uv sync --locked`, `uv run ruff check .` and `uv run pytest -q`. The workflow has only been
checked locally. **No CI run has happened yet** (the branch has not been pushed).

## Running locally

```sh
uv run uvicorn wogm.app:app --port 8000            # add --reload while editing
WOGM_DATA_DIR=/some/scratch uv run uvicorn wogm.app:app --port 8001   # separate cache
```

FastAPI's interactive API docs are at `/docs`. Delete `data/tiles/` (rendered PNGs),
`data/gfs/` or `data/dafs/` (GRIB2) to reset the caches. Tiles are **not**
invalidated when you change a colour scale, so clear `data/tiles/<layer>/` after editing a layer.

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
4. A new **product** (e.g. an Alaska layer with `ifi_ak`) also needs a `Source`, or a
   change to the `dafs` source: `sources.SOURCES["dafs"]` assumes hourly cycles and
   latest-run discovery for the CONUS products. The front-end's initial view and
   attribution are keyed by `layer.source`.

### Tests for a new layer

Add a `colorize` case in `tests/test_render.py` (thresholds and transparency), and a
metadata/legend case in `tests/test_app.py`. Then run `uv run pytest -q` and `uv run ruff check .`.

## Harness

Changes are planned and logged through `harness/` (`PLAN.md`, `WORKLOG.md`,
`EVALUATION.md`) and run with `/reactivate`. Each milestone has its own branch, stacked:
`reactivate/M<n>`. Do not commit secrets: `web/config.local.js`, `.env` and
`googlemap.key` are git-ignored.
