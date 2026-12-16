"""AWC Data API client: normalisation, cache TTL, rate guard, FL filter, API endpoints (offline).

Fixtures ``tests/fixtures/awc_*_sample.json`` were recorded once on 2026-12-10 (~20:47 UTC) from
https://aviationweather.gov/api/data/{pirep,airsigmet,isigmet,gairmet}?format=json
(pirep with bbox=20,-130,55,-60&age=2) and trimmed to a handful of records each. No live network here:
every upstream call goes through ``httpx.MockTransport``. Since M5c the mock answers each
``pirep?date=...&age=...`` window with the fixture records inside it (both ends inclusive, like AWC),
and the wall clock is pinned to the recording time (``RECORDED_AT``).
"""

from __future__ import annotations

import json
from datetime import UTC, datetime, timedelta
from pathlib import Path

import httpx
import pytest
from fastapi.testclient import TestClient

from wogm import app as app_module
from wogm import awc

FIXTURES = Path(__file__).parent / "fixtures"
RECORDED_AT = datetime(2026, 12, 10, 20, 47, tzinfo=UTC)


def load(name: str) -> list[dict]:
    return json.loads((FIXTURES / f"awc_{name}_sample.json").read_text(encoding="utf-8"))


class FakeClock:
    def __init__(self, t: float = 1000.0) -> None:
        self.t = t

    def __call__(self) -> float:
        return self.t


def in_window(records: list[dict], params: httpx.QueryParams) -> list[dict]:
    """AWC semantics: ``date`` = window end, ``age`` = hours back, both ends inclusive."""
    if "date" not in params:
        return records
    end = datetime.strptime(params["date"], "%Y%m%d_%H%M").replace(tzinfo=UTC)
    start = end - timedelta(hours=float(params.get("age", "1")))
    return [r for r in records if start.timestamp() <= r["obsTime"] <= end.timestamp()]


class Upstream:
    """MockTransport handler serving the fixtures and recording requests."""

    def __init__(self, status: int = 200) -> None:
        self.requests: list[httpx.Request] = []
        self.status = status
        self.pirep_records: list[dict] | None = None  # override the pirep fixture

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        if self.status != 200:
            return httpx.Response(self.status, json={"status": "error"})
        endpoint = request.url.path.rsplit("/", 1)[-1]
        if endpoint == "pirep" and "bbox" not in request.url.params:
            return httpx.Response(400, json={"status": "error", "error": "Must specify bounding box"})
        if endpoint == "pirep":
            recs = self.pirep_records if self.pirep_records is not None else load("pirep")
            return httpx.Response(200, json=in_window(recs, request.url.params))
        return httpx.Response(200, json=load(endpoint))

    def pirep_dates(self) -> list[tuple[str, str]]:
        pireps = [r for r in self.requests if r.url.path.endswith("pirep")]
        return [(r.url.params["date"], r.url.params["age"]) for r in pireps]


@pytest.fixture
def upstream(monkeypatch):
    up = Upstream()
    clock = FakeClock()
    c = awc.AwcClient(clock=clock, transport=httpx.MockTransport(up))
    monkeypatch.setattr(awc, "client", c)
    monkeypatch.setattr(awc, "utcnow", lambda: RECORDED_AT)
    up.clock = clock  # type: ignore[attr-defined]
    up.client = c  # type: ignore[attr-defined]
    return up


# ---------------------------------------------------------------- normalisation


