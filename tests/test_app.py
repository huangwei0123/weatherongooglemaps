"""Server smoke tests (no network: run discovery and field loading are monkeypatched)."""

from __future__ import annotations

import io
import re
from datetime import UTC, datetime, timedelta

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from tests.conftest import make_global_field
from wogm import app as app_module

REAL_LOAD_FIELD = app_module.load_field


@pytest.fixture
def client(tmp_path, monkeypatch):
    calls: list[tuple[str, int]] = []

    def fake_load(layer, run, fhr, level=None):
        calls.append((run, fhr))
        return make_global_field()

    def no_network():
        raise AssertionError("network discovery must not be called in tests")

    monkeypatch.setattr(app_module, "data_dir", lambda: tmp_path)
    monkeypatch.setattr(app_module, "load_field", fake_load)
    monkeypatch.setattr(app_module, "discover_latest_run", lambda source: "2026120918")
    monkeypatch.setattr(app_module, "_latest", {})
    monkeypatch.setattr(app_module, "_fields", {})
    monkeypatch.setattr(app_module.gfs, "latest_run", no_network)
    c = TestClient(app_module.app)
    c.calls = calls  # type: ignore[attr-defined]
    c.app_tmp = tmp_path  # type: ignore[attr-defined]
    return c


def test_layers(client):
    r = client.get("/api/layers")
    assert r.status_code == 200
    names = [layer["name"] for layer in r.json()]
    assert "t2m" in names


def test_layers_metadata(client):
    t2m = next(layer for layer in client.get("/api/layers").json() if layer["name"] == "t2m")
    assert t2m["source"] == "gfs"
    assert t2m["levels"] is None
    assert t2m["fhrs"] == list(range(0, 49, 3))
    assert t2m["legend"] == {"type": "continuous", "range": [-40.0, 40.0]}


def test_runs_latest_discovery(client):
    r = client.get("/api/runs/latest")
    assert r.status_code == 200
    body = r.json()
    assert body["run"] == "2026120918"
    assert body["source"] == "gfs" and body["from"] == "discovery"
    assert body["fhrs"] == list(range(0, 49, 3))
    assert client.get("/api/runs/latest?source=gfs").json() == body
    assert client.get("/api/runs/latest?source=nope").status_code == 404


def test_runs_latest_reads_manifest(client, tmp_path, monkeypatch):
    run = (datetime.now(UTC) - timedelta(hours=6)).replace(minute=0, second=0, microsecond=0)
    run = run.replace(hour=run.hour - run.hour % 6)
    rid = run.strftime("%Y%m%d%H")
    app_module.gfs.write_manifest(rid, [0, 3, 6], [{"var": "TMP", "level": "2 m above ground"}], tmp_path)
    body = client.get("/api/runs/latest?source=gfs").json()
    assert body == {"source": "gfs", "run": rid, "fhrs": [0, 3, 6], "from": "manifest"}
    # "latest" tiles resolve to the manifest run
    r = client.get("/tiles/t2m/latest/3/1/0/0.png")
    assert r.status_code == 200 and r.headers["X-WOGM-Run"] == rid


def test_runs_latest_ignores_stale_manifest(client, tmp_path):
    app_module.gfs.write_manifest("2020010100", [0], [], tmp_path)
    body = client.get("/api/runs/latest").json()
    assert body["run"] == "2026120918" and body["from"] == "discovery"


def test_legend(client):
    r = client.get("/api/layers/t2m/legend")
    assert r.status_code == 200
    body = r.json()
    assert body["type"] == "continuous" and body["units"] == "°C"
    stops = body["stops"]
    assert len(stops) >= 2
    assert stops[0]["value"] == -40.0 and stops[-1]["value"] == 40.0
    assert all(re.fullmatch(r"#[0-9a-f]{6}", s["color"]) for s in stops)
    assert client.get("/api/layers/nope/legend").status_code == 404


