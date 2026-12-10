"""Server smoke tests (no network: run discovery and field loading are monkeypatched)."""

from __future__ import annotations

import io

import pytest
from fastapi.testclient import TestClient
from PIL import Image

from tests.conftest import make_global_field
from wogm import app as app_module


@pytest.fixture
def client(tmp_path, monkeypatch):
    calls: list[tuple[str, int]] = []

    def fake_load(layer, run, fhr):
        calls.append((run, fhr))
        return make_global_field()

    def no_network():
        raise AssertionError("network discovery must not be called in tests")

    monkeypatch.setattr(app_module, "data_dir", lambda: tmp_path)
    monkeypatch.setattr(app_module, "load_field", fake_load)
    monkeypatch.setattr(app_module, "discover_latest_run", lambda: "2026120918")
    monkeypatch.setattr(app_module, "_latest", None)
    monkeypatch.setattr(app_module, "_fields", {})
    monkeypatch.setattr(app_module.gfs, "latest_run", no_network)
    c = TestClient(app_module.app)
    c.calls = calls  # type: ignore[attr-defined]
    return c


def test_layers(client):
    r = client.get("/api/layers")
    assert r.status_code == 200
    names = [layer["name"] for layer in r.json()]
    assert "t2m" in names


def test_runs_latest(client):
    r = client.get("/api/runs/latest")
    assert r.status_code == 200
    assert r.json() == {"run": "2026120918", "fhrs": [0]}


def test_tile_png_and_cache(client, tmp_path):
    r = client.get("/tiles/t2m/latest/0/2/1/1.png")
    assert r.status_code == 200
    assert r.headers["content-type"] == "image/png"
    im = Image.open(io.BytesIO(r.content))
    assert im.size == (256, 256) and im.mode == "RGBA"
    cached = tmp_path / "tiles" / "t2m" / "2026120918" / "0" / "2" / "1" / "1.png"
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
        ("/tiles/t2m/latest/6/0/0/0.png", 404),
    ],
)
def test_tile_errors(client, url, status):
    assert client.get(url).status_code == status


def test_config_stub_without_local(client, monkeypatch, tmp_path):
    monkeypatch.setattr(app_module, "WEB_DIR", tmp_path)
    r = client.get("/config.js")
    assert r.status_code == 200
    assert 'MAPS_API_KEY: ""' in r.text
    assert "console.warn" in r.text


def test_config_local_served(client, monkeypatch, tmp_path):
    (tmp_path / "config.local.js").write_text('window.WOGM_CONFIG = { MAPS_API_KEY: "test-key", MAP_ID: "" };')
    monkeypatch.setattr(app_module, "WEB_DIR", tmp_path)
    r = client.get("/config.js")
    assert r.status_code == 200
    assert "test-key" in r.text


def test_index_served(client):
    r = client.get("/")
    assert r.status_code == 200
    assert "main.js" in r.text
