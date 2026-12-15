"""NOAA DAFS (Domestic Aviation Forecast System) ingest: GTG v4 turbulence and IFI v2 icing.

Files live flat in a daily directory on NOMADS (no ``HH/`` sub-directory)::

    https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/dafs.YYYYMMDD/
        dafs.tHHz.gtg.3km.conus.fFFF.grib2[.idx]   hourly cycles, f000-f018 (~157 MB)
        dafs.tHHz.ifi.3km.conus.fFFF.grib2[.idx]   hourly cycles, f001-f018 (~30 MB)
        dafs.tHHz.ifi.3km.ak.fFFF.grib2[.idx]      3-hourly cycles, f001-f018

Whole files are never downloaded: the ``.idx`` inventory gives the byte range
of one record (one variable on one level, about 0.1-1 MB), which is fetched
with an HTTP Range request and cached under ``data/dafs/<run>/``.

The GRIB2 files use ``tablesVersion=2``, so eccodes/cfgrib call most fields
``unknown``. Records are therefore selected by their idx variable string and
level (``"<metres> m above mean sea level"``), and opened with eccodes.

CLI::

    python -m wogm.dafs fetch --latest --product gtg --fhr 1 --var EDPARM --fl 340
"""

from __future__ import annotations

import argparse
import re
import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path

import eccodes
import httpx
import numpy as np
import xarray as xr

from wogm import gfs, limits
from wogm.gfs import IdxEntry, RunNotFound, parse_idx

NOMADS_BASE = "https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod"
USER_AGENT = "wogm/0.1 (aviation weather tile viewer)"
TIMEOUT = httpx.Timeout(30.0, connect=10.0)  # per operation (M8a: was 60 s)
FT_TO_M = 0.3048
LEVEL_TOLERANCE_M = 1.0  # GTG levels are int(ft*0.3048), IFI levels keep one decimal
EARTH_RADIUS_M = 6371229.0  # shapeOfTheEarth = 6

# product key -> file infix, cycle spacing (h), forecast hours, grid id (wogm.grids.KNOWN_GRIDS)
PRODUCTS: dict[str, dict] = {
    "gtg": {"infix": "gtg.3km.conus", "cycle_hours": 1, "fhrs": tuple(range(0, 19)), "grid": "dafs_conus"},
    "ifi": {"infix": "ifi.3km.conus", "cycle_hours": 1, "fhrs": tuple(range(1, 19)), "grid": "dafs_conus"},
    "ifi_ak": {"infix": "ifi.3km.ak", "cycle_hours": 3, "fhrs": tuple(range(1, 19)), "grid": "dafs_ak"},
}

# Short names for idx variable strings. Fields with tablesVersion=2 numbers that wgrib2
# does not name appear as "var discipline=0 master_table=2 parmcat=19 parm=N".
VAR_ALIASES: dict[str, str] = {
    "EDPARM": "EDPARM",  # GTG combined eddy dissipation parameter (EDR, m^(2/3) s^-1)
    "CATEDR": "CATEDR",  # GTG clear-air turbulence EDR
    "MWTURB": "MWTURB",  # GTG mountain-wave turbulence EDR
    "CIT": "var discipline=0 master_table=2 parmcat=19 parm=50",  # GTG convectively induced EDR
    "MXEDPRM": "MXEDPRM",  # GTG column maximum EDR ("entire atmosphere")
    "ICPRB": "ICPRB",  # IFI icing probability (0-1)
    "SIPD": "SIPD",  # IFI supercooled large droplet potential
    "ICESEV": "var discipline=0 master_table=2 parmcat=19 parm=37",  # IFI severity, table 4.228
}

# Grid keys copied into DataArray attrs for the projected sampler (wogm.grids).
GRID_KEYS = (
    "gridType",
    "Nx",
    "Ny",
    "DxInMetres",
    "DyInMetres",
    "LaDInDegrees",
    "LoVInDegrees",
    "Latin1InDegrees",
    "Latin2InDegrees",
    "orientationOfTheGridInDegrees",
    "latitudeOfFirstGridPointInDegrees",
    "longitudeOfFirstGridPointInDegrees",
    "iScansNegatively",
    "jScansPositively",
    "shapeOfTheEarth",
)


