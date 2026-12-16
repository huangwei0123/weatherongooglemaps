// wogm front-end: weather tile overlays on a Leaflet/OSM map (default) or Google Maps (optional).
// Controls (layer, level, forecast-hour slider, opacity, legend) are driven by /api/layers, so any
// layer the server lists (GFS 3-hourly, DAFS hourly GTG/IFI, ...) works without front-end changes.
// AWC PIREP / SIGMET / G-AIRMET overlays (overlays.js) can be toggled on top of any tile layer.
// URL parameters: ?layer=gtg_edr&fhr=3&level=FL340&overlays=pireps,sigmet&flfilter=1&opacity=70&panel=0
//   opacity=0..100  keeps that opacity across layer switches (otherwise each layer's default alpha)
//   panel=0|1       collapsed / expanded control panel (also remembered in localStorage)

import {
  AWC_ATTRIBUTION,
  PIREP_ICON_SIZE,
  advisoryStyle,
  featureDetails,
  initOverlays,
  pirepIcon,
  pirepRank,
} from "./overlays.js";
import {
  debounce,
  fhrIndexForValid,
  formatRun,
  formatRunValid,
  formatValidMs,
  nearestIndex,
  pad3,
  panelCollapsed,
  parseOpacity,
  validMs,
} from "./util.js";

const MAX_ZOOM = 7; // the server renders z0-z7
const DEFAULT_OPACITY = 0.6;
// The forecast slider updates its label on every input event, but the tile URL only on release
// (change) or after this pause, so a drag does not make the server download every hour in between.
const SLIDER_COMMIT_MS = 250;
const PANEL_STORAGE_KEY = "wogm.panel";
const ICON = PIREP_ICON_SIZE;
const SOURCE_ATTRIBUTION = {
  gfs: 'Weather: <a href="https://www.nco.ncep.noaa.gov/pmb/products/gfs/">NOAA GFS</a>',
  dafs: 'Weather: <a href="https://nomads.ncep.noaa.gov/pub/data/nccf/com/dafs/prod/">NOAA/NWS DAFS (GTG v4, IFI v2)</a>',
};
const DEFAULT_ATTRIBUTION = 'Weather: <a href="https://www.weather.gov/">NOAA/NWS</a>';

const config = window.WOGM_CONFIG ?? { MAPS_API_KEY: "", MAP_ID: "" };
const $ = (id) => document.getElementById(id);

// Current selection; the overlay URL is derived from it.
// opacityPinned: opacity= was in the URL or the user moved the opacity slider, so layer switches
// keep the opacity instead of resetting it to the new layer's alpha.
const state = {
  layers: [],
  layer: null,
  run: "latest",
  fhrIndex: 0,
  level: null,
  opacity: DEFAULT_OPACITY,
  opacityPinned: false,
};
// Latest run per source ("gfs", "dafs"), fetched once per page load.
const runs = new Map();
// Map adapter set by startLeaflet / startGoogle: { refresh(), setOpacity(o), setAttribution(html) }.
let overlay = null;
// AWC overlay controller (initOverlays), created once the map is ready.
let overlays = null;

function showMessage(text) {
  const el = $("message");
  el.textContent = text;
  el.hidden = !text;
}

// Google's dynamic library import bootstrap
// (https://developers.google.com/maps/documentation/javascript/load-maps-js-api).
function installMapsLoader(params) {
  ((g) => {
    var h, a, k, p = "The Google Maps JavaScript API", c = "google", l = "importLibrary", q = "__ib__",
      m = document, b = window;
    b = b[c] || (b[c] = {});
    var d = b.maps || (b.maps = {}), r = new Set(), e = new URLSearchParams(),
      u = () => h || (h = new Promise(async (f, n) => {
        await (a = m.createElement("script"));
        e.set("libraries", [...r] + "");
        for (k in g) e.set(k.replace(/[A-Z]/g, (t) => "_" + t[0].toLowerCase()), g[k]);
        e.set("callback", c + ".maps." + q);
        a.src = `https://maps.${c}apis.com/maps/api/js?` + e;
        d[q] = f;
        a.onerror = () => (h = n(Error(p + " could not load.")));
        a.nonce = m.querySelector("script[nonce]")?.nonce || "";
        m.head.append(a);
      }));
    d[l] ? console.warn(p + " only loads once. Ignoring:", g) : (d[l] = (f, ...n) => r.add(f) && u().then(() => d[l](f, ...n)));
  })(params);
}

async function fetchJSON(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`${url}: HTTP ${r.status}`);
  return r.json();
}