def test_tile_png_and_cache(client, tmp_path):
    r = client.get("/tiles/t2m/latest/0/2/1/1.png")
    assert r.status_code == 200
    assert r.headers["content-type"] == "image/png"
    im = Image.open(io.BytesIO(r.content))
    assert im.size == (256, 256) and im.mode == "RGBA"
    cached = tmp_path / "tiles" / "t2m" / "2026120918" / "0" / "sfc" / "2" / "1" / "1.png"
    assert cached.read_bytes() == r.content
    # second request is served from disk / memory without reloading the field
    r2 = client.get("/tiles/t2m/2026120918/0/2/1/1.png")
    assert r2.status_code == 200 and r2.content == r.content
    assert client.calls == [("2026120918", 0)]


@pytest.mark.parametrize(
    ("url", "status"),
    [
        ("/tiles/nope/latest/0/0/0/0.png", 400),
        ("/tiles/t2m/badrun/0/0/0/0.png", 400),
        ("/tiles/t2m/latest/0/2/4/0.png", 404),
        ("/tiles/t2m/latest/0/8/0/0.png", 404),
        ("/tiles/t2m/latest/1/0/0/0.png", 404),  # fhr not in the layer's list (every 3 h)
        ("/tiles/t2m/latest/51/0/0/0.png", 404),  # beyond f048
        ("/tiles/t2m/latest/0/0/0/0.png?level=FL340", 400),  # level on a surface layer
        ("/tiles/t2m/2026120917/0/0/0/0.png", 400),  # not a GFS cycle hour
    ],
)
def test_tile_errors(client, url, status):
    assert client.get(url).status_code == status


def test_fhr_slider_hours_render(client):
    for fhr in (0, 24, 48):
        assert client.get(f"/tiles/t2m/latest/{fhr}/1/0/0.png").status_code == 200
    assert client.calls == [("2026120918", 0), ("2026120918", 24), ("2026120918", 48)]


def test_unknown_level_is_404(client, monkeypatch):
    from dataclasses import replace

    fl_layer = replace(
        app_module.LAYERS["t2m"], name="fltest", levels=("FL100", "FL340"), default_level="FL340"
    )
    monkeypatch.setitem(app_module.LAYERS, "fltest", fl_layer)
    assert client.get("/tiles/fltest/latest/0/0/0/0.png?level=FL999").status_code == 404
    r = client.get("/tiles/fltest/latest/0/0/0/0.png?level=fl100")
    assert r.status_code == 200
    assert (client.app_tmp / "tiles" / "fltest" / "2026120918" / "0" / "FL100" / "0" / "0" / "0.png").exists()


def test_config_stub_without_local(client, monkeypatch, tmp_path):
    monkeypatch.setattr(app_module, "WEB_DIR", tmp_path)
    r = client.get("/config.js")
    assert r.status_code == 200
    assert 'MAPS_API_KEY: ""' in r.text
    assert "console.warn" in r.text


def test_config_local_served(client, monkeypatch, tmp_path):
    (tmp_path / "config.local.js").write_text(
        'window.WOGM_CONFIG = { MAPS_API_KEY: "test-key", MAP_ID: "" };'
    )
    monkeypatch.setattr(app_module, "WEB_DIR", tmp_path)
    r = client.get("/config.js")
    assert r.status_code == 200
    assert "test-key" in r.text


def test_index_served(client):
    r = client.get("/")
    assert r.status_code == 200
    assert "main.js" in r.text


@pytest.mark.parametrize(
    ("exc", "status"),
    [
        (app_module.gfs.RunNotFound("GFS run 2026120912 f000 not found on AWS or NOMADS"), 404),
        (RuntimeError("could not fetch: AWS: 503; NOMADS: 500"), 502),
    ],
)
def test_missing_run_is_404_other_upstream_errors_502(client, monkeypatch, exc, status):
    def fake_fetch(*args, **kwargs):
        raise exc

    monkeypatch.setattr(app_module, "load_field", REAL_LOAD_FIELD)
    monkeypatch.setattr(app_module.gfs, "fetch_field", fake_fetch)
    r = client.get("/tiles/t2m/2026120912/0/0/0/0.png")  # inside the 4-run window
    assert r.status_code == status
    assert str(exc) in r.json()["detail"]


