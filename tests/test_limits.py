"""M8a: single-flight field loads, upstream budgets, download slots, settings (offline).

Concurrency is asserted with events and barriers rather than sleeps: a "slow" load blocks on
an event that the test releases, so the timing bounds only measure the code under test.
"""

from __future__ import annotations

import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime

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
    limits.reset(config.Settings(nomads_per_min=2, aws_per_min=1, nomads_discovery_reserve=0))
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


# ---------------------------------------------------------------- per-client limits (M8b)


def test_settings_m8b_defaults_and_env():
    s = config.from_env({})
    assert (s.tile_cache_mb, s.grib_cache_mb) == (2048, 3072)
    assert (s.tile_rate_per_min, s.tile_burst, s.cold_tile_per_min, s.api_rate_per_min) == (1200, 600, 10, 30)
    assert s.trust_proxy == 0 and s.docs is True and s.max_tracked_clients == 10_000
    s = config.from_env(
        {"WOGM_TILE_CACHE_MB": "1", "WOGM_TRUST_PROXY": "1", "WOGM_DOCS": "0", "WOGM_TILE_BURST": "5"}
    )
    assert (s.tile_cache_mb, s.trust_proxy, s.docs, s.tile_burst) == (1, 1, False, 5)
    assert config.from_env({"WOGM_DOCS": "off"}).docs is False
    assert config.from_env({"WOGM_DOCS": "TRUE"}).docs is True
    for name, bad in (("WOGM_DOCS", "maybe"), ("WOGM_TRUST_PROXY", "9"), ("WOGM_TILE_CACHE_MB", "0")):
        with pytest.raises(ValueError, match=name):
            config.from_env({name: bad})


def test_bucket_burst_then_refill_with_fake_clock():
    clock = FakeClock()
    lim = limits.ClientLimiter("tile", per_min=600, burst=120, clock=clock)
    for _ in range(120):
        lim.take("1.2.3.4")
    with pytest.raises(limits.ClientLimited) as exc:
        lim.take("1.2.3.4")
    assert exc.value.retry_after == 1 and exc.value.bucket == "tile"  # 10 tokens/s -> 0.1 s, rounded up
    clock.t += 0.5  # 5 tokens back
    for _ in range(5):
        lim.take("1.2.3.4")
    with pytest.raises(limits.ClientLimited):
        lim.take("1.2.3.4")
    clock.t += 3600  # refill is capped at the burst size
    assert lim.available("1.2.3.4") == 120


def test_refused_requests_are_not_charged_and_retry_after_is_honest():
    clock = FakeClock()
    lim = limits.ClientLimiter("AWC API", per_min=30, clock=clock)  # burst defaults to per_min
    for _ in range(30):
        lim.take("c")
    for _ in range(10):  # hammering while limited does not push the client further back
        with pytest.raises(limits.ClientLimited) as exc:
            lim.take("c")
    assert exc.value.retry_after == 2  # 0.5 tokens/s -> one token in 2 s
    clock.t += 2
    lim.take("c")


def test_clients_are_independent_and_bounded():
    clock = FakeClock()
    lim = limits.ClientLimiter("tile", per_min=60, burst=2, max_clients=3, clock=clock)
    lim.take("a")
    lim.take("a")
    with pytest.raises(limits.ClientLimited):
        lim.take("a")
    lim.take("b")  # another client still has its full burst
    lim.take("b")
    for c in ("c", "d", "e"):
        lim.take(c)
    assert len(lim) == 3  # LRU bound: a and b were dropped
    lim.take("a")  # a forgotten client starts again with a full bucket


