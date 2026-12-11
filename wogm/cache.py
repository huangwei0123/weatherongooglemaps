"""Disk-cache accounting and pruning (M8b): rendered tiles and downloaded GRIB records.

Two caches under the data dir, each with its own cap:

- tiles: ``data/tiles/<layer cache name>/<run>/<fhr>/<level>/<z>/<x>/<y>.png``
  (``WOGM_TILE_CACHE_MB``, default 2048)
- GRIB: ``data/gfs/<run>/*.grib2`` and ``data/dafs/<run>/*.grib2`` together
  (``WOGM_GRIB_CACHE_MB``, default 3072)

:func:`prune` works in two phases until a cache is at or below 90 % of its cap: first it deletes
whole runs outside the M8a served window (and tile dirs of stale layer variants such as the
pre-mask ``gtg_edr``), then the oldest remaining files by mtime.

Safety: nothing outside the configured data dir is ever touched. Every path is resolved and must
stay inside the data dir; symlinks and junctions are neither followed nor deleted, and a cache
root that is itself a link is skipped. Files that vanish or are locked (Windows) while pruning
are skipped. Readers tolerate a tile disappearing between ``exists()`` and reading it
(``wogm.app`` re-renders), and a GRIB load that hits ``FileNotFoundError`` is retried once.

The server prunes in a background thread (:class:`Pruner`): at startup, then every
``prune_interval_s`` (10 min) or after ``prune_every_files`` (500) new cache files, whichever comes
first; never inside a request or a field lock. CLI: ``python -m wogm.cache prune`` / ``du``.
"""

from __future__ import annotations

import argparse
import logging
import math
import os
import re
import sys
import threading
import time
from collections.abc import Callable, Iterator, Mapping
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from pathlib import Path

from wogm import config, gfs
from wogm.layers import LAYERS
from wogm.sources import SOURCES

log = logging.getLogger("wogm")

TILES = "tiles"
GRIB_DIRS: dict[str, str] = {"gfs": "gfs", "dafs": "dafs"}  # data subdir -> source name
PRUNE_TARGET = 0.9  # prune down to 90 % of the cap
PART_GRACE_S = 3600.0  # in-progress ``*.part`` downloads/renders younger than this are never deleted
DIR_GRACE_S = 60.0  # empty directories younger than this are kept (a writer may be about to use them)
KEEP_NAMES = frozenset({"manifest.json"})  # tiny run metadata, removed only with its whole run
RUN_RE = re.compile(r"\d{10}")
MB = 1024 * 1024


@dataclass
class CacheFile:
    path: Path
    size: int  # bytes on disk (allocation where the OS reports it)
    mtime: float
    run: str | None  # run id from the path, if any
    source: str | None  # wogm.sources name the run belongs to
    stale: bool = False  # belongs to a tile dir of a layer variant no longer produced


@dataclass
class PruneResult:
    name: str
    cap_bytes: int
    before_bytes: int = 0
    after_bytes: int = 0
    deleted_files: int = 0
    deleted_bytes: int = 0
    window_files: int = 0  # deleted in phase 1 (out-of-window runs, stale tile dirs)
    skipped: list[str] = field(default_factory=list)  # refused roots/paths (links, outside data dir)

    def summary(self) -> str:
        return (
            f"{self.name}: {self.before_bytes / MB:.1f} MB -> {self.after_bytes / MB:.1f} MB "
            f"(cap {self.cap_bytes / MB:.0f} MB; deleted {self.deleted_files} files, "
            f"{self.deleted_bytes / MB:.1f} MB, {self.window_files} of them out-of-window/stale)"
        )


def disk_size(st: os.stat_result) -> int:
    """Bytes a file occupies: the allocation (``st_blocks``) where reported, else size rounded up
    to 4 KiB clusters (Windows). Conservative, so the cap holds for ``du`` as well."""
    blocks = getattr(st, "st_blocks", None)
    if blocks is not None:
        return max(int(blocks) * 512, 0)
    return math.ceil(st.st_size / 4096) * 4096