def test_dafs_layers_metadata(client):
    layers = {layer["name"]: layer for layer in client.get("/api/layers").json()}
    gtg, prob, sev = layers["gtg_edr"], layers["ifi_prob"], layers["ifi_sev"]
    assert gtg["source"] == prob["source"] == sev["source"] == "dafs"
    assert gtg["product"] == "gtg" and prob["product"] == sev["product"] == "ifi"
    assert gtg["fhrs"] == list(range(0, 19))
    assert prob["fhrs"] == sev["fhrs"] == list(range(1, 19))
    assert gtg["levels"][0] == "FL010" and gtg["levels"][-1] == "FL450" and len(gtg["levels"]) == 45
    assert prob["levels"][-1] == "FL300" and len(prob["levels"]) == 30
    assert gtg["default_level"] == "FL340" and prob["default_level"] == "FL100"
    assert gtg["legend"]["bins"] == [0.15, 0.20, 0.44, 0.79]
    assert gtg["attribution"] == "NOAA/NWS DAFS (GTG v4, IFI v2)"


def test_dafs_legends(client):
    gtg = client.get("/api/layers/gtg_edr/legend").json()
    assert gtg["type"] == "bins"
    assert [s["label"] for s in gtg["stops"]] == ["light", "moderate", "severe", "extreme"]
    sev = client.get("/api/layers/ifi_sev/legend").json()
    assert [s["value"] for s in sev["stops"]] == [1.0, 2.0, 3.0, 4.0]
    prob = client.get("/api/layers/ifi_prob/legend").json()
    assert prob["type"] == "continuous" and prob["transparent_below"] == 5.0


def test_runs_latest_dafs(client):
    body = client.get("/api/runs/latest?source=dafs").json()
    assert body["source"] == "dafs" and body["run"] == "2026120918"
    assert body["fhrs"] == list(range(0, 19))


@pytest.mark.parametrize(
    ("url", "status"),
    [
        ("/tiles/ifi_prob/latest/0/4/3/5.png?level=FL100", 404),  # IFI has no f000
        ("/tiles/ifi_prob/latest/1/4/3/5.png?level=FL100", 200),
        ("/tiles/ifi_sev/latest/18/4/3/5.png?level=FL300", 200),
        ("/tiles/ifi_prob/latest/1/4/3/5.png?level=FL340", 404),  # IFI tops out at FL300
        ("/tiles/gtg_edr/latest/0/4/3/5.png?level=FL340", 200),
        ("/tiles/gtg_edr/latest/19/4/3/5.png?level=FL340", 404),
        ("/tiles/gtg_edr/latest/1/4/3/5.png?level=FL455", 404),
        ("/tiles/gtg_edr/2026120917/1/4/3/5.png", 200),  # DAFS runs are hourly; default level
    ],
)
def test_dafs_tile_rules(client, url, status):
    assert client.get(url).status_code == status


def test_dafs_tile_inside_and_outside_domain(client, monkeypatch, tmp_path):
    from tests.conftest import make_lcc_field

    def fake_load(layer, run, fhr, level=None):
        client.calls.append((run, fhr, layer.name, level))
        return make_lcc_field(step=10, value="0.5")

    monkeypatch.setattr(app_module, "load_field", fake_load)
    r_in = client.get("/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340")
    r_out = client.get("/tiles/gtg_edr/latest/1/4/8/8.png?level=FL340")
    assert r_in.status_code == r_out.status_code == 200
    assert Image.open(io.BytesIO(r_in.content)).getextrema()[3] == (0, 255)
    assert Image.open(io.BytesIO(r_out.content)).getextrema()[3] == (0, 0)
    # one field load (the inside tile); the outside tile is answered from the grid constants (M8a)
    assert client.calls == [("2026120918", 1, "gtg_edr", "FL340")]
    gtg_dir = app_module.LAYERS["gtg_edr"].cache_name()  # "gtg_edr@e12": mask is in the cache key
    assert gtg_dir.startswith("gtg_edr@e")
    tiles = tmp_path / "tiles" / gtg_dir / "2026120918" / "1" / "FL340" / "4"
    assert (tiles / "3" / "5.png").exists()
    assert not (tiles / "8" / "8.png").exists()  # nothing written for out-of-domain tiles