def product_info(product: str) -> dict:
    try:
        return PRODUCTS[product]
    except KeyError:
        raise ValueError(f"unknown DAFS product {product!r}; known: {sorted(PRODUCTS)}") from None


def validate_fhr(product: str, fhr: int) -> int:
    fhrs = product_info(product)["fhrs"]
    if fhr not in fhrs:
        raise ValueError(f"DAFS {product} has forecast hours f{fhrs[0]:03d}-f{fhrs[-1]:03d}, got f{fhr:03d}")
    return fhr


def validate_run(product: str, run: datetime) -> datetime:
    step = product_info(product)["cycle_hours"]
    if run.hour % step:
        raise ValueError(f"DAFS {product} runs are every {step} h, got {run:%Y%m%d%H}")
    return run


def parse_run_id(s: str) -> datetime:
    if not re.fullmatch(r"\d{10}", s):
        raise ValueError(f"run id must be YYYYMMDDHH, got {s!r}")
    return datetime.strptime(s, "%Y%m%d%H").replace(tzinfo=UTC)


def grib_url(run: datetime, product: str, fhr: int) -> str:
    infix = product_info(product)["infix"]
    return f"{NOMADS_BASE}/dafs.{run:%Y%m%d}/dafs.t{run:%H}z.{infix}.f{fhr:03d}.grib2"


def idx_url(run: datetime, product: str, fhr: int) -> str:
    return grib_url(run, product, fhr) + ".idx"


def _client() -> httpx.Client:
    # every request is charged to the NOMADS / AWS budget (wogm.limits; may raise UpstreamBusy)
    return httpx.Client(
        timeout=TIMEOUT,
        headers={"User-Agent": USER_AGENT},
        follow_redirects=True,
        event_hooks=limits.EVENT_HOOKS,
    )


def _hour_floor(now: datetime, step: int = 1) -> datetime:
    now = now.astimezone(UTC) if now.tzinfo else now.replace(tzinfo=UTC)
    return now.replace(hour=now.hour - now.hour % step, minute=0, second=0, microsecond=0)


def latest_run(
    product: str = "gtg",
    fhr: int = 0,
    now: datetime | None = None,
    max_back: int = 6,
    client: httpx.Client | None = None,
    also: tuple[tuple[str, int], ...] = (),
) -> datetime:
    """Newest cycle whose ``product`` f``fhr`` idx exists on NOMADS (HEAD), stepping back
    one cycle at a time for up to ``max_back`` hours.

    ``also`` lists further ``(product, fhr)`` pairs that must exist for the same cycle.
    The HEAD probes may use the NOMADS discovery reserve (M8c, :func:`wogm.limits.discovery`).
    """
    validate_fhr(product, fhr)
    step = product_info(product)["cycle_hours"]
    cycle = _hour_floor(now or datetime.now(UTC), step)
    oldest = cycle - timedelta(hours=max_back)
    own = client is None
    client = client or _client()
    probes = ((product, fhr), *also)
    try:
        with limits.discovery():
            while cycle >= oldest:
                if all(client.head(idx_url(cycle, p, h)).status_code == 200 for p, h in probes):
                    return cycle
                cycle -= timedelta(hours=step)
    finally:
        if own:
            client.close()
    raise RuntimeError(f"no DAFS {product} f{fhr:03d} run found on NOMADS in the last {max_back} h")


def latest_complete_run(now: datetime | None = None, client: httpx.Client | None = None) -> datetime:
    """Newest hourly cycle with the last forecast hour of both CONUS products (GTG and IFI f018)."""
    return latest_run("gtg", 18, now=now, max_back=8, client=client, also=(("ifi", 18),))


def resolve_var(var: str) -> str:
    """Short name (``EDPARM``, ``ICESEV``, ...) or full idx string -> idx variable string."""
    return VAR_ALIASES.get(var.upper(), var)


def var_slug(var: str) -> str:
    """File-name slug for a variable: the short name if one exists."""
    idx_var = resolve_var(var)
    for short, full in VAR_ALIASES.items():
        if full == idx_var:
            return short
    return re.sub(r"[^0-9A-Za-z]+", "-", idx_var).strip("-")