def _is_link(entry: os.DirEntry | Path) -> bool:
    """Symlink or (Windows) directory junction; both are never followed or deleted."""
    try:
        return entry.is_symlink() or entry.is_junction()
    except OSError:
        return True  # cannot tell: treat as a link and leave it alone


def _inside(path: Path, root: Path) -> bool:
    """``path`` (resolved, following any links in it) lies inside ``root`` (already resolved)."""
    try:
        return path.resolve(strict=False).is_relative_to(root)
    except OSError:
        return False


def _cache_root(data_dir: Path, sub: str, result: PruneResult) -> tuple[Path, Path] | None:
    """(resolved data dir, cache root) or None when the root is missing, a link or escapes."""
    root = data_dir.resolve()
    top = data_dir / sub
    if _is_link(top):
        result.skipped.append(f"{top} is a symlink/junction; not pruned")
        log.warning("cache prune: %s is a symlink/junction; skipped", top)
        return None
    if not top.is_dir():
        return None
    if not _inside(top, root):
        result.skipped.append(f"{top} resolves outside {root}; not pruned")
        log.warning("cache prune: %s resolves outside the data dir; skipped", top)
        return None
    return root, top


def _walk(top: Path, root: Path, skipped: list[str]) -> Iterator[tuple[Path, os.stat_result]]:
    """Regular files below ``top``; links are skipped and never followed."""
    try:
        entries = list(os.scandir(top))
    except OSError:
        return
    for entry in entries:
        path = Path(entry.path)
        try:
            if _is_link(entry):
                skipped.append(f"{path} (link)")
                continue
            if entry.is_dir(follow_symlinks=False):
                yield from _walk(path, root, skipped)
            elif entry.is_file(follow_symlinks=False):
                yield path, entry.stat(follow_symlinks=False)
        except OSError:  # vanished while scanning
            continue


def _layer_cache_names() -> tuple[dict[str, str], set[str]]:
    """Current tile dir names -> source, and the set of known layer base names."""
    current = {lyr.cache_name(): lyr.source for lyr in LAYERS.values()}
    return current, set(LAYERS)


def scan_tiles(data_dir: Path, result: PruneResult | None = None) -> list[CacheFile]:
    result = result or PruneResult("tiles", 0)
    found = _cache_root(data_dir, TILES, result)
    if found is None:
        return []
    root, top = found
    current, known = _layer_cache_names()
    files: list[CacheFile] = []
    for path, st in _walk(top, root, result.skipped):
        parts = path.relative_to(top).parts
        name = parts[0] if len(parts) > 1 else ""
        run = parts[1] if len(parts) > 2 and RUN_RE.fullmatch(parts[1]) else None
        source = current.get(name)
        stale = source is None and name.split("@")[0] in known  # e.g. pre-mask gtg_edr
        files.append(CacheFile(path, disk_size(st), st.st_mtime, run, source, stale))
    return files


def scan_grib(data_dir: Path, result: PruneResult | None = None) -> list[CacheFile]:
    result = result or PruneResult("grib", 0)
    files: list[CacheFile] = []
    for sub, source in GRIB_DIRS.items():
        found = _cache_root(data_dir, sub, result)
        if found is None:
            continue
        root, top = found
        for path, st in _walk(top, root, result.skipped):
            parts = path.relative_to(top).parts
            run = parts[0] if len(parts) > 1 and RUN_RE.fullmatch(parts[0]) else None
            files.append(CacheFile(path, disk_size(st), st.st_mtime, run, source))
    return files


def cache_sizes(data_dir: Path | None = None) -> dict[str, int]:
    """Bytes used by the tile cache and the GRIB cache."""
    d = data_dir or gfs.DATA_DIR
    return {"tiles": sum(f.size for f in scan_tiles(d)), "grib": sum(f.size for f in scan_grib(d))}


