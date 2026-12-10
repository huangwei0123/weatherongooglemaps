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
        (app_module.gfs.RunNotFound("GFS run 2030010100 f000 not found on AWS or NOMADS"), 404),
        (RuntimeError("could not fetch: AWS: 503; NOMADS: 500"), 502),
    ],
)
def test_missing_run_is_404_other_upstream_errors_502(client, monkeypatch, exc, status):
    def fake_fetch(*args, **kwargs):
        raise exc

    monkeypatch.setattr(app_module, "load_field", REAL_LOAD_FIELD)
    monkeypatch.setattr(app_module.gfs, "fetch_field", fake_fetch)
    r = client.get("/tiles/t2m/2030010100/0/0/0/0.png")
    assert r.status_code == status
    assert str(exc) in r.json()["detail"]