def test_dafs_load_field_routing(client, monkeypatch, tmp_path):
    from tests.conftest import make_lcc_field

    seen = []

    def fake_fetch(run, product, fhr, var, fl, data_dir=None, client=None):
        seen.append((run.strftime("%Y%m%d%H"), product, fhr, var, fl))
        return tmp_path / "f.grib2"

    monkeypatch.setattr(app_module, "load_field", REAL_LOAD_FIELD)
    monkeypatch.setattr(app_module.dafs, "fetch_field", fake_fetch)
    monkeypatch.setattr(app_module.dafs, "open_field", lambda p: make_lcc_field(step=10, value="0.3"))
    assert client.get("/tiles/ifi_sev/2026120917/2/4/3/5.png?level=FL120").status_code == 200
    assert seen == [("2026120917", "ifi", 2, "ICESEV", "FL120")]

    def gone(*args, **kwargs):
        raise app_module.gfs.RunNotFound("DAFS ifi run 2026120914 f001 not found on NOMADS")

    monkeypatch.setattr(app_module.dafs, "fetch_field", gone)
    r = client.get("/tiles/ifi_prob/2026120914/1/4/3/5.png")  # inside the 6-run window
    assert r.status_code == 404 and "not found on NOMADS" in r.json()["detail"]


def test_field_cache_is_bounded_by_bytes(client, monkeypatch):
    from tests.conftest import make_lcc_field

    field_bytes = make_lcc_field(step=10, value="0.3").nbytes
    monkeypatch.setattr(app_module, "FIELD_CACHE_BYTES", int(field_bytes * 2.5))
    monkeypatch.setattr(app_module, "load_field", lambda *a, **k: make_lcc_field(step=10, value="0.3"))
    for fhr in range(1, 6):
        assert client.get(f"/tiles/gtg_edr/latest/{fhr}/4/3/5.png").status_code == 200
    assert len(app_module._fields) == 2
    assert [k[3] for k in app_module._fields] == [4, 5]  # least recently used evicted first


# ---------------------------------------------------------------- M8a: run window, domain, 503


@pytest.mark.parametrize(
    ("url", "status"),
    [
        ("/tiles/t2m/2026120900/0/2/1/1.png", 200),  # 4th-newest GFS cycle (latest 2026120918)
        ("/tiles/t2m/2026120818/0/2/1/1.png", 404),  # 5th-newest: outside the window
        ("/tiles/t2m/2024060100/0/0/0/0.png", 404),  # AWS archive run
        ("/tiles/t2m/2026121000/0/0/0/0.png", 404),  # newer than the latest run
        ("/tiles/gtg_edr/2026120913/1/4/3/5.png", 200),  # 6th-newest DAFS cycle
        ("/tiles/gtg_edr/2026120912/1/4/3/5.png", 404),
        ("/tiles/t2m/2024060101/0/0/0/0.png", 400),  # invalid cycle hour stays 400
    ],
)
def test_explicit_run_window(client, url, status):
    r = client.get(url)
    assert r.status_code == status
    if status == 404:
        assert "outside the served window" in r.json()["detail"]
        assert client.calls == []  # refused before any load / download
        assert not (client.app_tmp / "tiles").exists()


def test_run_window_is_configurable(client, monkeypatch):
    from wogm import config

    monkeypatch.setattr(config, "settings", config.Settings(keep_runs_gfs=1))
    assert client.get("/tiles/t2m/2026120912/0/0/0/0.png").status_code == 404
    assert client.get("/tiles/t2m/2026120918/0/0/0/0.png").status_code == 200
    assert client.get("/tiles/t2m/latest/0/0/0/0.png").status_code == 200


def test_out_of_domain_tile_needs_no_field(client):
    r = client.get("/tiles/gtg_edr/latest/2/4/8/8.png?level=FL300")  # fhr 2, z4 x8 y8: Africa
    assert r.status_code == 200 and r.headers["content-type"] == "image/png"
    im = Image.open(io.BytesIO(r.content))
    assert im.size == (256, 256) and im.getextrema()[3] == (0, 0)
    assert r.headers["X-WOGM-Run"] == "2026120918"
    assert client.calls == []
    assert not (client.app_tmp / "tiles").exists()
    # GFS is global: the same tile loads a field
    assert client.get("/tiles/t2m/latest/0/4/8/8.png").status_code == 200
    assert client.calls == [("2026120918", 0)]


