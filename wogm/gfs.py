"""GFS 0.25 degree ingest: latest-run discovery, idx parsing, subset download.

Primary source is the anonymous AWS Open Data bucket ``noaa-gfs-bdp-pds``,
using the ``.idx`` inventory to issue an HTTP Range request for one GRIB2
record. The NOMADS GRIB filter is the fallback (e.g. for the freshest cycle
before it reaches AWS).

CLI::

    python -m wogm.gfs fetch --latest --fhr 0 --var TMP --level "2 m above ground"
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from pathlib import Path

import httpx
import xarray as xr

AWS_BASE = "https://noaa-gfs-bdp-pds.s3.amazonaws.com"
NOMADS_FILTER = "https://nomads.ncep.noaa.gov/cgi-bin/filter_gfs_0p25.pl"
USER_AGENT = "wogm/0.1 (GFS tile viewer)"
TIMEOUT = httpx.Timeout(30.0, connect=10.0)

REPO_ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = Path(os.environ.get("WOGM_DATA_DIR", REPO_ROOT / "data"))


@dataclass(frozen=True)
class IdxEntry:
    """One record of a GRIB2 ``.idx`` inventory.

    ``end`` is the inclusive last byte, or ``None`` for the final record
    (read to end of file).
    """

    num: str
    start: int
    end: int | None
    date: str
    var: str
    level: str
    forecast: str

    @property
    def range_header(self) -> str:
        return f"bytes={self.start}-" + ("" if self.end is None else str(self.end))


class RunNotFound(RuntimeError):
    """Neither AWS nor NOMADS has the requested run (missing, not yet published, or expired)."""


# NOMADS answers 403 (not 404) with one of these messages for future or expired runs.
_NOMADS_MISSING_MARKERS = ("not yet available", "no longer available", "has expired")


def _nomads_says_missing(r: httpx.Response) -> bool:
    if r.status_code == 404:
        return True
    return r.status_code == 403 and any(m in r.text for m in _NOMADS_MISSING_MARKERS)


def run_id(run: datetime) -> str:
    return run.strftime("%Y%m%d%H")


def parse_run_id(s: str) -> datetime:
    if not re.fullmatch(r"\d{10}", s):
        raise ValueError(f"run id must be YYYYMMDDHH, got {s!r}")
    run = datetime.strptime(s, "%Y%m%d%H").replace(tzinfo=UTC)
    if run.hour % 6:
        raise ValueError(f"GFS cycles are 00/06/12/18, got {s!r}")
    return run


def _cycle_floor(now: datetime) -> datetime:
    now = now.astimezone(UTC) if now.tzinfo else now.replace(tzinfo=UTC)
    return now.replace(hour=now.hour - now.hour % 6, minute=0, second=0, microsecond=0)


def _file_stem(run: datetime, fhr: int) -> str:
    return f"gfs.t{run:%H}z.pgrb2.0p25.f{fhr:03d}"


def aws_grib_url(run: datetime, fhr: int) -> str:
    return f"{AWS_BASE}/gfs.{run:%Y%m%d}/{run:%H}/atmos/{_file_stem(run, fhr)}"


def aws_idx_url(run: datetime, fhr: int) -> str:
    return aws_grib_url(run, fhr) + ".idx"


def _client() -> httpx.Client:
    return httpx.Client(timeout=TIMEOUT, headers={"User-Agent": USER_AGENT}, follow_redirects=True)


def latest_run(now: datetime | None = None, max_back: int = 8, fhr: int = 0) -> datetime:
    """Newest cycle whose f``fhr`` idx exists on AWS, stepping back 6 h at a time."""
    cycle = _cycle_floor(now or datetime.now(UTC))
    with _client() as client:
        for _ in range(max_back):
            r = client.head(aws_idx_url(cycle, fhr))
            if r.status_code == 200:
                return cycle
            cycle -= timedelta(hours=6)
    raise RuntimeError(f"no GFS run found on AWS in the last {max_back * 6} h")


def parse_idx(text: str) -> list[IdxEntry]:
    """Parse a wgrib2-style inventory into entries with inclusive byte ranges.

    Lines look like ``580:402249307:d=2026120918:TMP:2 m above ground:anl:``.
    Sub-records (``12.1``, ``12.2``) share an offset; the end of each record is
    one byte before the next *larger* offset.
    """
    rows: list[tuple[str, int, str, str, str, str]] = []
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(":")
        if len(parts) < 6:
            raise ValueError(f"malformed idx line: {line!r}")
        num, offset, date, var, level, forecast = parts[:6]
        rows.append((num, int(offset), date.removeprefix("d="), var, level, forecast))

    entries: list[IdxEntry] = []
    for i, (num, start, date, var, level, forecast) in enumerate(rows):
        end: int | None = None
        for _, nxt, *_rest in rows[i + 1 :]:
            if nxt > start:
                end = nxt - 1
                break
        entries.append(IdxEntry(num, start, end, date, var, level, forecast))
    return entries


def find_entry(entries: list[IdxEntry], var: str, level: str) -> IdxEntry:
    for e in entries:
        if e.var == var and e.level == level:
            return e
    raise KeyError(f"{var}:{level} not in inventory")


def level_slug(level: str) -> str:
    """``"2 m above ground"`` -> ``"2m"``; ``"500 mb"`` -> ``"500mb"``."""
    return re.sub(r"[^0-9A-Za-z]+", "", level.replace("above ground", ""))


def field_path(run: datetime, fhr: int, var: str, level: str, data_dir: Path | None = None) -> Path:
    base = data_dir or DATA_DIR
    return base / "gfs" / run_id(run) / f"{var}_{level_slug(level)}_f{fhr:03d}.grib2"


def _nomads_params(run: datetime, fhr: int, var: str, level: str) -> dict[str, str]:
    return {
        "dir": f"/gfs.{run:%Y%m%d}/{run:%H}/atmos",
        "file": _file_stem(run, fhr),
        f"var_{var}": "on",
        "lev_" + re.sub(r"[^0-9A-Za-z]+", "_", level).strip("_"): "on",
    }


def _write_atomic(path: Path, content: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".part")
    tmp.write_bytes(content)
    tmp.replace(path)


def fetch_field(
    run: datetime,
    fhr: int = 0,
    var: str = "TMP",
    level: str = "2 m above ground",
    data_dir: Path | None = None,
) -> Path:
    """Download one GRIB2 record to the cache and return its path (cached)."""
    path = field_path(run, fhr, var, level, data_dir)
    if path.exists() and path.stat().st_size > 0:
        return path
    errors: list[str] = []
    aws_missing = nomads_missing = False
    with _client() as client:
        try:
            r = client.get(aws_idx_url(run, fhr))
            aws_missing = r.status_code == 404
            r.raise_for_status()
            entry = find_entry(parse_idx(r.text), var, level)
            g = client.get(aws_grib_url(run, fhr), headers={"Range": entry.range_header})
            g.raise_for_status()
            if not g.content.startswith(b"GRIB"):
                raise ValueError("AWS range response is not a GRIB message")
            _write_atomic(path, g.content)
            return path
        except (httpx.HTTPError, KeyError, ValueError) as exc:
            errors.append(f"AWS: {exc}")
        try:
            g = client.get(NOMADS_FILTER, params=_nomads_params(run, fhr, var, level))
            nomads_missing = _nomads_says_missing(g)
            g.raise_for_status()
            if not g.content.startswith(b"GRIB"):
                raise ValueError("NOMADS response is not a GRIB message")
            _write_atomic(path, g.content)
            return path
        except (httpx.HTTPError, ValueError) as exc:
            errors.append(f"NOMADS: {exc}")
    if aws_missing and nomads_missing:
        raise RunNotFound(f"GFS run {run_id(run)} f{fhr:03d} not found on AWS or NOMADS")
    raise RuntimeError(f"could not fetch {var}:{level} f{fhr:03d} for {run_id(run)}: " + "; ".join(errors))


def open_field(path: Path) -> xr.DataArray:
    """Open a single-record GRIB2 file as an in-memory DataArray (lat, lon)."""
    # indexpath="" stops cfgrib from writing *.idx sidecar files into the cache.
    with xr.open_dataset(path, engine="cfgrib", backend_kwargs={"indexpath": ""}) as ds:
        names = list(ds.data_vars)
        if len(names) != 1:
            raise ValueError(f"expected one variable in {path}, found {names}")
        return ds[names[0]].load()


def local_runs(data_dir: Path | None = None) -> list[str]:
    """Run ids present in the cache, newest first."""
    base = (data_dir or DATA_DIR) / "gfs"
    if not base.is_dir():
        return []
    return sorted(
        (p.name for p in base.iterdir() if p.is_dir() and re.fullmatch(r"\d{10}", p.name)), reverse=True
    )


def _cmd_fetch(args: argparse.Namespace) -> int:
    run = latest_run() if args.latest else parse_run_id(args.run)
    path = fetch_field(run, args.fhr, args.var, args.level)
    print(run_id(run))
    print(f"{path} ({path.stat().st_size} bytes)", file=sys.stderr)
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m wogm.gfs", description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("fetch", help="download one GRIB2 field into data/gfs/<run>/")
    which = f.add_mutually_exclusive_group(required=True)
    which.add_argument("--latest", action="store_true", help="newest cycle available on AWS")
    which.add_argument("--run", help="cycle as YYYYMMDDHH")
    f.add_argument("--fhr", type=int, default=0)
    f.add_argument("--var", default="TMP")
    f.add_argument("--level", default="2 m above ground")
    f.set_defaults(func=_cmd_fetch)
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