def test_pirep_normalisation():
    fc = awc.to_feature_collection("pirep", load("pirep"))
    assert fc["type"] == "FeatureCollection"
    assert fc["metadata"]["count"] == fc["metadata"]["upstream_count"] == 11
    assert fc["metadata"]["truncated"] is False
    feats = fc["features"]
    first = feats[0]
    assert first["geometry"] == {"type": "Point", "coordinates": [-92.1569, 41.2314]}  # GeoJSON lon, lat
    p = first["properties"]
    assert (p["report_type"], p["fl"], p["aircraft"], p["turb_intensity"]) == ("PIREP", 450, "GA6C", "NEG")
    assert (p["hazard"], p["severity"], p["turb_category"], p["ice_intensity"]) == (
        "none",
        "none",
        "none",
        None,
    )
    assert p["obs_time"] == "2026-12-10T20:43:00Z"
    assert p["raw"].startswith("IOW UA /OV IOW230030")

    by_raw = {f["properties"]["raw"][:40]: f["properties"] for f in feats}
    sev = next(v for k, v in by_raw.items() if "TB SEV 170" in v["raw"])
    assert (sev["report_type"], sev["hazard"], sev["severity"], sev["turb_base"]) == (
        "Urgent PIREP",
        "turb",
        "severe",
        170,
    )
    # LGT-MOD and MOD-SEV ranges take the upper category
    assert any(v["turb_intensity"] == "LGT-MOD" and v["severity"] == "moderate" for v in by_raw.values())
    assert any(v["turb_intensity"] == "MOD-SEV" and v["severity"] == "severe" for v in by_raw.values())
    # icing more severe than turbulence (TB NEG / IC MOD RIME 100-070) -> ice symbol
    bwg = next(v for v in by_raw.values() if v["raw"].startswith("BWG"))
    assert (bwg["hazard"], bwg["severity"], bwg["ice_type"], bwg["ice_base"], bwg["ice_top"]) == (
        "ice",
        "moderate",
        "RIME",
        70,
        100,
    )
    trace = next(v for v in by_raw.values() if v["ice_intensity"] == "TRC")
    assert (trace["hazard"], trace["severity"]) == ("ice", "light")
    # AIREP with neither turbulence nor icing
    other = next(v for v in by_raw.values() if v["raw"].startswith("ARP UAL1817"))
    assert (other["report_type"], other["hazard"], other["turb_type"]) == ("AIREP", "other", None)


def test_categories():
    assert awc.turb_category("SMTH-LGT") == "light"
    assert awc.turb_category("SEV-EXTM") == "severe"
    assert awc.turb_category("") is None
    assert awc.ice_category("HVY") == "severe"
    assert awc.ice_category("TRC-LGT") == "light"
    assert awc.ice_category(None) is None


def test_pirep_without_position_is_skipped():
    recs = load("pirep")[:2]
    recs[0] = {**recs[0], "lat": None}
    fc = awc.to_feature_collection("pirep", recs)
    assert fc["metadata"] == {**fc["metadata"], "upstream_count": 2, "count": 1}


def test_truncation_flag():
    rec = load("pirep")[0]
    fc = awc.to_feature_collection("pirep", [rec] * awc.MAX_RESULTS)
    assert fc["metadata"]["truncated"] is True
    assert awc.to_feature_collection("pirep", [rec] * 399)["metadata"]["truncated"] is False


def test_airsigmet_normalisation():
    fc = awc.to_feature_collection("airsigmet", load("airsigmet"))
    assert len(fc["features"]) == 2
    f = fc["features"][0]
    assert f["geometry"]["type"] == "Polygon"
    ring = f["geometry"]["coordinates"][0]
    assert ring[0] == ring[-1] == [-109.77, 49.039]
    p = f["properties"]
    assert (p["kind"], p["product"], p["id"], p["hazard"]) == ("sigmet", "SIGMET", "KKCI YANKEE 5", "TURB")
    assert (p["base_fl"], p["top_fl"]) == (320, 430)
    assert (p["valid_from"], p["valid_to"]) == ("2026-12-10T20:39:00Z", "2026-12-11T00:39:00Z")
    assert "SEV TURB BTN FL320 AND FL430" in p["raw"]
    # "BLW 150": no base, top FL150
    assert (fc["features"][1]["properties"]["base_fl"], fc["features"][1]["properties"]["top_fl"]) == (
        None,
        150,
    )


