"""M8a: single-flight field loads, upstream budgets, download slots, settings (offline).

Concurrency is asserted with events and barriers rather than sleeps: a "slow" load blocks on
an event that the test releases, so the timing bounds only measure the code under test.
"""

from __future__ import annotations

import threading
import time
from concurrent.futures import ThreadPoolExecutor

import httpx
import pytest

from tests.conftest import make_lcc_field
from wogm import app as app_module
from wogm import config, dafs, gfs, limits
from wogm.layers import LAYERS

WAIT_S = 5.0  # generous upper bound for events; a pass never waits this long


class FakeClock:
    def __init__(self, t: float = 1000.0) -> None:
        self.t = t

    def __call__(self) -> float:
        return self.t


@pytest.fixture
def fields(monkeypatch):
    monkeypatch.setattr(app_module, "_fields", {})
    monkeypatch.setattr(app_module, "_field_locks", limits.KeyedLocks())
    return app_module


def _wait_for(cond, timeout: float = WAIT_S) -> None:
    """Poll a condition set by another thread (bounded; used only to observe thread state)."""
    end = time.monotonic() + timeout
    while not cond():
        if time.monotonic() > end:
            raise AssertionError("condition not reached")
        time.sleep(0.001)


# ---------------------------------------------------------------- single flight


def test_slow_load_of_one_field_does_not_block_another(fields, monkeypatch):
    gtg = LAYERS["gtg_edr"]
    a_started, release_a = threading.Event(), threading.Event()
    loads: list[int] = []

    def fake_load(layer, run, fhr, level=None):
        loads.append(fhr)
        if fhr == 1:  # field A: a slow cold download
            a_started.set()
            assert release_a.wait(WAIT_S)
        return make_lcc_field(step=10, value=str(fhr))

    monkeypatch.setattr(app_module, "load_field", fake_load)
    fields.get_field(gtg, "2026120918", 3, "FL340")  # field C is already loaded (warm)
    with ThreadPoolExecutor(1) as pool:
        fut = pool.submit(fields.get_field, gtg, "2026120918", 1, "FL340")
        assert a_started.wait(WAIT_S)
        t0 = time.perf_counter()
        warm = fields.get_field(gtg, "2026120918", 3, "FL340")
        cold_b = fields.get_field(gtg, "2026120918", 2, "FL340")  # another cold field, fast upstream
        elapsed = time.perf_counter() - t0
        assert not fut.done()  # A is still downloading
        release_a.set()
        assert float(fut.result(WAIT_S)[0, 0]) == 1.0
    assert elapsed < 0.1
    assert float(warm[0, 0]) == 3.0 and float(cold_b[0, 0]) == 2.0
    assert sorted(loads) == [1, 2, 3]
    assert len(fields._field_locks) == 0  # per-key locks are removed when unused


def test_same_field_collapses_to_one_load(fields, monkeypatch):
    gtg = LAYERS["gtg_edr"]
    started, release = threading.Event(), threading.Event()
    loads: list[int] = []

    def fake_load(layer, run, fhr, level=None):
        loads.append(fhr)
        started.set()
        assert release.wait(WAIT_S)
        return make_lcc_field(step=10, value="0.5")

    monkeypatch.setattr(app_module, "load_field", fake_load)
    key = (gtg.source, gtg.product, "2026120918", 1, gtg.var, "FL340")
    with ThreadPoolExecutor(6) as pool:
        futs = [pool.submit(fields.get_field, gtg, "2026120918", 1, "FL340") for _ in range(6)]
        assert started.wait(WAIT_S)
        _wait_for(lambda: fields._field_locks.waiters(key) == 6)  # 1 loading + 5 waiting
        release.set()
        results = [f.result(WAIT_S) for f in futs]
    assert loads == [1]
    assert all(r is results[0] for r in results)


def test_failed_load_is_not_cached_and_lock_released(fields, monkeypatch):
    gtg = LAYERS["gtg_edr"]
    calls = []

    def boom(layer, run, fhr, level=None):
        calls.append(fhr)
        raise RuntimeError("NOMADS 500")

    monkeypatch.setattr(app_module, "load_field", boom)
    for _ in range(2):
        with pytest.raises(app_module.HTTPException) as e:
            fields.get_field(gtg, "2026120918", 1, "FL340")
        assert e.value.status_code == 502
    assert calls == [1, 1] and fields._fields == {} and len(fields._field_locks) == 0


