"""Data sources: per-source run-id rules, latest-run discovery and forecast hours.

A layer names its source (``Layer.source``); the app asks the source to
validate run ids and to find the latest run. GFS has 6-hourly cycles. NOAA
DAFS (GTG turbulence, IFI icing; M4a) has hourly cycles with product-specific
forecast hours (GTG f000-f018, IFI f001-f018); its layers carry their own fhrs.
"""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from pathlib import Path

from wogm import config, dafs, gfs

GFS_FHRS: tuple[int, ...] = tuple(range(0, 49, 3))  # f000-f048 every 3 h (user answer 2026-12-09)
DAFS_GTG_FHRS: tuple[int, ...] = dafs.PRODUCTS["gtg"]["fhrs"]  # f000-f018 hourly
DAFS_IFI_FHRS: tuple[int, ...] = dafs.PRODUCTS["ifi"]["fhrs"]  # f001-f018 hourly (no f000)
MANIFEST_MAX_AGE = timedelta(hours=48)  # older manifests are ignored by latest-run lookups


@dataclass(frozen=True)
class Source:
    name: str
    title: str
    cycle_hours: int  # runs exist every N hours (GFS 6, DAFS 1)
    fhrs: tuple[int, ...]
    discover: Callable[[], str] = field(repr=False)  # network latest-run discovery -> run id
    latest_manifest: Callable[[Path | None], dict | None] = field(repr=False)
    local_runs: Callable[[Path | None], list[str]] = field(repr=False, default=lambda data_dir=None: [])

    def validate_run(self, run_id: str) -> datetime:
        """Parse ``YYYYMMDDHH`` and check it falls on this source's cycle; ``ValueError`` otherwise."""
        if not re.fullmatch(r"\d{10}", run_id):
            raise ValueError(f"run id must be YYYYMMDDHH, got {run_id!r}")
        try:
            run = datetime.strptime(run_id, "%Y%m%d%H").replace(tzinfo=UTC)
        except ValueError as exc:
            raise ValueError(f"invalid run id {run_id!r}: {exc}") from None
        if run.hour % self.cycle_hours:
            raise ValueError(f"{self.title} runs are every {self.cycle_hours} h, got {run_id!r}")
        return run

    def allowed_runs(self, latest: str, n: int | None = None) -> list[str]:
        """The served run window: ``latest`` and the ``n - 1`` cycles before it, newest first.

        ``n`` defaults to ``WOGM_KEEP_RUNS_<SOURCE>`` (wogm.config). Explicit runs outside this
        window are refused before any download (M8a), so the AWS multi-year GFS archive and
        old NOMADS cycles cannot be pulled through the tile endpoint.
        """
        count = config.settings.keep_runs(self.name) if n is None else n
        newest = self.validate_run(latest)
        step = timedelta(hours=self.cycle_hours)
        return [(newest - k * step).strftime("%Y%m%d%H") for k in range(count)]

    def latest_run(self) -> str:
        """Newest run available upstream (network)."""
        return self.discover()

    def manifest_run(self, data_dir: Path | None = None, now: datetime | None = None) -> dict | None:
        """Manifest of the newest locally fetched run, if it is younger than MANIFEST_MAX_AGE."""
        m = self.latest_manifest(data_dir)
        if m is None:
            return None
        run = self.validate_run(m["run"])
        if (now or datetime.now(UTC)) - run > MANIFEST_MAX_AGE:
            return None
        return m


def _gfs_discover() -> str:
    return gfs.run_id(gfs.latest_run())


def _dafs_discover() -> str:
    # The newest cycle that already has the last hour of both CONUS products, so the
    # whole f000/f001-f018 slider range of GTG and IFI comes from one run.
    return gfs.run_id(dafs.latest_complete_run())


def _no_manifest(data_dir: Path | None = None) -> dict | None:
    return None


SOURCES: dict[str, Source] = {
    "gfs": Source(
        name="gfs",
        title="GFS 0.25°",
        cycle_hours=6,
        fhrs=GFS_FHRS,
        discover=_gfs_discover,
        latest_manifest=gfs.latest_manifest,
        local_runs=gfs.local_runs,
    ),
    "dafs": Source(
        name="dafs",
        title="NOAA DAFS",
        cycle_hours=1,
        fhrs=tuple(sorted(set(DAFS_GTG_FHRS) | set(DAFS_IFI_FHRS))),
        discover=_dafs_discover,
        latest_manifest=_no_manifest,
        local_runs=dafs.local_runs,
    ),
}


def get_source(name: str) -> Source:
    try:
        return SOURCES[name]
    except KeyError:
        raise KeyError(f"unknown source {name!r}") from None