def test_isigmet_normalisation():
    fc = awc.to_feature_collection("isigmet", load("isigmet"))
    kinds = [f["geometry"]["type"] for f in fc["features"]]
    assert kinds == ["Polygon", "MultiPolygon", "Polygon"]
    va = fc["features"][0]["properties"]
    assert (va["hazard"], va["base_fl"], va["top_fl"], va["fir"]) == ("VA", 0, 150, "WAAF UJUNG PANDANG")
    multi = fc["features"][1]
    assert len(multi["geometry"]["coordinates"]) == 2
    assert all(r[0][0] == r[0][-1] for r in multi["geometry"]["coordinates"])  # every ring closed
    assert multi["properties"]["top_fl"] == 390


def test_gairmet_normalisation():
    fc = awc.to_feature_collection("gairmet", load("gairmet"))
    by = [(f["geometry"]["type"], f["properties"]["hazard"]) for f in fc["features"]]
    assert by == [
        ("Polygon", "ICE"),
        ("Polygon", "TURB-HI"),
        ("LineString", "FZLVL"),
        ("LineString", "FZLVL"),  # geometryType AREA but geom LINE -> line
        ("Polygon", "IFR"),
    ]
    ice = fc["features"][0]["properties"]
    assert (ice["product"], ice["severity"], ice["base"], ice["base_fl"], ice["top_fl"]) == (
        "ZULU",
        "MOD",
        "FZL",
        None,
        170,
    )
    assert isinstance(fc["features"][0]["geometry"]["coordinates"][0][0][0], float)  # strings -> floats
    turb = fc["features"][1]["properties"]
    assert (turb["base_fl"], turb["top_fl"], turb["valid_time"]) == (160, 300, "2026-12-10T21:00:00.000Z")


def test_geometry_edge_cases():
    assert awc._geometry([]) is None
    assert awc._geometry(None) is None
    assert awc._geometry([{"lat": 1, "lon": 2}]) == {"type": "Point", "coordinates": [2.0, 1.0]}
    two = awc._geometry([{"lat": 1, "lon": 2}, {"lat": 3, "lon": 4}])
    assert two["type"] == "LineString"
    open_ring = awc._geometry(
        [{"lat": 0, "lon": 0}, {"lat": 0, "lon": 1}, {"lat": 1, "lon": 1}, {"lat": 1, "lon": 0}]
    )
    assert open_ring["type"] == "Polygon" and open_ring["coordinates"][0][-1] == [0.0, 0.0]


# ---------------------------------------------------------------- FL filter


def test_fl_filter():
    fc = awc.to_feature_collection("pirep", load("pirep"))
    out = awc.filter_fl(fc, 340)
    fls = sorted(f["properties"]["fl"] for f in out["features"])
    assert fls == [339, 350]  # within ±2000 ft of FL340 (FL320-FL360); FL380 and FL450 are out
    assert out["metadata"]["fl_filter"] == {"fl": 340, "tolerance_ft": 2000}
    assert out["metadata"]["count"] == 2
    assert fc["metadata"]["count"] == 11  # the input is not modified


def test_fl_filter_uses_reported_layer():
    # flight level outside the window, but the reported icing layer (070-100) overlaps FL090 ± 20
    props = {"fl": 150, "ice_base": 70, "ice_top": 100, "turb_base": None, "turb_top": None}
    assert awc.overlaps_fl(props, 90)
    assert awc.overlaps_fl(props, 170)  # FL150-FL190 contains the flight level 150
    assert not awc.overlaps_fl(props, 200)  # FL180-FL220: neither the flight level nor the layer
    assert not awc.overlaps_fl({"fl": None}, 340)
    assert awc.overlaps_fl({"fl": None, "turb_base": 170, "turb_top": None}, 180)


def test_fl_filter_none_is_identity():
    fc = awc.to_feature_collection("pirep", load("pirep"))
    assert awc.filter_fl(fc, None) is fc


def test_parse_fl_and_bbox():
    assert awc.parse_fl("FL340") == 340
    assert awc.parse_fl("fl050") == 50
    assert awc.parse_fl(" 100 ") == 100
    assert awc.parse_fl(None) is None and awc.parse_fl("") is None
    for bad in ("FLxyz", "-10", "999"):
        with pytest.raises(ValueError):
            awc.parse_fl(bad)
    assert awc.parse_bbox(None) == awc.CONUS_BBOX
    assert awc.parse_bbox("20.5,-129.2,54.1,-60.9") == (20.0, -130.0, 55.0, -60.0)  # rounded outward
    for bad in ("1,2,3", "50,0,40,10", "0,10,10,0", "a,b,c,d", "0,-200,10,0", "nan,0,1,1"):
        with pytest.raises(ValueError):
            awc.parse_bbox(bad)