// ---------- state helpers ----------

function currentFhr() {
  return state.layer ? state.layer.fhrs[state.fhrIndex] : 0;
}

function tilePath() {
  const level = state.level ? `?level=${encodeURIComponent(state.level)}` : "";
  return { prefix: `/tiles/${state.layer.name}/${state.run}/${currentFhr()}`, query: level };
}

// Initial view: CONUS for the regional DAFS layers, the world otherwise.
function initialView(layer) {
  return layer?.source === "dafs" ? { lat: 39, lng: -97, zoom: 4 } : { lat: 30, lng: 0, zoom: 2 };
}

function attributionFor(layer) {
  return SOURCE_ATTRIBUTION[layer?.source] ?? DEFAULT_ATTRIBUTION;
}

function syncUrl() {
  if (!state.layer) return;
  const p = new URLSearchParams(location.search);
  p.set("layer", state.layer.name);
  p.set("fhr", String(currentFhr()));
  if (state.level) p.set("level", state.level);
  else p.delete("level");
  if (state.opacityPinned) p.set("opacity", String(Math.round(state.opacity * 100)));
  else p.delete("opacity");
  overlays?.urlParams(p);
  history.replaceState(null, "", `${location.pathname}?${p}`);
}

function updateLabels() {
  const fhr = currentFhr();
  const text = formatRunValid(state.run, fhr);
  $("fhr-label").textContent = `f${pad3(fhr)}`;
  $("valid-time").textContent = text;
  $("fhr").value = String(state.fhrIndex);
  $("fhr").setAttribute("aria-valuetext", `f${pad3(fhr)}, ${text}`);
}

// A short note under the valid time after a layer switch moved it (e.g. GFS is 3-hourly).
function setValidNote(text) {
  const el = $("valid-note");
  el.textContent = text ?? "";
  el.hidden = !text;
}

// Apply the selection to the map (tile URL) and the address bar.
function selectionChanged() {
  updateLabels();
  syncUrl();
  overlay?.refresh();
}

// Pending forecast-hour change from the slider or the arrow keys (see SLIDER_COMMIT_MS).
const fhrCommit = debounce(selectionChanged, SLIDER_COMMIT_MS);

function previewFhr(index) {
  state.fhrIndex = index;
  setValidNote(null);
  updateLabels(); // labels follow immediately; tiles follow on commit
}

function stepFhr(delta) {
  if (!state.layer) return;
  const next = Math.min(state.layer.fhrs.length - 1, Math.max(0, state.fhrIndex + delta));
  if (next !== state.fhrIndex) {
    previewFhr(next);
    fhrCommit.schedule(); // holding an arrow key loads only the hour where it stops
  }
}

function setOpacity(o) {
  state.opacity = o;
  const pct = String(Math.round(o * 100));
  $("opacity").value = pct;
  $("opacity-label").textContent = `${pct}%`;
  overlay?.setOpacity(o);
}

// ---------- collapsible panel ----------

function setupPanel() {
  const panel = $("panel");
  const button = $("panel-toggle");
  const apply = (collapsed) => {
    panel.classList.toggle("collapsed", collapsed);
    $("panel-body").hidden = collapsed;
    button.setAttribute("aria-expanded", String(!collapsed));
    button.title = collapsed ? "Show the controls" : "Hide the controls";
    button.querySelector(".text").textContent = collapsed ? "Controls" : "Hide";
  };
  let stored = null;
  try {
    stored = localStorage.getItem(PANEL_STORAGE_KEY);
  } catch {
    // storage blocked (privacy mode): fall back to the URL / screen width
  }
  const params = new URLSearchParams(location.search);
  apply(panelCollapsed({ param: params.get("panel"), stored, width: window.innerWidth }));
  button.addEventListener("click", () => {
    const collapsed = !panel.classList.contains("collapsed");
    apply(collapsed);
    try {
      localStorage.setItem(PANEL_STORAGE_KEY, collapsed ? "0" : "1");
    } catch {
      // not persisted; the URL parameter still records it
    }
    const p = new URLSearchParams(location.search);
    p.set("panel", collapsed ? "0" : "1");
    history.replaceState(null, "", `${location.pathname}?${p}`);
  });
}

// ---------- legend ----------

function formatValue(v) {
  return Number.isInteger(v) ? String(v) : v.toFixed(2).replace(/0+$/, "").replace(/\.$/, "");
}