def windows(
    files: list[CacheFile], latest: Mapping[str, str] | None = None, now: datetime | None = None
) -> dict[str, set[str]]:
    """Served run window per source (M8a ``Source.allowed_runs``), offline.

    The newest run is the newer of ``latest[source]`` (the server's discovered latest run) and
    the newest run id on disk. Run ids more than one cycle in the future are ignored, so a stray
    directory cannot push the window forward and expire every real run.
    """
    now = now or datetime.now(UTC)
    newest: dict[str, str] = {}
    candidates = [(f.source, f.run) for f in files if f.source and f.run]
    candidates += [(s, r) for s, r in (latest or {}).items()]
    for source, run in candidates:
        src = SOURCES.get(source)
        if src is None:
            continue
        try:
            t = src.validate_run(run)
        except ValueError:
            continue
        if t > now + timedelta(hours=src.cycle_hours):
            continue
        if run > newest.get(source, ""):
            newest[source] = run
    return {s: set(SOURCES[s].allowed_runs(r)) for s, r in newest.items()}


def _delete(path: Path, root: Path) -> bool:
    """Unlink one regular file inside ``root``; False if refused, vanished or locked."""
    if _is_link(path) or not _inside(path, root):
        return False
    try:
        path.unlink()
        return True
    except OSError:  # vanished, locked by a reader (Windows), or not a file
        return False


def _remove_empty_dirs(top: Path, root: Path, touched: set[Path], grace_s: float) -> bool:
    """Remove empty dirs below ``top`` (bottom-up, never ``top``). Links are neither followed nor
    removed. A dir this prune did not empty itself (not in ``touched``) is kept while it was
    modified within ``grace_s`` (a writer may have just created it). True if a child was removed."""
    removed_any = False
    try:
        entries = list(os.scandir(top))
    except OSError:
        return False
    for entry in entries:
        try:
            if _is_link(entry) or not entry.is_dir(follow_symlinks=False):
                continue
        except OSError:
            continue
        d = Path(entry.path)
        if _remove_empty_dirs(d, root, touched, grace_s):
            touched.add(d)
        try:
            if not _inside(d, root):
                continue
            if d not in touched and time.time() - d.stat(follow_symlinks=False).st_mtime < grace_s:
                continue
            d.rmdir()  # fails (OSError) if not empty
            removed_any = True
        except OSError:
            continue
    return removed_any


def _prune_files(
    result: PruneResult,
    files: list[CacheFile],
    root: Path,
    tops: list[Path],
    latest: Mapping[str, str] | None,
    now_ts: float,
    dir_grace_s: float,
) -> PruneResult:
    result.before_bytes = sum(f.size for f in files)
    target = int(result.cap_bytes * PRUNE_TARGET)
    total = result.before_bytes
    touched: set[Path] = set()  # dirs this pass deleted files from

    def removable(f: CacheFile) -> bool:
        if ".part" in f.path.name and now_ts - f.mtime < PART_GRACE_S:
            return False  # a download or tile write in progress
        return True

    if total > target:
        win = windows(files, latest)
        # Phase 1: runs outside the served window, then tiles of stale layer variants.
        phase1 = [f for f in files if f.stale or (f.run and f.source in win and f.run not in win[f.source])]
        phase1.sort(key=lambda f: f.mtime)
        remaining = {id(f) for f in files}
        for f in phase1:
            if total <= target:
                break
            if removable(f) and _delete(f.path, root):
                touched.add(f.path.parent)
                total -= f.size
                result.deleted_files += 1
                result.deleted_bytes += f.size
                result.window_files += 1
                remaining.discard(id(f))
        # Phase 2: oldest files first.
        rest = sorted((f for f in files if id(f) in remaining), key=lambda f: f.mtime)
        for f in rest:
            if total <= target:
                break
            if f.path.name in KEEP_NAMES or not removable(f):
                continue
            if _delete(f.path, root):
                touched.add(f.path.parent)
                total -= f.size
                result.deleted_files += 1
                result.deleted_bytes += f.size
    for top in tops:
        _remove_empty_dirs(top, root, touched, dir_grace_s)
    result.after_bytes = total
    return result


def prune_tiles(
    data_dir: Path,
    cap_bytes: int,
    latest: Mapping[str, str] | None = None,
    dir_grace_s: float = DIR_GRACE_S,
) -> PruneResult:
    result = PruneResult("tiles", cap_bytes)
    files = scan_tiles(data_dir, result)
    found = _cache_root(data_dir, TILES, PruneResult("tiles", 0))
    if found is None:
        return result
    root, top = found
    return _prune_files(result, files, root, [top], latest, time.time(), dir_grace_s)