# ---------------------------------------------------------------- cache, TTL, guard


def test_cache_ttl(upstream):
    a = awc.pireps(awc.CONUS_BBOX, 2)
    b = awc.pireps(awc.CONUS_BBOX, 2)
    assert len(upstream.requests) == 5  # 5 windows; the second call is served from the cache
    assert a["metadata"]["cached"] is False and b["metadata"]["cached"] is True
    assert a["features"] == b["features"]
    upstream.clock.t += awc.TTL_S - 1
    awc.pireps(awc.CONUS_BBOX, 2)
    assert len(upstream.requests) == 5
    upstream.clock.t += 2  # TTL expired: only the open window (20:30-21:00) is fetched again
    c = awc.pireps(awc.CONUS_BBOX, 2)
    assert upstream.pirep_dates()[5:] == [("20261210_2100", "0.5")]
    assert c["metadata"]["cached"] is False
    assert len(c["features"]) == 11


def test_closed_window_ttl(upstream):
    awc.pireps(awc.CONUS_BBOX, 2)
    meta = awc.pireps(awc.CONUS_BBOX, 2)["metadata"]
    # at 20:47 the window ending 20:30 is 17 min old -> closed; the 21:00 one is open
    assert [w["closed"] for w in meta["windows"]] == [False, True, True, True, True]
    upstream.clock.t += awc.CLOSED_TTL_S - 1
    awc.pireps(awc.CONUS_BBOX, 2)
    assert len(upstream.requests) == 6  # the open window was refreshed, closed ones are still cached
    upstream.clock.t += 2
    awc.pireps(awc.CONUS_BBOX, 2)
    assert len(upstream.requests) == 10  # the four closed windows expired; the open one is 2 s old


def test_recently_ended_window_is_open(upstream, monkeypatch):
    monkeypatch.setattr(awc, "utcnow", lambda: RECORDED_AT.replace(minute=35))
    meta = awc.pireps(awc.CONUS_BBOX, 2)["metadata"]
    # 20:35: the window ending 20:30 may still receive late reports -> short TTL
    assert [w["closed"] for w in meta["windows"]] == [False, False, True, True, True]
    upstream.clock.t += awc.TTL_S + 1
    awc.pireps(awc.CONUS_BBOX, 2)
    assert upstream.pirep_dates()[5:] == [("20261210_2100", "0.5"), ("20261210_2030", "0.5")]


def test_pirep_windows_age2():
    wins = awc.pirep_windows(RECORDED_AT, 2)
    as_text = [(a.strftime("%H:%M"), b.strftime("%H:%M")) for a, b in wins]
    assert as_text == [
        ("20:30", "21:00"),
        ("20:00", "20:30"),
        ("19:30", "20:00"),
        ("19:00", "19:30"),
        ("18:30", "19:00"),
    ]
    assert wins[-1][0] <= RECORDED_AT - timedelta(hours=2)  # the 2 h are fully covered
    for minute in (0, 47):
        now = RECORDED_AT.replace(minute=minute, second=0)
        for age in range(1, awc.MAX_AGE_H + 1):
            w = awc.pirep_windows(now, age)
            assert len(w) == (2 * age + 1 if age < awc.MAX_AGE_H else 2 * age)
            assert w[-1][0] <= now - timedelta(hours=age) < w[-1][1]
            assert w == awc.all_pirep_windows(now)[: len(w)]  # a prefix of the fixed key set
    last = awc.pirep_windows(RECORDED_AT, awc.MAX_AGE_H)[-1]
    assert (last[1] - last[0]) == timedelta(hours=1)  # the merged oldest hour
    with pytest.raises(ValueError):
        awc.pirep_windows(RECORDED_AT, 0)