async function renderLegend(layer) {
  const box = $("legend");
  try {
    const lg = await fetchJSON(`/api/layers/${encodeURIComponent(layer.name)}/legend`);
    $("legend-title").textContent = `${lg.title} (${lg.units})`;
    const bar = $("legend-bar");
    const ticks = $("legend-ticks");
    ticks.replaceChildren();
    ticks.classList.toggle("two-line", lg.stops.some((s) => s.label));
    if (lg.type === "bins") {
      // one swatch per bin, labelled with its lower edge
      bar.style.background = "none";
      bar.replaceChildren(
        ...lg.stops.map((s) => {
          const sw = document.createElement("span");
          sw.className = "swatch";
          sw.style.background = s.color;
          return sw;
        }),
      );
      lg.stops.forEach((s, i) => {
        const t = document.createElement("span");
        t.textContent = s.label ? `${s.label}\n≥${formatValue(s.value)}` : `≥${formatValue(s.value)}`;
        t.style.left = `${(((i + 0.5) / lg.stops.length) * 100).toFixed(1)}%`; // swatch centre
        ticks.append(t);
      });
    } else {
      bar.replaceChildren();
      const n = lg.stops.length - 1;
      bar.style.background = `linear-gradient(to right, ${lg.stops
        .map((s, i) => `${s.color} ${((i / n) * 100).toFixed(1)}%`)
        .join(", ")})`;
      // label every other stop (and the last) to keep the ticks readable
      lg.stops.forEach((s, i) => {
        if (i % 2 && i !== n) return;
        const t = document.createElement("span");
        t.textContent = formatValue(s.value);
        t.style.left = `${((i / n) * 100).toFixed(1)}%`;
        if (i === 0) t.classList.add("first");
        if (i === n) t.classList.add("last");
        ticks.append(t);
      });
    }
    box.hidden = false;
  } catch (err) {
    console.error(err);
    box.hidden = true;
  }
}

// ---------- controls ----------

// Wire the controls once; the handlers read the current state.layer.
function setupControls() {
  const layerSel = $("layer");
  layerSel.replaceChildren(
    ...state.layers.map((l) => {
      const o = document.createElement("option");
      o.value = l.name;
      o.textContent = l.title;
      return o;
    }),
  );
  layerSel.addEventListener("change", () => {
    const next = state.layers.find((l) => l.name === layerSel.value);
    if (!next) return;
    fhrCommit.cancel(); // the switch below applies the current hour anyway
    // keep the valid time (run + fhr), not the forecast hour: runs and steps differ per source
    applyLayer(next, {
      fhr: currentFhr(),
      validMs: validMs(state.run, currentFhr()),
      level: state.level, // null when coming from a layer without levels -> the new default
      switching: true,
    }).catch(console.error);
  });

  const fhr = $("fhr");
  fhr.addEventListener("input", () => {
    previewFhr(Number(fhr.value));
    fhrCommit.schedule();
  });
  // release (mouse/touch) or a keyboard step: apply now instead of waiting for the pause
  fhr.addEventListener("change", () => fhrCommit.flush());

  const sel = $("level");
  sel.addEventListener("change", () => {
    state.level = sel.value;
    selectionChanged();
    overlays?.levelChanged();
  });

  const op = $("opacity");
  setOpacity(state.opacity);
  op.addEventListener("input", () => {
    state.opacityPinned = true; // the user's choice survives layer switches
    setOpacity(Number(op.value) / 100);
  });
  op.addEventListener("change", syncUrl);

  // Left/right arrows (or PageDown/PageUp) step the forecast hour unless a form control has
  // focus, where the browser's own key handling applies.
  document.addEventListener("keydown", (ev) => {
    if (ev.target instanceof HTMLInputElement || ev.target instanceof HTMLSelectElement) return;
    if (ev.altKey || ev.ctrlKey || ev.metaKey) return;
    if (ev.key === "ArrowRight" || ev.key === "PageUp") {
      stepFhr(1);
      ev.preventDefault();
    } else if (ev.key === "ArrowLeft" || ev.key === "PageDown") {
      stepFhr(-1);
      ev.preventDefault();
    }
  });
}

async function latestRun(source) {
  if (!runs.has(source)) {
    try {
      runs.set(source, (await fetchJSON(`/api/runs/latest?source=${encodeURIComponent(source)}`)).run);
    } catch (err) {
      console.error(err);
      runs.set(source, null);
    }
  }
  return runs.get(source);
}

let switchToken = 0;