# ---------------------------------------------------------------- budgets


def test_budget_sliding_window_with_fake_clock():
    clock = FakeClock()
    b = limits.UpstreamBudget("NOMADS", 3, clock=clock)
    for _ in range(3):
        b.acquire()
        clock.t += 10
    with pytest.raises(limits.UpstreamBusy) as e:
        b.acquire()
    assert e.value.retry_after == 30  # oldest hit at t=1000, now t=1030
    assert b.used() == 3  # a refused request is not charged
    clock.t = 1060  # the first hit leaves the window
    b.acquire()
    with pytest.raises(limits.UpstreamBusy):
        b.acquire()
    with pytest.raises(limits.UpstreamBusy):
        b.acquire(5)  # more than the whole budget


def test_budget_for_host():
    assert limits.budget_for_host("nomads.ncep.noaa.gov") is limits.NOMADS
    assert limits.budget_for_host("NOMADS.NCEP.NOAA.GOV") is limits.NOMADS
    assert limits.budget_for_host("noaa-gfs-bdp-pds.s3.amazonaws.com") is limits.AWS
    assert limits.budget_for_host("aviationweather.gov") is None
    assert limits.budget_for_host("evilncep.noaa.gov.example") is None


def _hooked(handler) -> httpx.Client:
    return httpx.Client(transport=httpx.MockTransport(handler), event_hooks=limits.EVENT_HOOKS)


def test_event_hook_charges_each_request():
    limits.reset(config.Settings(nomads_per_min=2, aws_per_min=1))
    seen = []

    def handler(request):
        seen.append(request.url.host)
        return httpx.Response(200)

    with _hooked(handler) as c:
        c.get("https://nomads.ncep.noaa.gov/a")
        c.head("https://nomads.ncep.noaa.gov/b")
        with pytest.raises(limits.UpstreamBusy):
            c.get("https://nomads.ncep.noaa.gov/c")
        c.get("https://noaa-gfs-bdp-pds.s3.amazonaws.com/x")
        with pytest.raises(limits.UpstreamBusy):
            c.get("https://noaa-gfs-bdp-pds.s3.amazonaws.com/y")
        c.get("https://example.org/")  # not budgeted
    assert seen == ["nomads.ncep.noaa.gov"] * 2 + ["noaa-gfs-bdp-pds.s3.amazonaws.com", "example.org"]
    assert limits.NOMADS.used() == 2 and limits.AWS.used() == 1


def test_fetch_clients_carry_the_budget_hook():
    for mod in (gfs, dafs):
        with mod._client() as c:
            assert limits.charge_request in c.event_hooks["request"]
    assert gfs.TIMEOUT.read == 20.0 and dafs.TIMEOUT.read == 30.0


def test_dafs_fetch_stops_when_budget_exhausted(tmp_path):
    from datetime import UTC, datetime

    limits.reset(config.Settings(nomads_per_min=1))
    requests = []

    def handler(request):
        requests.append(str(request.url))
        return httpx.Response(200, text="1:0:d=2026120918:EDPARM:10363 m above mean sea level:1 hour fcst:\n")

    run = datetime(2026, 12, 9, 18, tzinfo=UTC)
    with _hooked(handler) as c, pytest.raises(limits.UpstreamBusy):
        dafs.fetch_field(run, "gtg", 1, "EDPARM", "FL340", tmp_path, client=c)
    assert len(requests) == 1  # idx only; the range GET was refused before it was sent
    assert not any(tmp_path.rglob("*.grib2"))


def test_gfs_fetch_budget_error_propagates(tmp_path, monkeypatch):
    from datetime import UTC, datetime

    limits.reset(config.Settings(aws_per_min=1))
    limits.AWS.acquire()  # AWS budget used up
    sent = []
    monkeypatch.setattr(gfs, "_client", lambda: _hooked(lambda r: sent.append(r) or httpx.Response(404)))
    with pytest.raises(limits.UpstreamBusy):  # not swallowed into "could not fetch" / RunNotFound
        gfs.fetch_field(datetime(2026, 12, 9, 18, tzinfo=UTC), 0, "TMP", "2 m above ground", tmp_path)
    assert sent == []