def test_upstream_busy_is_503_with_retry_after(client, monkeypatch):
    def busy(layer, run, fhr, level=None):
        raise app_module.limits.UpstreamBusy("NOMADS request budget (60/min) exhausted", 17)

    monkeypatch.setattr(app_module, "load_field", busy)
    r = client.get("/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340")
    assert r.status_code == 503
    assert r.headers["Retry-After"] == "17"
    assert "budget" in r.json()["detail"]


def test_latest_discovery_budget_exhausted(client, monkeypatch):
    def busy(source):
        raise app_module.limits.UpstreamBusy("NOMADS request budget (60/min) exhausted", 9)

    monkeypatch.setattr(app_module, "discover_latest_run", busy)
    r = client.get("/api/runs/latest?source=dafs")
    assert r.status_code == 503 and r.headers["Retry-After"] == "9"
    # with a cached run on disk, that run is used instead
    (client.app_tmp / "dafs" / "2026120915").mkdir(parents=True)
    body = client.get("/api/runs/latest?source=dafs").json()
    assert body["run"] == "2026120915" and body["from"] == "cache"


# ---------------------------------------------------------------- M8b: gzip, headers, docs, 429


class FakeClock:
    def __init__(self, t: float = 1000.0) -> None:
        self.t = t

    def __call__(self) -> float:
        return self.t


def big_feature_collection(*args) -> dict:
    feats = [
        {
            "type": "Feature",
            "geometry": {"type": "Point", "coordinates": [-100 + i, 40]},
            "properties": {"i": i},
        }
        for i in range(50)
    ]
    return {"type": "FeatureCollection", "features": feats, "metadata": {"count": 50}}


@pytest.fixture
def fake_awc(monkeypatch):
    calls: list[tuple] = []

    def fake(*args):
        calls.append(args)
        return big_feature_collection()

    monkeypatch.setattr(app_module.awc, "pireps", fake)
    monkeypatch.setattr(app_module.awc, "advisories", fake)
    return calls


def test_json_is_gzipped_png_is_not(client, fake_awc):
    r = client.get("/api/pireps", headers={"Accept-Encoding": "gzip"})
    assert r.status_code == 200
    assert r.headers["content-encoding"] == "gzip"
    assert r.json()["metadata"]["count"] == 50  # httpx decodes it
    r = client.get("/api/advisories?type=isigmet", headers={"Accept-Encoding": "gzip"})
    assert r.headers["content-encoding"] == "gzip"
    t = client.get("/tiles/t2m/latest/0/2/1/1.png", headers={"Accept-Encoding": "gzip"})
    assert t.status_code == 200 and t.headers["content-type"] == "image/png"
    assert "content-encoding" not in t.headers
    # small responses (< 1000 bytes) stay plain
    small = client.get("/api/runs/latest", headers={"Accept-Encoding": "gzip"})
    assert "content-encoding" not in small.headers


def test_security_headers_on_all_responses(client, fake_awc):
    for url in ("/api/layers", "/tiles/t2m/latest/0/0/0/0.png", "/", "/tiles/nope/latest/0/0/0/0.png"):
        r = client.get(url)
        assert r.headers["x-content-type-options"] == "nosniff", url
        assert r.headers["referrer-policy"] == "strict-origin-when-cross-origin", url


def test_docs_on_by_default_and_hidden_with_wogm_docs_0(client, monkeypatch):
    assert client.get("/docs").status_code == 200
    assert client.get("/redoc").status_code == 200
    spec = client.get("/openapi.json")
    assert spec.status_code == 200 and "/tiles/{layer}/{run}/{fhr}/{z}/{x}/{y}.png" in spec.json()["paths"]
    monkeypatch.setattr(app_module.config, "settings", app_module.config.from_env({"WOGM_DOCS": "0"}))
    for url in ("/docs", "/redoc", "/openapi.json"):
        assert client.get(url).status_code == 404, url
    assert client.get("/api/layers").status_code == 200


def test_api_rate_limit_429_with_retry_after(client, fake_awc):
    clock = FakeClock()
    app_module.limits.reset(app_module.config.Settings(api_rate_per_min=30), clock=clock)
    codes = [client.get("/api/advisories?type=sigmet").status_code for _ in range(40)]
    assert codes.count(200) == 30 and codes.count(429) == 10
    r = client.get("/api/pireps")  # same bucket for all AWC endpoints
    assert r.status_code == 429 and r.headers["Retry-After"] == "2"
    assert "rate limit" in r.json()["detail"]
    assert len(fake_awc) == 30  # refused requests never reach the AWC client
    clock.t += 2
    assert client.get("/api/pireps").status_code == 200