// Switch to a layer.
//   want.validMs  keep this valid time: the fhr of the new layer's run nearest to it (layer switch)
//   want.fhr      otherwise (or when a run id is unknown) the nearest available forecast hour
//   want.level    kept when the new layer offers it, else the layer's default_level
//   want.switching  a user layer switch: reset the opacity to the layer's alpha unless pinned
async function applyLayer(layer, want = {}) {
  const token = ++switchToken;
  $("layer").value = layer.name;
  const run = await latestRun(layer.source);
  if (token !== switchToken) return; // a newer switch started while the run was loading
  state.layer = layer;
  state.run = run ?? "latest"; // explicit run id: all tiles of a session come from one run

  // level selector from layer.levels
  const levelRow = $("level-row");
  state.level = null;
  if (layer.levels?.length) {
    const lv = (want.level || "").toUpperCase();
    // keep the level if offered; from a layer without levels (lv empty) or an unknown level,
    // use the layer's own default (FL340 for GTG, FL100 for IFI)
    state.level = layer.levels.includes(lv) ? lv : (layer.default_level ?? layer.levels[0]);
    const sel = $("level");
    sel.replaceChildren(
      ...layer.levels.map((v) => {
        const o = document.createElement("option");
        o.value = o.textContent = v;
        return o;
      }),
    );
    sel.value = state.level;
    levelRow.hidden = false;
  } else {
    levelRow.hidden = true;
  }

  // forecast-hour slider over layer.fhrs
  let index = want.validMs != null ? fhrIndexForValid(layer.fhrs, state.run, want.validMs) : null;
  if (index === null) {
    const wantFhr = want.fhr ?? layer.fhrs[0];
    index = layer.fhrs.includes(wantFhr) ? layer.fhrs.indexOf(wantFhr) : nearestIndex(layer.fhrs, wantFhr);
  }
  state.fhrIndex = index;
  const fhr = $("fhr");
  fhr.max = String(layer.fhrs.length - 1);
  fhr.disabled = layer.fhrs.length < 2;
  const newValid = validMs(state.run, currentFhr());
  setValidNote(
    want.validMs != null && newValid !== null && newValid !== want.validMs
      ? `Nearest to the previous valid time, ${formatValidMs(want.validMs)}`
      : null,
  );

  if (want.switching && !state.opacityPinned) setOpacity(layer.alpha ?? DEFAULT_OPACITY);

  $("layer-title").textContent = `${layer.title} (${layer.units})`;
  $("run-info").textContent = run
    ? `Source: ${layer.source.toUpperCase()}, latest run ${formatRun(run)}`
    : "run info unavailable";

  updateLabels();
  renderLegend(layer);
  overlay?.setAttribution(attributionFor(layer));
  overlay?.refresh();
  overlays?.levelChanged(); // may enable/disable the FL filter, which syncUrl reads
  syncUrl();
}

// Resolve layer / level / fhr from /api/layers, /api/runs/latest and the URL parameters.
async function initState() {
  const params = new URLSearchParams(location.search);
  state.layers = await fetchJSON("/api/layers");
  if (!state.layers.length) throw new Error("the server lists no layers");
  const wanted = params.get("layer");
  let layer = state.layers.find((l) => l.name === wanted);
  if (wanted && !layer) showMessage(`Unknown layer "${wanted}"; showing ${state.layers[0].name}.`);
  layer ??= state.layers[0];
  const urlOpacity = parseOpacity(params.get("opacity"));
  state.opacityPinned = urlOpacity !== null;
  state.opacity = urlOpacity ?? layer.alpha ?? DEFAULT_OPACITY;
  setupControls();

  const wantFhr = params.has("fhr") ? Number(params.get("fhr")) : undefined;
  if (wantFhr !== undefined && !layer.fhrs.includes(wantFhr)) {
    const near = layer.fhrs[nearestIndex(layer.fhrs, wantFhr)];
    showMessage(`f${pad3(wantFhr)} is not available for ${layer.name}; showing f${pad3(near)}.`);
  }
  await applyLayer(layer, { fhr: wantFhr, level: params.get("level") });
}

// ---------- map providers ----------

// Free mode: Leaflet + OpenStreetMap basemap, no key or billing account needed.
// Pinned version with Subresource Integrity hashes (checked against unpkg 2026-12-09).
const LEAFLET = {
  css: "https://unpkg.com/leaflet@1.9.4/dist/leaflet.css",
  cssSri: "sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=",
  js: "https://unpkg.com/leaflet@1.9.4/dist/leaflet.js",
  jsSri: "sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo=",
};