def parse_fl(fl: str | int) -> int:
    """``"FL340"``/``"340"``/``340`` -> 340."""
    if isinstance(fl, int):
        n = fl
    else:
        m = re.fullmatch(r"(?:FL)?(\d{1,3})", fl.strip().upper())
        if not m:
            raise ValueError(f"flight level must look like FL340, got {fl!r}")
        n = int(m.group(1))
    if not 0 <= n <= 600:
        raise ValueError(f"flight level out of range: {fl!r}")
    return n


def fl_to_level_m(fl: str | int) -> float:
    """Flight level (hundreds of feet) -> metres above mean sea level (FL340 -> 10363.2)."""
    return parse_fl(fl) * 100 * FT_TO_M


def level_metres(level: str) -> float | None:
    """``"10363 m above mean sea level"`` -> 10363.0; other level types -> None."""
    m = re.fullmatch(r"([0-9.]+) m above mean sea level", level.strip())
    return float(m.group(1)) if m else None


def find_level(entries: list[IdxEntry], var: str, fl: str | int) -> IdxEntry:
    """The record of ``var`` closest to flight level ``fl`` (within LEVEL_TOLERANCE_M)."""
    idx_var = resolve_var(var)
    target = fl_to_level_m(fl)
    best: tuple[float, IdxEntry] | None = None
    for e in entries:
        if e.var != idx_var:
            continue
        h = level_metres(e.level)
        if h is None:
            continue
        d = abs(h - target)
        if d < LEVEL_TOLERANCE_M and (best is None or d < best[0]):
            best = (d, e)
    if best is None:
        raise KeyError(f"{var} at FL{parse_fl(fl):03d} ({target:.1f} m) not in inventory")
    return best[1]


def find_column(entries: list[IdxEntry], var: str) -> IdxEntry:
    """A record without a height level (e.g. ``MXEDPRM:entire atmosphere``)."""
    return gfs.find_entry(entries, resolve_var(var), "entire atmosphere")


def field_path(
    run: datetime, product: str, fhr: int, var: str, fl: str | int | None, data_dir: Path | None = None
) -> Path:
    base = data_dir or gfs.DATA_DIR
    lev = "col" if fl is None else f"FL{parse_fl(fl):03d}"
    return base / "dafs" / gfs.run_id(run) / f"{product}_{var_slug(var)}_{lev}_f{fhr:03d}.grib2"


def fetch_field(
    run: datetime,
    product: str,
    fhr: int,
    var: str,
    fl: str | int | None,
    data_dir: Path | None = None,
    client: httpx.Client | None = None,
) -> Path:
    """Download one DAFS GRIB2 record (one variable, one level) and return its cached path.

    Raises ``RunNotFound`` when NOMADS has no idx for the run/hour (404: not yet
    published or past retention).
    """
    validate_fhr(product, fhr)
    validate_run(product, run)
    path = field_path(run, product, fhr, var, fl, data_dir)
    if path.exists() and path.stat().st_size > 0:
        return path
    own = client is None
    client = client or _client()
    try:
        r = client.get(idx_url(run, product, fhr))
        if r.status_code == 404:
            raise RunNotFound(f"DAFS {product} run {gfs.run_id(run)} f{fhr:03d} not found on NOMADS")
        r.raise_for_status()
        entries = parse_idx(r.text)
        entry = find_column(entries, var) if fl is None else find_level(entries, var, fl)
        g = client.get(grib_url(run, product, fhr), headers={"Range": entry.range_header})
        g.raise_for_status()
        if g.status_code != 206 and entry.start != 0:
            raise RuntimeError("NOMADS ignored the Range header; refusing a full-file download")
        content = g.content
        if not content.startswith(b"GRIB") or not content.rstrip(b"\n").endswith(b"7777"):
            raise ValueError("NOMADS range response is not one complete GRIB message")
    except (httpx.HTTPError, KeyError, ValueError) as exc:
        raise RuntimeError(
            f"could not fetch DAFS {product} {var} f{fhr:03d} {gfs.run_id(run)}: {exc}"
        ) from exc
    finally:
        if own:
            client.close()
    gfs._write_atomic(path, content)
    return path


