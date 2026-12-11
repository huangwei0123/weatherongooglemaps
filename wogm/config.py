"""Server settings, read once from ``WOGM_*`` environment variables (M8a).

Every limit that protects upstream services (NOAA NOMADS, AWS Open Data) or the
host lives here, so operators change one place. Defaults are the planner's
values accepted by the user (harness/PLAN.md, decision 5). No ``.env`` loader yet (M8).

Tests override settings by monkeypatching ``wogm.config.settings`` with
``Settings(...)`` or ``from_env({...})``; code must therefore read
``config.settings.<name>`` at call time instead of importing the object.

M8b adds the disk-cache caps, the per-client rate limits, ``WOGM_TRUST_PROXY`` and ``WOGM_DOCS``.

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
    # Disk caches (M8b): rendered tiles under data/tiles, GRIB records under data/gfs + data/dafs.
    # Pruning deletes out-of-window runs first, then the oldest files, down to 90 % of the cap.
    tile_cache_mb: int = 2048
    grib_cache_mb: int = 3072
    # Background pruning: every ``prune_interval_s`` or after ``prune_every_files`` new files.
    prune_interval_s: float = 600.0
    prune_every_files: int = 500
    # Per-client token buckets (M8b), keyed by client IP. Over the limit -> 429 + Retry-After.
    # Tile defaults raised by user decision (2026-12-11): 120/600 gave 429s on a 4K load, fast
    # zoom/pan and hourly slider stepping; 600/1200 measured 0 x 429 in all three (WORKLOG M8b).
    tile_rate_per_min: int = 1200  # all tile requests (cached or not): refill rate
    tile_burst: int = 600  # tile bucket size: requests a client may send at once
    cold_tile_per_min: int = 30  # tile requests that had to load their field (download or decode)
    api_rate_per_min: int = 30  # AWC proxy endpoints (/api/pireps, /api/advisories)
    max_tracked_clients: int = 10_000  # LRU bound on the number of tracked client addresses
    # Number of reverse proxies in front of the server whose X-Forwarded-For entries are trusted.
    # 0 (default): use the TCP peer address and ignore X-Forwarded-For. 1: one proxy (nginx,
    # Caddy, ...) -> the rightmost X-Forwarded-For entry, i.e. the address that proxy saw.
    trust_proxy: int = 0
    # Serve /docs, /redoc and /openapi.json (WOGM_DOCS=0 hides them, e.g. on public hosts).
    docs: bool = True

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


def env_bool(env: Mapping[str, str], name: str, default: bool) -> bool:
    """Boolean env var: 1/true/yes/on or 0/false/no/off (any case); empty/unset -> default."""
    raw = env.get(name, "").strip().lower()
    if not raw:
        return default
    if raw in {"1", "true", "yes", "on"}:
        return True
    if raw in {"0", "false", "no", "off"}:
        return False
    raise ValueError(f"{name} must be 0 or 1, got {raw!r}")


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
        tile_cache_mb=env_int(e, "WOGM_TILE_CACHE_MB", d.tile_cache_mb, 1, 10_000_000),
        grib_cache_mb=env_int(e, "WOGM_GRIB_CACHE_MB", d.grib_cache_mb, 1, 10_000_000),
        tile_rate_per_min=env_int(e, "WOGM_TILE_RATE_PER_MIN", d.tile_rate_per_min, 1, 1_000_000),
        tile_burst=env_int(e, "WOGM_TILE_BURST", d.tile_burst, 1, 1_000_000),
        cold_tile_per_min=env_int(e, "WOGM_COLD_TILE_PER_MIN", d.cold_tile_per_min, 1, 1_000_000),
        api_rate_per_min=env_int(e, "WOGM_API_RATE_PER_MIN", d.api_rate_per_min, 1, 1_000_000),
        trust_proxy=env_int(e, "WOGM_TRUST_PROXY", d.trust_proxy, 0, 5),
        docs=env_bool(e, "WOGM_DOCS", d.docs),
    )


settings: Settings = from_env()