def test_pirep_window_urls(upstream):
    awc.pireps(awc.CONUS_BBOX, 2)
    # windows are fetched concurrently, so the request order is not fixed
    assert sorted(upstream.pirep_dates(), reverse=True) == [
        ("20261210_2100", "0.5"),
        ("20261210_2030", "0.5"),
        ("20261210_2000", "0.5"),
        ("20261210_1930", "0.5"),
        ("20261210_1900", "0.5"),
    ]
    assert all(r.url.params["bbox"] == "20,-130,55,-60" for r in upstream.requests)


def test_pireps_merge_dedup_and_window(upstream):
    recs = load("pirep")
    boundary = dict(recs[0], obsTime=int(datetime(2026, 12, 10, 20, 30, tzinfo=UTC).timestamp()))
    too_old = dict(recs[1], obsTime=int(datetime(2026, 12, 10, 18, 40, tzinfo=UTC).timestamp()))
    upstream.pirep_records = [*recs, boundary, too_old]
    fc = awc.pireps(awc.CONUS_BBOX, 2)
    meta = fc["metadata"]
    assert meta["window"] == ["2026-12-10T18:47:00Z", "2026-12-10T20:47:00Z"]
    # the 20:30 report is returned by two windows but kept once; the 18:40 one is outside the 2 h
    assert meta["upstream_count"] == 11 + 2 + 1
    assert meta["count"] == 12
    times = [f["properties"]["obs_time"] for f in fc["features"]]
    assert times.count("2026-12-10T20:30:00Z") == 1
    assert "2026-12-10T18:40:00Z" not in times
    assert times == sorted(times, reverse=True)  # newest first, like AWC
    assert meta["truncated"] is False and meta["incomplete"] is False


def test_pireps_partial_truncation(upstream):
    rec = load("pirep")[0]
    t0 = datetime(2026, 12, 10, 20, 0, tzinfo=UTC).timestamp()
    # 400 distinct reports in 19:30-20:00 (one window hits the AWC cap), a few elsewhere
    busy = [dict(rec, obsTime=int(t0 - 60 - k), rawOb=f"UA {k}") for k in range(awc.MAX_RESULTS)]
    upstream.pirep_records = [*busy, *load("pirep")[:3]]
    fc = awc.pireps(awc.CONUS_BBOX, 2)
    meta = fc["metadata"]
    assert meta["truncated"] is True
    assert [w["truncated"] for w in meta["windows"]] == [False, False, True, False, False]
    assert meta["count"] > awc.MAX_RESULTS  # no longer cut at the newest 400


def test_cache_key_is_the_window_only(upstream):
    awc.pireps(awc.CONUS_BBOX, 2)  # 5 windows
    awc.pireps(awc.CONUS_BBOX, 1)  # its 3 windows are a prefix of those: all cached
    awc.pireps((30.0, -110.0, 40.0, -100.0), 1)  # M8c: other bbox, same upstream keys
    assert len(upstream.requests) == 5
    awc.advisories("sigmet")
    awc.advisories("sigmet")
    assert len(upstream.requests) == 6


def test_upstream_request_shape(upstream):
    awc.pireps(awc.CONUS_BBOX, 2)
    req = next(r for r in upstream.requests if r.url.params.get("date") == "20261210_2100")
    assert str(req.url).startswith("https://aviationweather.gov/api/data/pirep?")
    assert dict(req.url.params) == {
        "bbox": "20,-130,55,-60",
        "date": "20261210_2100",
        "age": "0.5",
        "format": "json",
    }
    ua = req.headers["user-agent"]
    assert ua == awc.USER_AGENT and "@" not in ua  # generic, no personal data
    for kind, endpoint in (("sigmet", "airsigmet"), ("isigmet", "isigmet"), ("gairmet", "gairmet")):
        awc.advisories(kind)
        assert upstream.requests[-1].url.path == f"/api/data/{endpoint}"