# ---------------------------------------------------------------- download slots


def test_download_slots_cap_concurrency():
    slots = limits.DownloadSlots(2)
    holding = threading.Barrier(3)
    release = threading.Event()

    def hold():
        with slots.slot(timeout=WAIT_S):
            holding.wait(WAIT_S)
            assert release.wait(WAIT_S)

    with ThreadPoolExecutor(2) as pool:
        futs = [pool.submit(hold) for _ in range(2)]
        holding.wait(WAIT_S)  # both slots are taken now
        assert slots.active == 2
        with pytest.raises(limits.UpstreamBusy) as e, slots.slot(timeout=0):
            pass
        assert e.value.retry_after == 5
        release.set()
        for f in futs:
            f.result(WAIT_S)
    assert slots.active == 0 and slots.peak == 2
    with slots.slot(timeout=0):  # free again
        assert slots.active == 1


def test_get_field_uses_download_slots(fields, monkeypatch):
    limits.reset(config.Settings(max_concurrent_downloads=2))
    gtg = LAYERS["gtg_edr"]
    started = threading.Barrier(3)
    release = threading.Event()

    def fake_load(layer, run, fhr, level=None):
        started.wait(WAIT_S)
        assert release.wait(WAIT_S)
        return make_lcc_field(step=10, value="0.5")

    monkeypatch.setattr(app_module, "load_field", fake_load)
    monkeypatch.setattr(config, "settings", config.Settings(download_wait_s=0.0))
    with ThreadPoolExecutor(2) as pool:
        futs = [pool.submit(fields.get_field, gtg, "2026120918", fhr, "FL340") for fhr in (1, 2)]
        started.wait(WAIT_S)
        with pytest.raises(limits.UpstreamBusy):  # a third distinct field finds no free slot
            fields.get_field(gtg, "2026120918", 3, "FL340")
        release.set()
        for f in futs:
            f.result(WAIT_S)
    assert limits.DOWNLOADS.peak == 2


# ---------------------------------------------------------------- settings


def test_settings_defaults_and_env():
    s = config.from_env({})
    assert (s.keep_runs_gfs, s.keep_runs_dafs, s.keep_runs_gtgn) == (4, 6, 8)
    assert (s.nomads_per_min, s.aws_per_min, s.max_concurrent_downloads) == (60, 120, 4)
    assert s.gtg_east_edge_mask == 12
    s = config.from_env(
        {
            "WOGM_KEEP_RUNS_GFS": "2",
            "WOGM_KEEP_RUNS_DAFS": " 3 ",
            "WOGM_NOMADS_PER_MIN": "30",
            "WOGM_MAX_CONCURRENT_DOWNLOADS": "1",
            "WOGM_AWS_PER_MIN": "",
        }
    )
    assert (s.keep_runs("gfs"), s.keep_runs("dafs"), s.keep_runs("gtgn")) == (2, 3, 8)
    assert (s.nomads_per_min, s.aws_per_min, s.max_concurrent_downloads) == (30, 120, 1)
    with pytest.raises(KeyError):
        s.keep_runs("nope")
    for name, bad in (("WOGM_KEEP_RUNS_GFS", "0"), ("WOGM_NOMADS_PER_MIN", "x"), ("WOGM_AWS_PER_MIN", "-5")):
        with pytest.raises(ValueError, match=name):
            config.from_env({name: bad})
    with pytest.raises(AttributeError):
        s.keep_runs_gfs = 9  # type: ignore[misc]  # frozen


def test_allowed_runs_window():
    from wogm.sources import get_source

    gfs_src, dafs_src = get_source("gfs"), get_source("dafs")
    assert gfs_src.allowed_runs("2026121100") == ["2026121100", "2026121018", "2026121012", "2026121006"]
    assert dafs_src.allowed_runs("2026121102", n=4) == [
        "2026121102",
        "2026121101",
        "2026121100",
        "2026121023",
    ]
    assert len(dafs_src.allowed_runs("2026121102")) == 6
    with pytest.raises(ValueError):
        gfs_src.allowed_runs("2026121101")  # not a GFS cycle
