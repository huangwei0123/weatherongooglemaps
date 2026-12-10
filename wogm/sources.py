"""Data sources: per-source run-id rules, latest-run discovery and forecast hours.

A layer names its source (``Layer.source``); the app asks the source to
validate run ids and to find the latest run. GFS has 6-hourly cycles. DAFS
(M4a) will add an hourly source with product-specific forecast hours.
"""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from pathlib import Path

from wogm import gfs

GFS_FHRS: tuple[int, ...] = tuple(range(0, 49, 3))  # f000-f048 every 3 h (user answer 2026-12-09)
MANIFEST_MAX_AGE = timedelta(hours=48)  # older manifests are ignored by latest-run lookups


@dataclass(frozen=True)
class Source:
    name: str
    title: str
    cycle_hours: int  # runs exist every N hours (GFS 6, DAFS 1)
    fhrs: tuple[int, ...]
    discover: Callable[[], str] = field(repr=False)  # network latest-run discovery -> run id
    latest_manifest: Callable[[Path | None], dict | None] = field(repr=False)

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


SOURCES: dict[str, Source] = {
    "gfs": Source(
        name="gfs",
        title="GFS 0.25°",
        cycle_hours=6,
        fhrs=GFS_FHRS,
        discover=_gfs_discover,
        latest_manifest=gfs.latest_manifest,
    ),
}


def get_source(name: str) -> Source:
    try:
        return SOURCES[name]
    except KeyError:
        raise KeyError(f"unknown source {name!r}") from None