def test_stale_copy_on_upstream_error(upstream):
    awc.advisories("isigmet")
    upstream.status = 500
    upstream.clock.t += awc.TTL_S + 1
    fc = awc.advisories("isigmet")
    assert len(upstream.requests) == 2
    assert fc["metadata"]["stale"] is True and len(fc["features"]) == 3
    upstream.clock.t += awc.STALE_MAX_S
    with pytest.raises(awc.AwcError):
        awc.advisories("isigmet")


def test_error_without_cache(upstream):
    upstream.status = 429
    with pytest.raises(awc.AwcError, match="429"):
        awc.advisories("gairmet")


def test_204_is_empty(monkeypatch):
    c = awc.AwcClient(clock=FakeClock(), transport=httpx.MockTransport(lambda r: httpx.Response(204)))
    monkeypatch.setattr(awc, "client", c)
    fc = awc.advisories("sigmet")
    assert fc["features"] == [] and fc["metadata"]["count"] == 0


def test_rate_guard(upstream, monkeypatch):
    monkeypatch.setattr(awc, "MAX_UPSTREAM_PER_MIN", 4)
    awc.pireps(awc.CONUS_BBOX, 1)  # 3 windows
    awc.advisories("sigmet")
    with pytest.raises(awc.AwcRateLimited) as e:
        awc.advisories("isigmet")  # nothing can be fetched or served from cache
    assert e.value.retry_after == 60  # all 4 guard entries were made at the same clock time
    assert len(upstream.requests) == 4
    upstream.clock.t += 45
    with pytest.raises(awc.AwcRateLimited) as e:
        awc.advisories("isigmet")
    assert e.value.retry_after == 15  # until the oldest entry leaves the sliding minute
    upstream.clock.t += 16  # window slides
    awc.advisories("isigmet")
    assert len(upstream.requests) == 5


def test_rate_guard_partial_windows(upstream, monkeypatch):
    monkeypatch.setattr(awc, "MAX_UPSTREAM_PER_MIN", 6)
    awc.pireps(awc.CONUS_BBOX, 2)  # 5 requests
    fc = awc.pireps(awc.CONUS_BBOX, 3)  # 5 shared windows cached, 2 new; budget allows 1
    meta = fc["metadata"]
    assert len(upstream.requests) == 6
    assert meta["incomplete"] is True
    assert sum("error" in w for w in meta["windows"]) == 1
    assert len(fc["features"]) == 11  # the windows served from the cache still count


def test_concurrent_requests_collapse(upstream):
    from concurrent.futures import ThreadPoolExecutor

    with ThreadPoolExecutor(8) as pool:
        results = list(pool.map(lambda _: awc.advisories("gairmet"), range(8)))
    assert len(upstream.requests) == 1
    assert all(r["features"] == results[0]["features"] for r in results)


def test_pirep_windows_fetched_concurrently(monkeypatch):
    """The 5 windows of a 2 h request are in flight together (a barrier of 5 would time out if
    they were fetched one by one); a second identical request at the same time waits on the
    per-(endpoint, params) locks and is served from the cache: 5 upstream requests in total."""
    import threading
    from concurrent.futures import ThreadPoolExecutor

    up = Upstream()
    all_in_flight = threading.Barrier(5, timeout=5)

    def handler(request):
        all_in_flight.wait()
        return up(request)

    c = awc.AwcClient(clock=FakeClock(), transport=httpx.MockTransport(handler))
    monkeypatch.setattr(awc, "client", c)
    monkeypatch.setattr(awc, "utcnow", lambda: RECORDED_AT)
    with ThreadPoolExecutor(2) as pool:
        a, b = pool.map(lambda _: awc.pireps(awc.CONUS_BBOX, 2), range(2))
    assert len(up.requests) == 5 == c.upstream_requests
    assert a["features"] == b["features"] and a["metadata"]["count"] == 11
    assert a["metadata"]["incomplete"] is False and b["metadata"]["incomplete"] is False
    assert len(c._fetch_locks) == 0