function loadLeaflet() {
  return new Promise((resolve, reject) => {
    const css = document.createElement("link");
    Object.assign(css, { rel: "stylesheet", href: LEAFLET.css, integrity: LEAFLET.cssSri, crossOrigin: "" });
    document.head.append(css);
    const js = document.createElement("script");
    Object.assign(js, { src: LEAFLET.js, integrity: LEAFLET.jsSri, crossOrigin: "" });
    js.onload = () => resolve(window.L);
    js.onerror = () => reject(new Error("Leaflet could not load."));
    document.head.append(js);
  });
}

async function startLeaflet() {
  const L = await loadLeaflet();
  // keyboard: false -> the arrow keys step the forecast hour instead of panning the map.
  const view = initialView(state.layer);
  const map = L.map("map", { center: [view.lat, view.lng], zoom: view.zoom, worldCopyJump: true, keyboard: false });
  L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
    maxZoom: 12,
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
  }).addTo(map);
  const url = () => {
    const { prefix, query } = tilePath();
    return `${prefix}/{z}/{x}/{y}.png${query}`;
  };
  const layer = L.tileLayer(url(), {
    maxNativeZoom: MAX_ZOOM, // the server renders up to z7; Leaflet upscales beyond that
    maxZoom: 12,
    opacity: state.opacity,
  }).addTo(map);
  // The weather attribution follows the selected layer's source (GFS or DAFS).
  let attribution = attributionFor(state.layer);
  map.attributionControl.addAttribution(attribution);
  // AWC overlays: one L.geoJSON layer per overlay id; PIREP symbols above the advisory polygons.
  const geo = new Map();
  const pirepMarker = (p, latlng) => {
    const icon = pirepIcon(p);
    if (!icon) {
      return L.circleMarker(latlng, {
        pane: "markerPane",
        radius: 3,
        color: "#424242",
        weight: 1,
        fillColor: "#9e9e9e",
        fillOpacity: 0.9,
      });
    }
    return L.marker(latlng, {
      icon: L.icon({ iconUrl: icon, iconSize: [ICON, ICON], iconAnchor: [ICON / 2, ICON / 2], popupAnchor: [0, -ICON / 2] }),
      zIndexOffset: pirepRank(p) * 1000, // severe on top
      keyboard: false,
    });
  };
  const setFeatures = (id, fc) => {
    geo.get(id)?.remove();
    const lyr = L.geoJSON(fc, {
      attribution: AWC_ATTRIBUTION,
      style: (f) => advisoryStyle(f.properties, /LineString/.test(f.geometry.type)),
      pointToLayer: (f, latlng) => pirepMarker(f.properties, latlng),
      onEachFeature: (f, l) => l.bindPopup(() => featureDetails(f.properties), { maxWidth: 360 }),
    }).addTo(map);
    if (id !== "pireps") lyr.bringToBack(); // polygons below PIREP dots
    geo.set(id, lyr);
  };
  const clearFeatures = (id) => {
    geo.get(id)?.remove();
    geo.delete(id);
  };
  overlay = {
    setFeatures,
    clearFeatures,
    refresh: () => layer.setUrl(url()),
    setOpacity: (o) => layer.setOpacity(o),
    setAttribution: (html) => {
      if (html === attribution) return;
      map.attributionControl.removeAttribution(attribution);
      map.attributionControl.addAttribution(html);
      attribution = html;
    },
  };
}