def open_field(path: Path) -> xr.DataArray:
    """Open a single-record DAFS GRIB2 file as a float32 (y, x) DataArray with grid attrs.

    Read with eccodes rather than cfgrib: the fields are named ``unknown``
    anyway, and cfgrib would compute 2-D lat/lon arrays (~30 MB) that the
    projected sampler does not need. Missing values become NaN. The attrs
    carry the GRIB grid keys (``GRIB_<key>``), ``earth_radius`` and
    ``wogm_grid = "projected"``, which ``wogm.grids`` uses to sample the field.
    """
    with open(path, "rb") as f:
        gid = eccodes.codes_grib_new_from_file(f)
        if gid is None:
            raise ValueError(f"no GRIB message in {path}")
        try:
            attrs: dict = {}
            for key in GRID_KEYS:
                if eccodes.codes_is_defined(gid, key):
                    attrs[f"GRIB_{key}"] = eccodes.codes_get(gid, key)
            for key in ("discipline", "parameterCategory", "parameterNumber", "dataDate", "dataTime"):
                attrs[f"GRIB_{key}"] = eccodes.codes_get(gid, key)
            nx, ny = int(attrs["GRIB_Nx"]), int(attrs["GRIB_Ny"])
            eccodes.codes_set(gid, "missingValue", 9.999e20)
            values = eccodes.codes_get_values(gid)
        finally:
            eccodes.codes_release(gid)
    shape = int(attrs.get("GRIB_shapeOfTheEarth", 6))
    if shape != 6:
        raise ValueError(f"unexpected shapeOfTheEarth={shape} in {path} (expected 6, sphere R=6371229 m)")
    if attrs.get("GRIB_iScansNegatively", 0) != 0 or attrs.get("GRIB_jScansPositively", 1) != 1:
        raise ValueError(f"unexpected scanning mode in {path}")
    values = np.asarray(values, dtype=np.float64)
    data = np.where(values >= 9.0e20, np.nan, values).astype(np.float32).reshape(ny, nx)
    attrs["earth_radius"] = EARTH_RADIUS_M
    attrs["wogm_grid"] = "projected"
    return xr.DataArray(data, dims=("y", "x"), attrs=attrs, name=path.stem)


def local_runs(data_dir: Path | None = None) -> list[str]:
    """DAFS run ids present in the cache, newest first."""
    base = (data_dir or gfs.DATA_DIR) / "dafs"
    if not base.is_dir():
        return []
    return sorted(
        (p.name for p in base.iterdir() if p.is_dir() and re.fullmatch(r"\d{10}", p.name)), reverse=True
    )


def _cmd_fetch(args: argparse.Namespace) -> int:
    run = latest_run(args.product, args.fhr) if args.latest else parse_run_id(args.run)
    print(gfs.run_id(run))
    try:
        path = fetch_field(run, args.product, args.fhr, args.var, args.fl)
    except RuntimeError as exc:
        print(f"FAILED: {exc}", file=sys.stderr)
        return 1
    print(f"{path} ({path.stat().st_size} bytes)", file=sys.stderr)
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m wogm.dafs", description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("fetch", help="download one DAFS GRIB2 record into data/dafs/<run>/")
    which = f.add_mutually_exclusive_group(required=True)
    which.add_argument("--latest", action="store_true", help="newest cycle on NOMADS with this hour")
    which.add_argument("--run", help="cycle as YYYYMMDDHH")
    f.add_argument("--product", choices=sorted(PRODUCTS), default="gtg")
    f.add_argument("--fhr", type=int, default=1)
    f.add_argument("--var", default="EDPARM", help=f"short name ({', '.join(VAR_ALIASES)}) or idx string")
    f.add_argument("--fl", default="340", help="flight level, e.g. 340 or FL340 (omit with --column)")
    f.add_argument("--column", action="store_true", help="column record (MXEDPRM), no level")
    f.set_defaults(func=_cmd_fetch)
    args = parser.parse_args(argv)
    if args.column:
        args.fl = None
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
