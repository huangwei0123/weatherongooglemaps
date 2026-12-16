"""M8b: disk-cache accounting and pruning (synthetic files in tmp_path, offline)."""

from __future__ import annotations

import os
import sys
import time
from pathlib import Path

import pytest

from wogm import cache, config

SIZE = 8192  # a multiple of 4 KiB, so the allocated size equals the file size on every OS


def put(path: Path, mtime: float, size: int = SIZE) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"x" * size)
    os.utime(path, (mtime, mtime))
    return path


def t2m_tile(data: Path, run: str, y: int = 0) -> Path:
    return data / "tiles" / "t2m" / run / "0" / "sfc" / "0" / "0" / f"{y}.png"


# GFS window = 4 newest 6-hourly runs: 2026120200, 0118, 0112, 0106 -> 2026120100 is outside.
RUNS = ["2026120100", "2026120106", "2026120112", "2026120118", "2026120200"]


@pytest.fixture
def tiles(tmp_path) -> dict[str, list[Path]]:
    """Two tiles per run. The out-of-window run has the NEWEST mtimes, so phase 1 is visible."""
    t0 = time.time() - 10_000
    out: dict[str, list[Path]] = {}
    for i, run in enumerate(RUNS[1:]):  # in-window runs, oldest mtime first
        out[run] = [put(t2m_tile(tmp_path, run, y), t0 + 10 * i + y) for y in (0, 1)]
    out[RUNS[0]] = [put(t2m_tile(tmp_path, RUNS[0], y), t0 + 1000 + y) for y in (0, 1)]
    return out


def test_scan_and_sizes(tmp_path, tiles):
    files = cache.scan_tiles(tmp_path)
    assert len(files) == 10
    assert {f.source for f in files} == {"gfs"}
    assert {f.run for f in files} == set(RUNS)
    assert all(f.size == SIZE for f in files)
    assert cache.cache_sizes(tmp_path) == {"tiles": 10 * SIZE, "grib": 0}


def test_windows_from_local_runs_ignore_future_dirs(tmp_path, tiles):
    put(t2m_tile(tmp_path, "2099010100"), time.time())  # a stray future run must not move the window
    win = cache.windows(cache.scan_tiles(tmp_path))
    assert win["gfs"] == set(RUNS[1:])
    # the server's discovered latest run moves the window forward
    win2 = cache.windows(cache.scan_tiles(tmp_path), latest={"gfs": "2026120206"})
    assert win2["gfs"] == {"2026120206", "2026120200", "2026120118", "2026120112"}


def test_prune_out_of_window_first_then_oldest(tmp_path, tiles):
    cap = 60_000  # 10 files = 81920 B; target 90 % = 54000 -> 4 files must go
    r = cache.prune_tiles(tmp_path, cap, dir_grace_s=0)
    gone = {p for ps in tiles.values() for p in ps if not p.exists()}
    # phase 1: both tiles of the out-of-window run, although they are the newest files
    assert set(tiles[RUNS[0]]) <= gone
    # phase 2: then the two oldest in-window tiles
    assert gone == set(tiles[RUNS[0]]) | set(tiles[RUNS[1]])
    assert r.deleted_files == 4 and r.window_files == 2
    assert r.before_bytes == 10 * SIZE
    assert r.after_bytes == 6 * SIZE <= 0.9 * cap
    assert cache.cache_sizes(tmp_path)["tiles"] == r.after_bytes
    # emptied directories are removed (grace 0), the cache root stays
    assert not (tmp_path / "tiles" / "t2m" / RUNS[0]).exists()
    assert (tmp_path / "tiles").is_dir()


def test_prune_under_cap_deletes_nothing(tmp_path, tiles):
    r = cache.prune_tiles(tmp_path, 10 * SIZE * 2)
    assert r.deleted_files == 0
    assert all(p.exists() for ps in tiles.values() for p in ps)


def test_prune_to_tiny_cap_ends_below_90_percent(tmp_path, tiles):
    r = cache.prune_tiles(tmp_path, 3 * SIZE)
    assert r.after_bytes <= 0.9 * 3 * SIZE
    assert cache.cache_sizes(tmp_path)["tiles"] == r.after_bytes == 2 * SIZE
    # the two survivors are the newest in-window tiles
    assert all(p.exists() for p in tiles[RUNS[-1]])