// Google mode. ImageMapType cannot scale a parent tile, so the overlay is limited to
// z0-z7 (maxZoom) and is hidden above z7; a notice says so. See README "Google Maps".
async function startGoogle() {
  installMapsLoader({ key: config.MAPS_API_KEY, v: "weekly" });
  const { Map, ImageMapType, InfoWindow, Data } = await google.maps.importLibrary("maps");
  const view = initialView(state.layer);
  const mapOptions = {
    center: { lat: view.lat, lng: view.lng },
    zoom: view.zoom,
    mapTypeId: "terrain",
    streetViewControl: false,
    keyboardShortcuts: false, // the arrow keys step the forecast hour
  };
  if (config.MAP_ID) mapOptions.mapId = config.MAP_ID;
  const map = new Map($("map"), mapOptions);

  // NOAA attribution as a custom control (Google draws its own basemap attribution).
  const attribution = document.createElement("div");
  attribution.className = "gm-attribution";
  attribution.innerHTML = attributionFor(state.layer);
  map.controls[google.maps.ControlPosition.BOTTOM_RIGHT].push(attribution);

  const makeOverlay = () =>
    new ImageMapType({
      getTileUrl: (coord, zoom) => {
        const n = 1 << zoom;
        if (zoom > MAX_ZOOM || coord.y < 0 || coord.y >= n) return null;
        const x = ((coord.x % n) + n) % n; // wrap around the antimeridian
        const { prefix, query } = tilePath();
        return `${prefix}/${zoom}/${x}/${coord.y}.png${query}`;
      },
      tileSize: new google.maps.Size(256, 256),
      maxZoom: MAX_ZOOM,
      minZoom: 0,
      opacity: state.opacity,
      name: state.layer.name,
    });
  let current = makeOverlay();
  map.overlayMapTypes.push(current);

  // AWC overlays: one google.maps.Data layer per overlay id, details in a shared InfoWindow.
  // (UNVERIFIED: no Maps key was available during development.)
  const info = new InfoWindow();
  const datas = new Map();
  const googleStyle = (f) => {
    const p = {};
    f.forEachProperty((v, k) => (p[k] = v));
    const type = f.getGeometry()?.getType() ?? "";
    if (type === "Point") {
      const icon = pirepIcon(p);
      return icon
        ? {
            icon: {
                url: icon,
                scaledSize: new google.maps.Size(ICON, ICON),
                anchor: new google.maps.Point(ICON / 2, ICON / 2),
              },
            zIndex: 10 + pirepRank(p),
          }
        : {
            icon: {
              path: google.maps.SymbolPath.CIRCLE,
              scale: 3,
              fillColor: "#9e9e9e",
              fillOpacity: 0.9,
              strokeColor: "#424242",
              strokeWeight: 1,
            },
            zIndex: 5,
          };
    }
    const s = advisoryStyle(p, /LineString/.test(type));
    return {
      strokeColor: s.color,
      strokeWeight: s.weight,
      strokeOpacity: s.opacity,
      fillColor: s.fillColor,
      fillOpacity: s.fillOpacity,
      zIndex: 1,
    };
  };
  const setFeatures = (id, fc) => {
    datas.get(id)?.setMap(null);
    const d = new Data({ map });
    d.addGeoJson(fc);
    d.setStyle(googleStyle);
    d.addListener("click", (e) => {
      const p = {};
      e.feature.forEachProperty((v, k) => (p[k] = v));
      info.setContent(featureDetails(p));
      info.setPosition(e.latLng);
      info.open({ map });
    });
    datas.set(id, d);
    attribution.innerHTML = `${weatherAttribution} | ${AWC_ATTRIBUTION}`;
  };
  const clearFeatures = (id) => {
    datas.get(id)?.setMap(null);
    datas.delete(id);
    if (!datas.size) attribution.innerHTML = weatherAttribution;
  };
  let weatherAttribution = attributionFor(state.layer);

  overlay = {
    setFeatures,
    clearFeatures,
    // ImageMapType caches tiles per instance, so a new selection needs a new instance.
    refresh: () => {
      current = makeOverlay();
      map.overlayMapTypes.setAt(0, current);
    },
    setOpacity: (o) => current.setOpacity(o),
    setAttribution: (html) => {
      weatherAttribution = html;
      attribution.innerHTML = datas.size ? `${html} | ${AWC_ATTRIBUTION}` : html;
    },
  };

  const zoomNotice = () =>
    showMessage(map.getZoom() > MAX_ZOOM ? `The weather overlay is available up to zoom ${MAX_ZOOM}; zoom out to see it.` : "");
  map.addListener("zoom_changed", zoomNotice);
}

async function main() {
  // MAP_PROVIDER: "google" or "leaflet"; default is Google when a key is set, otherwise free Leaflet.
  const provider = config.MAP_PROVIDER || (config.MAPS_API_KEY ? "google" : "leaflet");
  if (provider !== "leaflet" && !config.MAPS_API_KEY) {
    showMessage('MAP_PROVIDER is "google" but no MAPS_API_KEY is set in web/config.local.js.');
    return;
  }
  setupPanel(); // before anything async, so a collapsed panel never flashes open
  await initState();
  if (provider === "leaflet") await startLeaflet();
  else await startGoogle();
  overlays = initOverlays({
    adapter: overlay,
    getLevel: () => state.level,
    params: new URLSearchParams(location.search),
    onChange: syncUrl,
  });
  syncUrl(); // the FL filter state is known now (flfilter= only while it applies)
}

main().catch((err) => {
  console.error(err);
  showMessage(`Failed to start the map: ${err.message}`);
});