def prune_grib(
    data_dir: Path,
    cap_bytes: int,
    latest: Mapping[str, str] | None = None,
    dir_grace_s: float = DIR_GRACE_S,
) -> PruneResult:
    result = PruneResult("grib", cap_bytes)
    files = scan_grib(data_dir, result)
    root = data_dir.resolve()
    tops = []
    for sub in GRIB_DIRS:
        found = _cache_root(data_dir, sub, PruneResult("grib", 0))
        if found is not None:
            tops.append(found[1])
    return _prune_files(result, files, root, tops, latest, time.time(), dir_grace_s)


def prune(
    data_dir: Path | None = None,
    settings: config.Settings | None = None,
    latest: Mapping[str, str] | None = None,
) -> list[PruneResult]:
    """Prune both caches to their caps (``WOGM_TILE_CACHE_MB``, ``WOGM_GRIB_CACHE_MB``)."""
    d = data_dir or gfs.DATA_DIR
    s = settings or config.settings
    return [
        prune_tiles(d, s.tile_cache_mb * MB, latest),
        prune_grib(d, s.grib_cache_mb * MB, latest),
    ]


class Pruner:
    """Background pruning thread: once at start, then every ``interval_s`` or after ``every_files``
    calls of :meth:`note_new_file`, whichever comes first. Never runs on a request thread."""

    def __init__(
        self,
        data_dir: Callable[[], Path],
        latest: Callable[[], Mapping[str, str]] = dict,
        interval_s: float | None = None,
        every_files: int | None = None,
    ) -> None:
        self.data_dir = data_dir
        self.latest = latest
        self.interval_s = config.settings.prune_interval_s if interval_s is None else interval_s
        self.every_files = config.settings.prune_every_files if every_files is None else every_files
        self._new_files = 0
        self._lock = threading.Lock()
        self._wake = threading.Event()
        self._stop = threading.Event()
        self._thread: threading.Thread | None = None
        self.runs = 0  # completed prune passes (diagnostics/tests)
        self.last: list[PruneResult] = []

    def note_new_file(self, n: int = 1) -> None:
        """Count new cache files; wakes the thread after ``every_files`` (cheap, request-safe)."""
        with self._lock:
            self._new_files += n
            if self._new_files >= self.every_files:
                self._wake.set()

    def run_once(self) -> list[PruneResult]:
        with self._lock:
            self._new_files = 0
            self._wake.clear()
        try:
            results = prune(self.data_dir(), latest=self.latest())
        except Exception:  # never let the pruner die
            log.exception("cache prune failed")
            results = []
        for r in results:
            if r.deleted_files:
                log.info("cache prune %s", r.summary())
        self.last = results
        self.runs += 1
        return results

    def _loop(self) -> None:
        while not self._stop.is_set():
            self.run_once()
            self._wake.wait(self.interval_s)

    def start(self) -> None:
        if self._thread is not None and self._thread.is_alive():
            return
        self._stop.clear()
        self._thread = threading.Thread(target=self._loop, name="wogm-cache-prune", daemon=True)
        self._thread.start()

    def stop(self, timeout: float = 5.0) -> None:
        self._stop.set()
        self._wake.set()
        if self._thread is not None:
            self._thread.join(timeout)
            self._thread = None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m wogm.cache", description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("prune", help="prune the tile and GRIB caches to WOGM_TILE_CACHE_MB / WOGM_GRIB_CACHE_MB")
    sub.add_parser("du", help="print the size of the tile and GRIB caches")
    args = parser.parse_args(argv)
    d = gfs.DATA_DIR
    s = config.settings
    if args.cmd == "du":
        sizes = cache_sizes(d)
        print(f"data dir {d}")
        print(f"tiles: {sizes['tiles'] / MB:.1f} MB (cap {s.tile_cache_mb} MB)")
        print(f"grib: {sizes['grib'] / MB:.1f} MB (cap {s.grib_cache_mb} MB)")
        return 0
    print(f"data dir {d}")
    for r in prune(d, s):
        print(r.summary())
        for msg in r.skipped[:20]:
            print(f"  skipped: {msg}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