def test_tile_rate_limit_and_proxy_header(client, monkeypatch):
    clock = FakeClock()
    app_module.limits.reset(app_module.config.Settings(tile_burst=3, tile_rate_per_min=60), clock=clock)
    url = "/tiles/t2m/latest/0/0/0/0.png"
    assert [client.get(url).status_code for _ in range(4)] == [200, 200, 200, 429]
    # X-Forwarded-For is ignored by default: a spoofed header does not give a new bucket
    r = client.get(url, headers={"X-Forwarded-For": "198.51.100.1"})
    assert r.status_code == 429 and r.headers["Retry-After"] == "1"
    # behind one trusted proxy, clients are told apart by the proxy's entry
    monkeypatch.setattr(app_module.config, "settings", app_module.config.Settings(trust_proxy=1))
    for ip in ("198.51.100.1", "198.51.100.2"):
        assert client.get(url, headers={"X-Forwarded-For": f"6.6.6.6, {ip}"}).status_code == 200
    clock.t += 1
    assert client.get(url).status_code == 200  # refilled (1 token/s)


def test_cold_tiles_charged_per_field_load_only(client):
    clock = FakeClock()
    app_module.limits.reset(app_module.config.Settings(cold_tile_per_min=2), clock=clock)
    # many tiles of one field: one load, one cold charge
    for x in range(4):
        assert client.get(f"/tiles/t2m/latest/0/2/{x}/1.png").status_code == 200
    assert client.get("/tiles/t2m/latest/3/2/0/1.png").status_code == 200  # 2nd field
    r = client.get("/tiles/t2m/latest/6/2/0/1.png")  # 3rd field load within the minute
    assert r.status_code == 429 and r.headers["Retry-After"] == "30"
    assert len(client.calls) == 2
    # cached tiles and loaded fields stay available
    assert client.get("/tiles/t2m/latest/0/2/0/1.png").status_code == 200
    assert client.get("/tiles/t2m/latest/3/2/1/1.png").status_code == 200
    clock.t += 30
    assert client.get("/tiles/t2m/latest/6/2/0/1.png").status_code == 200


def test_429_and_503_stay_distinct(client, monkeypatch):
    def busy(layer, run, fhr, level=None):
        raise app_module.limits.UpstreamBusy("NOMADS request budget (60/min) exhausted", 17)

    monkeypatch.setattr(app_module, "load_field", busy)
    app_module.limits.reset(app_module.config.Settings(tile_burst=1), clock=FakeClock())
    assert client.get("/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340").status_code == 503
    assert client.get("/tiles/gtg_edr/latest/1/4/3/5.png?level=FL340").status_code == 429


def test_pruned_grib_is_fetched_again(client, monkeypatch):
    calls: list[int] = []

    def flaky(layer, run, fhr, level=None):
        calls.append(fhr)
        if len(calls) == 1:
            raise FileNotFoundError("TMP_2m_f000.grib2 pruned")
        return make_global_field()

    monkeypatch.setattr(app_module, "load_field", flaky)
    assert client.get("/tiles/t2m/latest/0/1/0/0.png").status_code == 200
    assert calls == [0, 0]


def test_tile_cache_write_failure_still_serves(client, tmp_path):
    # the tile's cache dir path is blocked by a file: the write fails, the tile is still served
    blocker = tmp_path / "tiles" / "t2m" / "2026120918" / "0" / "sfc" / "1"
    blocker.parent.mkdir(parents=True)
    blocker.write_bytes(b"")
    r = client.get("/tiles/t2m/latest/0/1/0/0.png")
    assert r.status_code == 200 and r.headers["content-type"] == "image/png"


def test_new_cache_files_are_counted_for_the_pruner(client, monkeypatch):
    p = app_module.cache.Pruner(data_dir=lambda: client.app_tmp, every_files=2)
    monkeypatch.setattr(app_module, "pruner", p)
    client.get("/tiles/t2m/latest/0/1/0/0.png")  # one field load + one tile written
    assert p._new_files == 2 and p._wake.is_set()