def test_failed_window_logs_and_flags_incomplete(upstream, monkeypatch, caplog):
    real = upstream.__call__

    def flaky(request):
        if request.url.params.get("date") == "20261210_2030":
            return httpx.Response(500, json={"status": "error"})
        return real(request)

    c = awc.AwcClient(clock=FakeClock(), transport=httpx.MockTransport(flaky))
    monkeypatch.setattr(awc, "client", c)
    with caplog.at_level("WARNING", logger="wogm.awc"):
        fc = awc.pireps(awc.CONUS_BBOX, 2)
    meta = fc["metadata"]
    assert meta["incomplete"] is True
    assert [("error" in w) for w in meta["windows"]] == [False, True, False, False, False]
    assert any("20:00:00Z..2026-12-10T20:30:00Z failed" in r.getMessage() for r in caplog.records)


# ---------------------------------------------------------------- HTTP API


@pytest.fixture
def api(upstream):
    return TestClient(app_module.app)


def test_api_pireps(api, upstream):
    r = api.get("/api/pireps", params={"bbox": "20,-130,55,-60", "age": 2})
    assert r.status_code == 200
    body = r.json()
    assert body["type"] == "FeatureCollection"
    assert len(body["features"]) == 11
    assert body["metadata"]["bbox"] == [20.0, -130.0, 55.0, -60.0]
    assert body["metadata"]["age_h"] == 2
    assert body["metadata"]["window"] == ["2026-12-10T18:47:00Z", "2026-12-10T20:47:00Z"]
    r2 = api.get("/api/pireps")  # defaults: CONUS bbox, 2 h -> same cache entries
    assert r2.json()["metadata"]["cached"] is True
    assert len(upstream.requests) == 5


def test_api_pireps_fl_filter(api, upstream):
    body = api.get("/api/pireps", params={"fl": "FL340"}).json()
    assert body["metadata"]["count"] == 2
    assert api.get("/api/pireps").json()["metadata"]["count"] == 11  # filter does not touch the cache
    assert len(upstream.requests) == 5


@pytest.mark.parametrize(
    "params",
    [{"bbox": "1,2,3"}, {"age": 0}, {"age": 7}, {"fl": "FLabc"}, {"bbox": "60,0,50,10"}],
)
def test_api_pireps_bad_params(api, params, upstream):
    assert api.get("/api/pireps", params=params).status_code in (400, 422)
    assert upstream.requests == []


@pytest.mark.parametrize("kind,count", [("sigmet", 2), ("isigmet", 3), ("gairmet", 5)])
def test_api_advisories(api, kind, count):
    body = api.get("/api/advisories", params={"type": kind}).json()
    assert body["type"] == "FeatureCollection"
    assert body["metadata"]["count"] == count
    assert body["metadata"]["type"] == kind


def test_api_advisories_bad_type(api, upstream):
    assert api.get("/api/advisories", params={"type": "metar"}).status_code == 400
    assert upstream.requests == []


def test_api_upstream_errors(api, upstream, monkeypatch):
    upstream.status = 503
    assert api.get("/api/advisories", params={"type": "sigmet"}).status_code == 502
    monkeypatch.setattr(awc, "MAX_UPSTREAM_PER_MIN", 0)
    assert api.get("/api/advisories", params={"type": "isigmet"}).status_code == 503


# ---------------------------------------------------------------- M8c: fixed upstream region


TEN_BBOXES = [
    (-90.0, -180.0, 90.0, 180.0),  # world
    awc.CONUS_BBOX,
    (30.0, -100.0, 40.0, -90.0),
    (25.0, -125.0, 50.0, -65.0),
    (35.0, -80.0, 45.0, -70.0),
    (10.0, -170.0, 60.0, -50.0),
    (0.0, 0.0, 10.0, 10.0),  # outside the region
    (40.0, -110.0, 45.0, -100.0),
    (21.0, -129.0, 54.0, -61.0),
    (33.0, -97.0, 34.0, -96.0),
]


