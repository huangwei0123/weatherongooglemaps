// wogm front-end: one GFS tile overlay on a Leaflet/OSM map (default) or Google Maps (optional).

const LAYER = "t2m";
const RUN = "latest";
const FHR = 0;
const MAX_ZOOM = 7;
const DEFAULT_OPACITY = 0.6;

const config = window.WOGM_CONFIG ?? { MAPS_API_KEY: "", MAP_ID: "" };

function showMessage(text) {
  const el = document.getElementById("message");
  el.textContent = text;
  el.hidden = false;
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

function tileUrl(coord, zoom) {
  const n = 1 << zoom;
  if (coord.y < 0 || coord.y >= n) return null;
  const x = ((coord.x % n) + n) % n; // wrap around the antimeridian
  return `/tiles/${LAYER}/${RUN}/${FHR}/${zoom}/${x}/${coord.y}.png`;
}

function formatRun(run) {
  // "2026120918" -> "2026-12-09 18Z"
  return `${run.slice(0, 4)}-${run.slice(4, 6)}-${run.slice(6, 8)} ${run.slice(8, 10)}Z`;
}

async function updatePanel() {
  try {
    const [layers, latest] = await Promise.all([fetchJSON("/api/layers"), fetchJSON("/api/runs/latest")]);
    const layer = layers.find((l) => l.name === LAYER);
    if (layer) {
      document.getElementById("layer-title").textContent = `${layer.title} (${layer.units})`;
    }
    document.getElementById("run-info").textContent = `GFS 0.25° run ${formatRun(latest.run)} f${String(FHR).padStart(3, "0")}`;
    return layer;
  } catch (err) {
    document.getElementById("run-info").textContent = "run info unavailable";
    console.error(err);
    return null;
  }
}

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

async function startLeaflet(layerPromise) {
  const L = await loadLeaflet();
  const map = L.map("map", { center: [30, 0], zoom: 2, worldCopyJump: true });
  L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
    maxZoom: 12,
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
  }).addTo(map);
  const layer = await layerPromise;
  L.tileLayer(`/tiles/${LAYER}/${RUN}/${FHR}/{z}/{x}/{y}.png`, {
    maxNativeZoom: MAX_ZOOM, // the server renders up to z7; Leaflet upscales beyond that
    maxZoom: 12,
    opacity: layer?.alpha ?? DEFAULT_OPACITY,
    attribution: 'Weather: <a href="https://www.nco.ncep.noaa.gov/pmb/products/gfs/">NOAA GFS</a>',
  }).addTo(map);
}

async function main() {
  const layerPromise = updatePanel();

  // MAP_PROVIDER: "google" or "leaflet"; default is Google when a key is set, otherwise free Leaflet.
  const provider = config.MAP_PROVIDER || (config.MAPS_API_KEY ? "google" : "leaflet");
  if (provider === "leaflet") {
    return startLeaflet(layerPromise);
  }
  if (!config.MAPS_API_KEY) {
    showMessage("MAP_PROVIDER is \"google\" but no MAPS_API_KEY is set in web/config.local.js.");
    return;
  }
  installMapsLoader({ key: config.MAPS_API_KEY, v: "weekly" });

  const { Map, ImageMapType } = await google.maps.importLibrary("maps");
  const mapOptions = {
    center: { lat: 30, lng: 0 },
    zoom: 2,
    mapTypeId: "terrain",
    streetViewControl: false,
  };
  if (config.MAP_ID) mapOptions.mapId = config.MAP_ID;
  const map = new Map(document.getElementById("map"), mapOptions);

  const layer = await layerPromise;
  const overlay = new ImageMapType({
    getTileUrl: tileUrl,
    tileSize: new google.maps.Size(256, 256),
    maxZoom: MAX_ZOOM,
    minZoom: 0,
    opacity: layer?.alpha ?? DEFAULT_OPACITY,
    name: LAYER,
  });
  map.overlayMapTypes.push(overlay);
}

main().catch((err) => {
  console.error(err);
  showMessage(`Failed to start the map: ${err.message}`);
});
