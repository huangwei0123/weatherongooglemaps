// node --test tests/web/  (helpers of the embedding examples in web/examples/)
import assert from "node:assert/strict";
import { test } from "node:test";

import {
  apiBase,
  escapeHtml,
  isHttpUrl,
  latestTemplate,
  loadLegend,
  loadSigmets,
  loadTileSource,
  mapParams,
  statusText,
  tileJsonUrl,
} from "../../web/examples/common.js";

const API = "http://127.0.0.1:8000";

function jsonFetch(body, status = 200) {
  const calls = [];
  const fn = async (url) => {
    calls.push(url);
    return { ok: status < 400, status, json: async () => body };
  };
  fn.calls = calls;
  return fn;
}

test("apiBase: ?api=, page origin, fallback, refusals", () => {
  assert.equal(apiBase("?api=http://127.0.0.1:8000", "http://127.0.0.1:8002"), API);
  assert.equal(apiBase("?api=https://wx.example.org/wogm/", "x"), "https://wx.example.org/wogm");
  assert.equal(apiBase("", "http://127.0.0.1:8000"), API);
  assert.equal(apiBase("", "null"), API); // file:// pages
  assert.throws(() => apiBase("?api=javascript:alert(1)", ""), /http/);
  assert.throws(() => apiBase("?api=http://u:p@evil.example", ""), /user info/);
  assert.throws(() => apiBase("?api=not a url", ""), /not a URL/);
});

test("mapParams validates and defaults", () => {
  assert.deepEqual(mapParams(""), { layer: "gtg_edr", level: "FL340", fhr: 1 });
  assert.deepEqual(mapParams("?layer=ifi_prob&level=fl100&fhr=6"), { layer: "ifi_prob", level: "FL100", fhr: 6 });
  assert.deepEqual(mapParams("?layer=ifi_prob"), { layer: "ifi_prob", level: null, fhr: 1 });
  assert.deepEqual(mapParams("?layer=../x&level=<b>&fhr=1e3"), { layer: "gtg_edr", level: "FL340", fhr: 1 });
});

test("URL builders", () => {
  const p = { layer: "gtg_edr", level: "FL340", fhr: 1 };
  assert.equal(tileJsonUrl(API, p), `${API}/tilejson/gtg_edr.json?fhr=1&level=FL340`);
  assert.equal(latestTemplate(API, p), `${API}/tiles/gtg_edr/latest/1/{z}/{x}/{y}.png?level=FL340`);
  assert.equal(latestTemplate(API, { layer: "t2m", level: null, fhr: 3 }), `${API}/tiles/t2m/latest/3/{z}/{x}/{y}.png`);
  assert.ok(isHttpUrl("https://a.example/tiles/{z}/{x}/{y}.png"));
  assert.ok(!isHttpUrl("javascript:alert(1)") && !isHttpUrl("/relative/{z}") && !isHttpUrl(null));
});

test("escapeHtml", () => {
  assert.equal(escapeHtml(`<img src=x onerror="a('b')">&`), "&#60;img src=x onerror=&#34;a(&#39;b&#39;)&#34;&#62;&#38;");
});

test("loadTileSource reads a TileJSON", async () => {
  const tj = {
    tilejson: "3.0.0",
    tiles: [`${API}/tiles/gtg_edr/2026121114/1/{z}/{x}/{y}.png?level=FL340`],
    minzoom: 0,
    maxzoom: 7,
    bounds: [-134.1, 21.1, -60.9, 52.7],
    attribution: "NOAA <b>",
    "wogm:run": "2026121114",
    "wogm:valid": "2026-12-11T15:00Z",
    "wogm:legend": `${API}/api/layers/gtg_edr/legend`,
    name: "GTG",
  };
  const f = jsonFetch(tj);
  const src = await loadTileSource(API, { layer: "gtg_edr", level: "FL340", fhr: 1 }, f);
  assert.equal(f.calls[0], `${API}/tilejson/gtg_edr.json?fhr=1&level=FL340`);
  assert.equal(src.viaTileJson, true);
  assert.deepEqual(src.tiles, tj.tiles);
  assert.deepEqual(src.bounds, tj.bounds);
  assert.equal(src.run, "2026121114");
  assert.match(statusText(src, { fc: { features: [1, 2] }, error: null }), /run 2026121114.*2 SIGMET/);
});

test("loadTileSource falls back to the latest template (CORS blocked, bad docs)", async () => {
  const p = { layer: "gtg_edr", level: "FL340", fhr: 1 };
  const blocked = async () => {
    throw new TypeError("Failed to fetch");
  };
  for (const f of [blocked, jsonFetch({}, 404), jsonFetch({ tilejson: "3.0.0", tiles: ["javascript:x"] })]) {
    const src = await loadTileSource(API, p, f);
    assert.equal(src.viaTileJson, false);
    assert.deepEqual(src.tiles, [latestTemplate(API, p)]);
    assert.match(src.error, /TileJSON not readable/);
  }
});

test("loadSigmets keeps polygons only; errors are reported", async () => {
  const fc = {
    type: "FeatureCollection",
    features: [
      { type: "Feature", geometry: { type: "Polygon", coordinates: [] }, properties: {} },
      { type: "Feature", geometry: { type: "Point", coordinates: [0, 0] }, properties: {} },
      { type: "Feature", geometry: null, properties: {} },
    ],
  };
  const ok = await loadSigmets(API, jsonFetch(fc));
  assert.equal(ok.error, null);
  assert.equal(ok.fc.features.length, 1);
  const bad = await loadSigmets(API, async () => {
    throw new TypeError("Failed to fetch");
  });
  assert.match(bad.error, /SIGMETs not readable/);
  assert.equal(bad.fc.features.length, 0);
});

test("loadLegend drops invalid colours", async () => {
  const body = { stops: [{ value: 0.15, color: "#ffff00", label: "light" }, { value: 1, color: "red;x:y" }] };
  assert.deepEqual(await loadLegend(`${API}/l`, jsonFetch(body)), [{ color: "#ffff00", label: "light" }]);
  assert.deepEqual(await loadLegend(null, jsonFetch(body)), []);
});