def test_ten_bboxes_cost_at_most_the_fixed_keys(upstream):
    """Eval r3 row 15: the upstream cost no longer depends on the client's bbox."""
    for box in TEN_BBOXES:
        awc.pireps(box, 6)
    assert len(upstream.requests) == awc.PIREP_KEYS == 12
    assert all(r.url.params["bbox"] == "20,-130,55,-60" for r in upstream.requests)
    for age in range(1, awc.MAX_AGE_H + 1):  # every age reuses those keys
        awc.pireps(TEN_BBOXES[age], age)
    assert len(upstream.requests) == 12
    for kind in awc.ADVISORY_TYPES:  # the guard still has room for every advisory type
        awc.advisories(kind)
    assert len(upstream.requests) == 12 + len(awc.ADVISORY_TYPES) <= awc.MAX_UPSTREAM_PER_MIN


def test_all_ages_over_half_an_hour_stay_within_the_key_set():
    for minute in range(0, 30):
        now = RECORDED_AT.replace(minute=minute)
        keys = {w for age in range(1, awc.MAX_AGE_H + 1) for w in awc.pirep_windows(now, age)}
        assert keys == set(awc.all_pirep_windows(now)) and len(keys) == awc.PIREP_KEYS


def test_guard_fits_all_keys(monkeypatch):
    assert 2 * awc.MAX_AGE_H + len(awc.ADVISORY_TYPES) <= awc.MAX_UPSTREAM_PER_MIN  # 12 + 3 <= 20
    awc.check_guard_fits_all_keys()
    monkeypatch.setattr(awc, "MAX_UPSTREAM_PER_MIN", 14)
    with pytest.raises(RuntimeError, match="15 AWC upstream keys"):
        awc.check_guard_fits_all_keys()


def test_bbox_is_a_local_filter(upstream):
    box = (30.0, -100.0, 40.0, -90.0)
    fc = awc.pireps(box, 2)
    inside = [r for r in load("pirep") if 30 <= r["lat"] <= 40 and -100 <= r["lon"] <= -90]
    assert 0 < len(inside) < 11
    assert fc["metadata"]["count"] == len(fc["features"]) == len(inside)
    for f in fc["features"]:
        lon, lat = f["geometry"]["coordinates"]
        assert 30 <= lat <= 40 and -100 <= lon <= -90
    meta = fc["metadata"]
    assert meta["bbox"] == list(box) and meta["upstream_bbox"] == list(awc.PIREP_REGION)
    assert meta["clipped"] is False
    assert meta["upstream_count"] == 11  # what the region windows returned


def test_bbox_outside_region_is_clipped(upstream):
    world = awc.pireps((-90.0, -180.0, 90.0, 180.0), 2)
    assert world["metadata"]["clipped"] is True and world["metadata"]["count"] == 11
    conus = awc.pireps(awc.CONUS_BBOX, 2)
    assert conus["metadata"]["clipped"] is False
    n = len(upstream.requests)
    far = awc.pireps((0.0, 0.0, 10.0, 10.0), 6)
    assert far["features"] == [] and far["metadata"]["clipped"] is True
    assert far["metadata"]["incomplete"] is False
    assert len(upstream.requests) == n  # no overlap with the region: nothing fetched


def test_clip_bbox():
    assert awc.clip_bbox(awc.CONUS_BBOX) == (awc.CONUS_BBOX, False)
    assert awc.clip_bbox((10.0, -140.0, 30.0, -100.0)) == ((20.0, -130.0, 30.0, -100.0), True)
    assert awc.clip_bbox((0.0, 0.0, 10.0, 10.0)) == (None, True)


def test_api_pireps_world_bbox_metadata(api, upstream):
    body = api.get("/api/pireps", params={"bbox": "-90,-180,90,180", "age": 6}).json()
    assert body["metadata"]["clipped"] is True
    assert body["metadata"]["upstream_bbox"] == [20.0, -130.0, 55.0, -60.0]
    assert len(upstream.requests) == 12


def test_api_awc_guard_503_has_retry_after(api, upstream, monkeypatch):
    monkeypatch.setattr(awc, "MAX_UPSTREAM_PER_MIN", 1)
    assert api.get("/api/advisories", params={"type": "sigmet"}).status_code == 200
    upstream.clock.t += 20
    r = api.get("/api/advisories", params={"type": "gairmet"})
    assert r.status_code == 503
    assert int(r.headers["Retry-After"]) == 40 >= 1
    assert "retry in 40 s" in r.json()["detail"]