def test_client_ip_ignores_forwarded_for_unless_trusted(monkeypatch):
    assert limits.client_ip("10.0.0.5", "1.2.3.4") == "10.0.0.5"  # default WOGM_TRUST_PROXY=0
    assert limits.client_ip(None, None) == "unknown"
    # one trusted proxy: the rightmost entry is the address that proxy saw; a client-supplied
    # leftmost entry cannot spoof it
    assert limits.client_ip("10.0.0.5", "6.6.6.6, 203.0.113.7", trust_proxy=1) == "203.0.113.7"
    assert limits.client_ip("10.0.0.5", "6.6.6.6, 203.0.113.7, 10.0.0.9", trust_proxy=2) == "203.0.113.7"
    assert limits.client_ip("10.0.0.5", "203.0.113.7", trust_proxy=2) == "10.0.0.5"  # too few hops
    assert limits.client_ip("10.0.0.5", "not-an-ip", trust_proxy=1) == "10.0.0.5"
    assert limits.client_ip("10.0.0.5", "", trust_proxy=1) == "10.0.0.5"
    assert limits.client_ip("10.0.0.5", "2001:db8::1", trust_proxy=1) == "2001:db8::1"
    monkeypatch.setattr(config, "settings", config.from_env({"WOGM_TRUST_PROXY": "1"}))
    assert limits.client_ip("10.0.0.5", "203.0.113.7") == "203.0.113.7"


def test_reset_builds_client_limits_from_settings():
    clock = FakeClock()
    limits.reset(config.Settings(tile_burst=3, cold_tile_per_min=2, api_rate_per_min=4), clock=clock)
    c = limits.CLIENTS
    assert (c.tiles.burst, c.cold.burst, c.api.burst) == (3, 2, 4)
    assert c.tiles.clock is clock


# ---------------------------------------------------------------- M6: CORS origins, public URL


def test_cors_origins_default_off_and_parsing():
    assert config.Settings().cors_origins == ()
    assert config.from_env({}).cors_origins == ()
    assert config.from_env({"WOGM_CORS_ORIGINS": " "}).cors_origins == ()
    assert config.parse_cors_origins("http://127.0.0.1:8002") == ("http://127.0.0.1:8002",)
    assert config.parse_cors_origins(
        "https://A.Example.org:443/ , http://[::1]:8002,https://a.example.org"
    ) == (
        "https://a.example.org",
        "http://[::1]:8002",
    )
    assert config.parse_cors_origins("*") == ("*",)
    assert config.parse_cors_origins("http://example.org:80") == ("http://example.org",)


@pytest.mark.parametrize(
    "raw",
    [
        "*,http://a.org",
        "http://a.org,*",
        "http://a.org/path",
        "ftp://a.org",
        "a.org",
        "null",
        "http://a.org?x=1",
        "http://a.org#f",
        "http://u:p@a.org",
        "http://*.a.org",
        "http://a_b.org",
        "http://a.org:99999",
        "http://a.org:0",
        "http://",
        "http://a.org, javascript:alert(1)",
    ],
)
def test_cors_origins_reject_garbage(raw):
    with pytest.raises(ValueError, match="WOGM_CORS_ORIGINS"):
        config.from_env({"WOGM_CORS_ORIGINS": raw})


def test_public_url_parsing():
    assert config.from_env({}).public_url == ""
    assert config.parse_public_url("https://wx.example.org/") == "https://wx.example.org"
    assert config.parse_public_url("HTTPS://Example.org:443/wogm/") == "https://example.org/wogm"
    assert config.parse_public_url("http://127.0.0.1:8000") == "http://127.0.0.1:8000"
    for raw in (
        "wx.example.org",
        "https://ex.org/a b",
        "https://ex.org/?q",
        "javascript:alert(1)",
        "https://u@ex.org",
    ):
        with pytest.raises(ValueError, match="WOGM_PUBLIC_URL"):
            config.from_env({"WOGM_PUBLIC_URL": raw})


def test_describe_embedding_settings():
    off = config.describe(config.Settings())
    assert off[0].startswith("CORS off") and "Host header" in off[1]
    star = config.describe(config.from_env({"WOGM_CORS_ORIGINS": "*"}))
    assert "any origin" in star[0] and "no credentials" in star[0]


# ---------------------------------------------------------------- M8c: discovery reserve


