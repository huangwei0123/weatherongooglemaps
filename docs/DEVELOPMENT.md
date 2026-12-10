# Development

## Setup

```sh
uv sync                 # creates .venv with Python 3.12 and the pinned deps (incl. dev group: pytest)
uv run python -c "import cfgrib, eccodes; print('ok')"   # ecCodes check; the PyPI wheel bundles the C library
```

Dependencies are pinned exactly in `pyproject.toml` and locked in `uv.lock`.

## Tests

```sh
uv run pytest -q                 # 33 tests, no network needed
uv run pytest --collect-only -q  # list them
uv run --offline pytest -q       # offline check
```

| File | Covers |
|---|---|
| `tests/test_render.py` | Tile bounds/corners, out-of-range tiles, bilinear + dateline wrap, lat clipping, 256×256 RGBA PNG, NaN → alpha 0, regional grids |
| `tests/test_gfs.py` | `parse_idx` on `tests/fixtures/sample.idx` (incl. sub-records and the open-ended last record), URLs, cache paths, NOMADS params, run-id validation, `local_runs` |
| `tests/test_app.py` | FastAPI `TestClient`: layers, latest run, tile 200 + disk cache, 400/404 cases, `/config.js` stub vs local file, index page |
| `tests/conftest.py` | `make_global_field()`: synthetic GFS-shaped field in K where °C equals latitude |

Network access is monkeypatched in `test_app.py` (`load_field`,
`discover_latest_run`, `data_dir`). Keep new tests offline the same way.
Recorded fixtures go in `tests/fixtures/`. You will see one expected warning,
Starlette's `httpx` TestClient deprecation notice.

## Lint / format

**No linter or formatter is configured** (no ruff, black or mypy in
`pyproject.toml`, and none installed in `.venv`). The code follows PEP 8 with
type hints and lines of about 120 characters. Adding `ruff` to the dev group is a
reasonable follow-up, but it is not part of the plan yet.

## Running locally

```sh
uv run uvicorn wogm.app:app --port 8000            # add --reload while editing
WOGM_DATA_DIR=/some/scratch uv run uvicorn wogm.app:app --port 8001   # separate cache
```

FastAPI's interactive API docs are at `/docs`. To reset the caches, delete `data/tiles/`
(rendered PNGs) and/or `data/gfs/` (GRIB2). Tiles are **not** invalidated when
you change a colormap or range, so clear `data/tiles/<layer>/` after editing a layer.

## Adding a new weather layer

Today a layer is one GRIB2 record (one variable at one fixed level, any forecast
hour in `FHRS`). Derived fields such as wind speed from U/V and flight-level
selection are planned for M4 and need code changes beyond this recipe.

1. **Find the idx strings.** Open an inventory, for example
   `https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.YYYYMMDD/HH/atmos/gfs.tHHz.pgrb2.0p25.f000.idx`,
   and note the exact `var` and `level` fields (e.g. `PRMSL` / `mean sea level`).
2. **Check the download:**
   ```sh
   uv run python -m wogm.gfs fetch --latest --fhr 0 --var PRMSL --level "mean sea level"
   ```
3. **Register it** in `wogm/layers.py`:
   ```python
   "mslp": Layer(
       name="mslp", title="Mean sea-level pressure", var="PRMSL", level="mean sea level",
       units="hPa", vmin=960.0, vmax=1050.0, cmap="viridis", alpha=0.6,
       transform=lambda v: v / 100.0,   # Pa -> hPa
   ),
   ```
   `cmap` is any matplotlib colormap name. `alpha` is the display opacity used by the front-end.
4. **Front-end.** `web/main.js` hard-codes `const LAYER = "t2m"`. Until the
   layer selector (M4) exists, change that constant to see the new layer. The
   tile URL `/tiles/mslp/latest/0/{z}/{x}/{y}.png` works as soon as the
   registry entry exists.
5. **Test.** Add a case in `tests/test_render.py` (render a synthetic field
   through the new `transform`) and, if useful, one in `tests/test_app.py`. Run
   `uv run pytest -q`.

## Harness

Changes are planned and logged through `harness/` (`PLAN.md`, `WORKLOG.md`,
`EVALUATION.md`). Run them with `/reactivate`. Work on a `reactivate/M<n>`
branch. Do not commit secrets: `web/config.local.js`, `.env` and
`googlemap.key` are git-ignored.