def test_stale_layer_variant_goes_first(tmp_path, tiles):
    """Tiles of a layer variant no longer produced (pre-mask ``gtg_edr`` next to ``gtg_edr@e12``)."""
    from wogm.layers import LAYERS

    assert LAYERS["gtg_edr"].cache_name() != "gtg_edr"  # default mask on
    stale = put(
        tmp_path / "tiles" / "gtg_edr" / "2026120200" / "1" / "FL340" / "4" / "3" / "5.png", time.time()
    )
    unknown = put(tmp_path / "tiles" / "mystery" / "a.png", time.time() - 20_000)  # oldest, unknown dir
    cap = int(9.5 * SIZE)  # 12 files; target 8.55 files -> 4 must go: 3 in phase 1, then the oldest
    cache.prune_tiles(tmp_path, cap)
    assert not stale.exists()
    assert not unknown.exists()  # unknown dirs are only pruned by age (phase 2), it is the oldest
    assert not any(p.exists() for p in tiles[RUNS[0]][:1])


def test_part_files_in_progress_and_manifest_kept(tmp_path):
    t = time.time()
    run = tmp_path / "gfs" / "2026120200"
    part = put(run / "TMP_2m_f003.grib2.part", t - 500)  # a download in progress (< 1 h old)
    manifest = put(run / "manifest.json", t - 4000, 100)
    old = put(run / "TMP_2m_f000.grib2", t - 3000)
    new = put(run / "TMP_2m_f006.grib2", t - 10)
    stale_part = put(run / "TMP_2m_f009.grib2.part", t - 2 * cache.PART_GRACE_S)  # leftover of a crash
    r = cache.prune_grib(tmp_path, SIZE)  # target < one file: everything removable goes
    assert part.exists() and manifest.exists()
    assert not old.exists() and not new.exists() and not stale_part.exists()
    assert r.deleted_files == 3