def test_budget_reserve_keeps_room_for_discovery():
    clock = FakeClock()
    b = limits.UpstreamBudget("NOMADS", 5, clock=clock, reserve=2)
    for _ in range(3):
        b.acquire()  # field loads: per_min - reserve = 3
    with pytest.raises(limits.UpstreamBusy) as e:
        b.take()
    assert "2 reserved for discovery" in str(e.value) and e.value.retry_after == 60
    b.acquire(reserved=True)
    b.take(reserved=True)  # discovery may use the reserve
    with pytest.raises(limits.UpstreamBusy):
        b.acquire(reserved=True)  # ... but not more than per_min
    assert b.used() == 5
    clock.t += 30
    with pytest.raises(limits.UpstreamBusy) as e:
        b.acquire()
    assert e.value.retry_after == 30  # 5 used, limit 3: three hits (all at t=1000) must leave first
    clock.t += 30
    b.acquire()
    with pytest.raises(ValueError):
        limits.UpstreamBudget("x", 5, reserve=5)


def test_discovery_context_routes_hook_charges_to_the_reserve():
    limits.reset(config.Settings(nomads_per_min=4, nomads_discovery_reserve=2))
    assert limits.NOMADS.reserve == 2

    def handler(request):
        return httpx.Response(200)

    with _hooked(handler) as c:
        c.get("https://nomads.ncep.noaa.gov/a")
        c.get("https://nomads.ncep.noaa.gov/b")
        with pytest.raises(limits.UpstreamBusy):
            c.get("https://nomads.ncep.noaa.gov/c")  # field loads exhausted
        with limits.discovery():
            c.head("https://nomads.ncep.noaa.gov/d")
            c.head("https://nomads.ncep.noaa.gov/e")
            with pytest.raises(limits.UpstreamBusy):
                c.head("https://nomads.ncep.noaa.gov/f")
        with pytest.raises(limits.UpstreamBusy):
            c.get("https://nomads.ncep.noaa.gov/g")  # the context ended
    assert limits.NOMADS.used() == 4


def test_dafs_discovery_uses_the_reserve(monkeypatch):
    limits.reset(config.Settings(nomads_per_min=20, nomads_discovery_reserve=10))
    limits.NOMADS.acquire(10)  # cold field loads used their whole share
    with pytest.raises(limits.UpstreamBusy):
        limits.NOMADS.acquire()
    heads = []

    def handler(request):
        heads.append(request.method)
        return httpx.Response(200)

    c = httpx.Client(transport=httpx.MockTransport(handler), event_hooks=limits.EVENT_HOOKS)
    with c:
        run = dafs.latest_complete_run(now=datetime(2026, 12, 11, 12, 5, tzinfo=UTC), client=c)
    assert run == datetime(2026, 12, 11, 12, tzinfo=UTC) and heads == ["HEAD", "HEAD"]
    assert limits.NOMADS.used() == 12


def test_settings_m8c_defaults_reserve_cap_and_warnings():
    s = config.from_env({})
    assert (s.nomads_per_min, s.nomads_discovery_reserve, s.cold_tile_per_min) == (60, 10, 10)
    assert s.effective_nomads_reserve == 10 and config.budget_warnings(s) == []
    s = config.from_env({"WOGM_NOMADS_PER_MIN": "20", "WOGM_NOMADS_DISCOVERY_RESERVE": "10"})
    assert s.effective_nomads_reserve == 10
    assert [w for w in config.budget_warnings(s) if "starve" in w]  # 2 * 10 > 20 - 10
    s = config.from_env({"WOGM_NOMADS_PER_MIN": "6"})
    assert s.effective_nomads_reserve == 3
    warn = config.budget_warnings(s)
    assert any("capped to 3" in w for w in warn)
    assert any("WOGM_COLD_TILE_PER_MIN=10" in w and "starve" in w for w in warn)
    assert config.budget_warnings(config.Settings(cold_tile_per_min=30)) != []  # 60 > 50
    assert config.Settings(nomads_per_min=1).effective_nomads_reserve == 0
    with pytest.raises(ValueError):
        config.from_env({"WOGM_NOMADS_DISCOVERY_RESERVE": "-1"})
