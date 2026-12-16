// Shared helpers for the embedding examples (maplibre.html, openlayers.html, leaflet.html).
// No DOM access, so tests/web/examples.test.mjs can run them under Node.
//
// The pages read the wogm API base from ?api=… (default: the page's own origin), plus optional
// ?layer=gtg_edr&level=FL340&fhr=1. Cross-origin use needs the API started with
// WOGM_CORS_ORIGINS=<this page's origin> (CORS is off by default).

export const DEFAULTS = { layer: "gtg_edr", level: "FL340", fhr: 1 };
export const FALLBACK_API = "http://127.0.0.1:8000";
export const OSM = {
  tiles: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
  // OSM's tile policy allows light development use only; use your own basemap in production.
  attribution: "© OpenStreetMap contributors",
};
export const NOT_OPERATIONAL = "Not for operational use.";

/** API base URL ("http://host:port[/prefix]", no trailing slash) from ?api= or the page origin. */
export function apiBase(search, pageOrigin) {
  const raw = new URLSearchParams(search).get("api");
  const candidate = raw ?? (/^https?:\/\//.test(pageOrigin ?? "") ? pageOrigin : FALLBACK_API);
  let u;
  try {
    u = new URL(candidate);
  } catch {
    throw new Error(`?api= is not a URL: ${candidate}`);
  }
  if (u.protocol !== "http:" && u.protocol !== "https:") throw new Error("?api= must be http(s)");
  if (u.username || u.password) throw new Error("?api= must not contain user info");
  return u.origin + u.pathname.replace(/\/+$/, "");
}

/** Validated layer / level / fhr from the query string (defaults for missing or bad values). */
export function mapParams(search) {
  const q = new URLSearchParams(search);
  const layer = /^[a-z0-9_]{1,40}$/.test(q.get("layer") ?? "") ? q.get("layer") : DEFAULTS.layer;
  const levelRaw = (q.get("level") ?? "").toUpperCase();
  const level = /^FL\d{3}$/.test(levelRaw) ? levelRaw : layer === DEFAULTS.layer ? DEFAULTS.level : null;
  const fhrRaw = q.get("fhr") ?? "";
  const fhr = /^\d{1,2}$/.test(fhrRaw) ? Number(fhrRaw) : DEFAULTS.fhr;
  return { layer, level, fhr };
}

export function tileJsonUrl(api, { layer, level, fhr }) {
  const q = new URLSearchParams({ fhr: String(fhr) });
  if (level) q.set("level", level);
  return `${api}/tilejson/${encodeURIComponent(layer)}.json?${q}`;
}

/** XYZ template for the latest run (used when the TileJSON cannot be read). */
export function latestTemplate(api, { layer, level, fhr }) {
  const query = level ? `?level=${encodeURIComponent(level)}` : "";
  return `${api}/tiles/${encodeURIComponent(layer)}/latest/${fhr}/{z}/{x}/{y}.png${query}`;
}

export function sigmetUrl(api) {
  return `${api}/api/advisories?type=sigmet`;
}

/** True for an absolute http(s) URL template. */
export function isHttpUrl(s) {
  if (typeof s !== "string") return false;
  try {
    const u = new URL(s.replaceAll("{", "").replaceAll("}", ""));
    return u.protocol === "http:" || u.protocol === "https:";
  } catch {
    return false;
  }
}

/** Escape text for libraries that render attributions as HTML (MapLibre, Leaflet, OpenLayers). */
export function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

export function isHexColor(s) {
  return typeof s === "string" && /^#[0-9a-fA-F]{6}$/.test(s);
}

function isBounds(b) {
  return (
    Array.isArray(b) &&
    b.length === 4 &&
    b.every((v) => Number.isFinite(v)) &&
    b[0] >= -180 &&
    b[2] <= 180 &&
    b[1] >= -90 &&
    b[3] <= 90 &&
    b[0] <= b[2] &&
    b[1] <= b[3]
  );
}

/**
 * Tile source for a wogm layer. Reads the TileJSON (needs CORS when cross-origin); on failure
 * falls back to the "latest" template, which plain <img> tiles (Leaflet, OpenLayers) can still
 * load without CORS, while WebGL (MapLibre) cannot.
 */
export async function loadTileSource(api, params, fetchFn = fetch) {
  const url = tileJsonUrl(api, params);
  try {
    const r = await fetchFn(url);
    if (!r.ok) throw new Error(`HTTP ${r.status}`);
    const tj = await r.json();
    if (tj.tilejson !== "3.0.0" || !Array.isArray(tj.tiles) || !tj.tiles.every(isHttpUrl) || !tj.tiles.length) {
      throw new Error("not a TileJSON 3.0.0 document with http(s) tile URLs");
    }
    return {
      viaTileJson: true,
      tiles: tj.tiles,
      minzoom: Number.isInteger(tj.minzoom) ? tj.minzoom : 0,
      maxzoom: Number.isInteger(tj.maxzoom) ? tj.maxzoom : 7,
      bounds: isBounds(tj.bounds) ? tj.bounds : null,
      attribution: String(tj.attribution ?? `NOAA via wogm. ${NOT_OPERATIONAL}`),
      run: /^\d{10}$/.test(tj["wogm:run"] ?? "") ? tj["wogm:run"] : null,
      valid: typeof tj["wogm:valid"] === "string" ? tj["wogm:valid"] : null,
      legendUrl: isHttpUrl(tj["wogm:legend"]) ? tj["wogm:legend"] : null,
      name: String(tj.name ?? params.layer),
      error: null,
    };
  } catch (err) {
    return {
      viaTileJson: false,
      tiles: [latestTemplate(api, params)],
      minzoom: 0,
      maxzoom: 7,
      bounds: null,
      attribution: `NOAA via wogm. ${NOT_OPERATIONAL}`,
      run: null,
      valid: null,
      legendUrl: null,
      name: params.layer,
      error: `TileJSON not readable (${err.message || err}); CORS off for this origin? Using the latest-run template.`,
    };
  }
}

/** Polygon SIGMETs as a GeoJSON FeatureCollection, or {error} (needs CORS when cross-origin). */
export async function loadSigmets(api, fetchFn = fetch) {
  try {
    const r = await fetchFn(sigmetUrl(api));
    if (!r.ok) throw new Error(`HTTP ${r.status}`);
    const fc = await r.json();
    if (fc?.type !== "FeatureCollection" || !Array.isArray(fc.features)) throw new Error("not GeoJSON");
    const features = fc.features.filter((f) => /Polygon$/.test(f?.geometry?.type ?? ""));
    return { fc: { type: "FeatureCollection", features }, error: null };
  } catch (err) {
    return { fc: { type: "FeatureCollection", features: [] }, error: `SIGMETs not readable (${err.message || err})` };
  }
}

/** Legend stops [{color, label}] from /api/layers/<name>/legend (colours validated). */
export async function loadLegend(url, fetchFn = fetch) {
  if (!url) return [];
  try {
    const r = await fetchFn(url);
    if (!r.ok) return [];
    const body = await r.json();
    return (body.stops ?? [])
      .filter((s) => isHexColor(s.color))
      .map((s) => ({ color: s.color, label: String(s.label ?? s.value) }));
  } catch {
    return [];
  }
}

/** One status line (plain text) describing what loaded. */
export function statusText(src, sig) {
  const parts = [];
  parts.push(src.viaTileJson ? `${src.name}: run ${src.run ?? "?"}, valid ${src.valid ?? "?"}` : src.error);
  parts.push(sig.error ?? `${sig.fc.features.length} SIGMET polygon(s)`);
  parts.push(NOT_OPERATIONAL);
  return parts.join(" · ");
}