def test_grib_out_of_window_dafs_run(tmp_path):
    t = time.time()
    dafs = tmp_path / "dafs"
    runs = [f"20261202{h:02d}" for h in range(0, 8)]  # DAFS window 6 -> 00 and 01 outside
    files = {r: put(dafs / r / "gtg_EDPARM_FL340_f001.grib2", t - 100 + i) for i, r in enumerate(runs)}
    gfs_file = put(tmp_path / "gfs" / "2026120200" / "TMP_2m_f000.grib2", t - 1000)  # oldest overall
    r = cache.prune_grib(tmp_path, 8 * SIZE * 10 // 9 + 10)  # 9 files; target 8 -> one must go
    assert r.deleted_files == 1 and r.window_files == 1
    assert not files["2026120200"].exists()  # out of the DAFS window, deleted before the older GFS file
    assert gfs_file.exists() and files["2026120201"].exists()


def test_prune_respects_settings_and_cli(tmp_path, tiles, monkeypatch, capsys):
    monkeypatch.setattr(cache.gfs, "DATA_DIR", tmp_path)
    monkeypatch.setattr(config, "settings", config.from_env({"WOGM_TILE_CACHE_MB": "1"}))
    put(t2m_tile(tmp_path, RUNS[-1], 7), time.time(), 2 * cache.MB)  # 2 MB tile > 1 MB cap
    assert cache.main(["du"]) == 0
    assert "tiles: 2.1 MB (cap 1 MB)" in capsys.readouterr().out
    assert cache.main(["prune"]) == 0
    out = capsys.readouterr().out
    assert "tiles: 2.1 MB ->" in out
    assert cache.cache_sizes(tmp_path)["tiles"] <= 0.9 * cache.MB


# ---------------------------------------------------------------- never outside the data dir


def _make_dir_link(link: Path, target: Path, kind: str) -> None:
    if kind == "symlink":
        try:
            os.symlink(target, link, target_is_directory=True)
        except (OSError, NotImplementedError) as exc:
            pytest.skip(f"cannot create a directory symlink here: {exc}")
    else:
        import _winapi  # Windows only; junctions need no privilege

        _winapi.CreateJunction(str(target), str(link))


LINK_KINDS = ["symlink"] + (["junction"] if sys.platform == "win32" else [])


@pytest.mark.parametrize("kind", LINK_KINDS)
def test_links_inside_the_cache_are_not_followed(tmp_path, kind):
    data = tmp_path / "data"
    outside = tmp_path / "outside"
    victim = put(outside / "0" / "sfc" / "0" / "0" / "0.png", time.time() - 99_999)  # very old
    put(t2m_tile(data, "2026120200"), time.time())
    (data / "tiles" / "t2m").mkdir(parents=True, exist_ok=True)
    link = data / "tiles" / "t2m" / "2026120100"  # an out-of-window run name: phase-1 candidate
    _make_dir_link(link, outside, kind)
    files = cache.scan_tiles(data)
    assert [f.run for f in files] == ["2026120200"]  # the link is not walked
    r = cache.prune_tiles(data, 1, dir_grace_s=0)  # cap 1 byte: delete everything it may
    assert victim.exists() and outside.is_dir()
    assert link.exists() or os.path.lexists(link)  # the link itself is left alone too
    assert r.after_bytes == 0
    assert any("link" in s for s in r.skipped)


@pytest.mark.parametrize("kind", LINK_KINDS)
def test_cache_root_that_is_a_link_is_refused(tmp_path, kind):
    data = tmp_path / "data"
    data.mkdir()
    outside = tmp_path / "elsewhere"
    victim = put(outside / "t2m" / "2026120100" / "0" / "sfc" / "0" / "0" / "0.png", time.time() - 99_999)
    _make_dir_link(data / "tiles", outside, kind)
    r = cache.prune_tiles(data, 1, dir_grace_s=0)
    assert victim.exists()
    assert r.deleted_files == 0 and r.skipped and "not pruned" in r.skipped[0]
    assert cache.prune(data, config.Settings(tile_cache_mb=1, grib_cache_mb=1))[0].deleted_files == 0


def test_file_symlink_to_outside_is_not_deleted(tmp_path):
    data = tmp_path / "data"
    outside = put(tmp_path / "secret.txt", time.time() - 99_999)
    put(t2m_tile(data, "2026120200"), time.time())
    link = data / "tiles" / "t2m" / "2026120200" / "0" / "sfc" / "0" / "0" / "9.png"
    try:
        os.symlink(outside, link)
    except (OSError, NotImplementedError) as exc:
        pytest.skip(f"cannot create a file symlink here: {exc}")
    cache.prune_tiles(data, 1)
    assert outside.exists() and os.path.lexists(link)


def test_delete_refuses_paths_outside_root(tmp_path):
    root = (tmp_path / "data").resolve()
    root.mkdir()
    outside = put(tmp_path / "other.png", time.time())
    assert cache._delete(root / ".." / "other.png", root) is False
    assert outside.exists()


# ---------------------------------------------------------------- background pruner


def test_pruner_runs_after_n_new_files(tmp_path, tiles):
    p = cache.Pruner(data_dir=lambda: tmp_path, interval_s=3600, every_files=3)
    p.note_new_file(2)
    assert not p._wake.is_set()
    p.note_new_file()
    assert p._wake.is_set()  # 3 new files wake the thread
    results = p.run_once()
    assert not p._wake.is_set() and p.runs == 1
    assert [r.name for r in results] == ["tiles", "grib"] and results[0].deleted_files == 0


def test_pruner_thread_starts_prunes_and_stops(tmp_path, tiles, monkeypatch):
    monkeypatch.setattr(config, "settings", config.Settings(tile_cache_mb=1))
    put(t2m_tile(tmp_path, RUNS[-1], 9), time.time(), 2 * cache.MB)
    p = cache.Pruner(data_dir=lambda: tmp_path, interval_s=3600, every_files=500)
    p.start()
    try:
        end = time.monotonic() + 5
        while p.runs < 1 and time.monotonic() < end:
            time.sleep(0.01)
        assert p.runs >= 1  # the startup pass
    finally:
        p.stop()
    assert p._thread is None
    assert cache.cache_sizes(tmp_path)["tiles"] <= 0.9 * cache.MB


def test_pruner_survives_errors(tmp_path, monkeypatch):
    def boom(*a, **k):
        raise RuntimeError("disk on fire")

    monkeypatch.setattr(cache, "prune", boom)
    p = cache.Pruner(data_dir=lambda: tmp_path)
    assert p.run_once() == [] and p.runs == 1


def test_young_empty_dirs_of_writers_are_kept(tmp_path, tiles):
    """A dir a writer just created (empty, not emptied by the prune) survives the grace period."""
    fresh = tmp_path / "tiles" / "t2m" / "2026120200" / "0" / "sfc" / "5" / "9"
    fresh.mkdir(parents=True)
    old_empty = tmp_path / "tiles" / "t2m" / "2026120200" / "0" / "sfc" / "6"
    old_empty.mkdir(parents=True)
    os.utime(old_empty, (time.time() - 3600, time.time() - 3600))
    cache.prune_tiles(tmp_path, 10**9, dir_grace_s=60)
    assert fresh.is_dir()
    assert not old_empty.exists()
