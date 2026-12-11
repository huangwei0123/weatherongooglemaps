"""Server settings, read once from ``WOGM_*`` environment variables (M8a).

Every limit that protects upstream services (NOAA NOMADS, AWS Open Data) or the
host lives here, so operators change one place. Defaults are the planner's
values accepted by the user (harness/PLAN.md, decision 5). No ``.env`` loader yet (M8).

Tests override settings by monkeypatching ``wogm.config.settings`` with
``Settings(...)`` or ``from_env({...})``; code must therefore read
``config.settings.<name>`` at call time instead of importing the object.

``WOGM_DATA_DIR`` stays in ``wogm.gfs`` (it is needed before any other module loads).
"""

from __future__ import annotations

import os
from collections.abc import Mapping
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    # Run window: explicit ``run`` ids outside the newest N cycles of a source get 404.
    keep_runs_gfs: int = 4  # 6-hourly cycles -> 24 h
    keep_runs_dafs: int = 6  # hourly cycles -> 6 h
    keep_runs_gtgn: int = 8  # 15-min nowcasts -> 2 h (M4b)
    # Process-wide upstream budgets (HTTP requests per sliding minute, per host family).
    nomads_per_min: int = 60  # NOMADS allows 120 hits/min per IP (2021 notice); we use half
    aws_per_min: int = 120
    # Field loads (download + decode) running at the same time.
    max_concurrent_downloads: int = 4
    # Seconds a request waits for a free download slot before answering 503 + Retry-After.
    download_wait_s: float = 15.0
    # Width (grid cells, 3 km each) of the transparent strip along the DAFS GTG eastern
    # boundary (M5c; measured band 9-12 cells). 0 disables the mask.
    gtg_east_edge_mask: int = 12

    def keep_runs(self, source: str) -> int:
        """Run-window length for a source name (``gfs``, ``dafs``, ``gtgn``)."""
        try:
            return {"gfs": self.keep_runs_gfs, "dafs": self.keep_runs_dafs, "gtgn": self.keep_runs_gtgn}[
                source
            ]
        except KeyError:
            raise KeyError(f"no run window configured for source {source!r}") from None


def env_int(env: Mapping[str, str], name: str, default: int, lo: int, hi: int) -> int:
    """Integer env var with bounds; empty/unset -> default; anything else invalid -> ValueError."""
    raw = env.get(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
    except ValueError as exc:
        raise ValueError(f"{name} must be an integer, got {raw!r}") from exc
    if not (lo <= value <= hi):
        raise ValueError(f"{name} must be in {lo}..{hi}, got {value}")
    return value


def from_env(env: Mapping[str, str] | None = None) -> Settings:
    """Build settings from ``env`` (default: ``os.environ``)."""
    e = os.environ if env is None else env
    d = Settings()
    return Settings(
        keep_runs_gfs=env_int(e, "WOGM_KEEP_RUNS_GFS", d.keep_runs_gfs, 1, 200),
        keep_runs_dafs=env_int(e, "WOGM_KEEP_RUNS_DAFS", d.keep_runs_dafs, 1, 200),
        keep_runs_gtgn=env_int(e, "WOGM_KEEP_RUNS_GTGN", d.keep_runs_gtgn, 1, 200),
        nomads_per_min=env_int(e, "WOGM_NOMADS_PER_MIN", d.nomads_per_min, 1, 10_000),
        aws_per_min=env_int(e, "WOGM_AWS_PER_MIN", d.aws_per_min, 1, 10_000),
        max_concurrent_downloads=env_int(
            e, "WOGM_MAX_CONCURRENT_DOWNLOADS", d.max_concurrent_downloads, 1, 64
        ),
        gtg_east_edge_mask=env_int(e, "WOGM_GTG_EAST_EDGE_MASK", d.gtg_east_edge_mask, 0, 200),
    )


settings: Settings = from_env()
