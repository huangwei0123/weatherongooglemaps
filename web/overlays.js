// AWC overlays: PIREPs (points with self-made SVG symbols), US SIGMET, international SIGMET and
// G-AIRMET (polygons / lines). Data come from this server's /api/pireps and /api/advisories, which
// cache the AWC Data API for 5 minutes (closed PIREP time windows, ended > 10 min ago, for 1 hour).
// Map-library independent: the map adapter supplies setFeatures(id, featureCollection) and
// clearFeatures(id).

export const AWC_ATTRIBUTION = 'Reports: <a href="https://aviationweather.gov/">NOAA/NWS AWC</a>';
const REFRESH_MS = 5 * 60 * 1000; // matches the server-side cache TTL
// PIREP symbols. Each stroke colour equals the bin colour of the same category in the tile legend
// (turbulence: gtg_edr light/moderate/severe/extreme; icing: ifi_sev trace/light/moderate/severe),
// checked by tests/test_web_assets.py. Paths are literal so that test can find every icon.
export const PIREP_ICONS = {
  turb: {
    light: "/img/pirep-turb-light.svg",
    moderate: "/img/pirep-turb-moderate.svg",
    severe: "/img/pirep-turb-severe.svg",
    extreme: "/img/pirep-turb-extreme.svg",
  },
  ice: {
    trace: "/img/pirep-ice-trace.svg",
    light: "/img/pirep-ice-light.svg",
    moderate: "/img/pirep-ice-moderate.svg",
    severe: "/img/pirep-ice-severe.svg",
  },
};
export const PIREP_ICON_SIZE = 16; // px
const RANK = { none: 0, trace: 1, light: 2, moderate: 3, severe: 4, extreme: 5 };

export const OVERLAYS = [
  { id: "pireps", label: "PIREPs" },
  { id: "sigmet", label: "SIGMET" },
  { id: "isigmet", label: "Intl SIGMET" },
  { id: "gairmet", label: "G-AIRMET" },
];

// Colour per hazard (SIGMET, international SIGMET, G-AIRMET hazard codes).
const HAZARD_COLORS = {
  TURB: "#e65100",
  "TURB-HI": "#e65100",
  "TURB-LO": "#8d6e63",
  LLWS: "#00838f",
  ICE: "#1565c0",
  FZLVL: "#0097a7",
  M_FZLVL: "#0097a7",
  TS: "#c62828",
  CONVECTIVE: "#c62828",
  TC: "#4a148c",
  VA: "#6a1b9a",
  ASH: "#6a1b9a",
  MTW: "#ad1457",
  IFR: "#7b1fa2",
  MT_OBSC: "#d81b60",
  "MTN OBSCN": "#d81b60",
  SFC_WND: "#5d4037",
};
const DEFAULT_HAZARD_COLOR = "#424242";

export function hazardColor(hazard) {
  return HAZARD_COLORS[String(hazard ?? "").toUpperCase()] ?? DEFAULT_HAZARD_COLOR;
}

// Style for advisory polygons/lines: SIGMETs solid and thicker, G-AIRMETs dashed.
export function advisoryStyle(p, isLine = false) {
  const color = hazardColor(p.hazard);
  const gairmet = p.kind === "gairmet";
  if (/FZLVL/.test(p.hazard ?? "")) {
    // freezing-level contours: thin and faint, so they do not hide the hazard areas
    return { color, weight: 1, opacity: 0.5, dashArray: "2 4", fillColor: color, fillOpacity: 0 };
  }
  return {
    color,
    weight: gairmet ? 1.5 : 2.5,
    opacity: 0.9,
    dashArray: gairmet ? "6 4" : null,
    fillColor: color,
    fillOpacity: isLine ? 0 : gairmet ? 0.06 : 0.12,
  };
}

// Display category of a PIREP symbol. The server folds EXTM into "severe" and TRC icing into
// "light" (4-step categories); the legends have one more step, so the raw intensity refines them:
// turbulence EXTM (or SEV-EXTM, ranges take the upper bound) -> extreme, icing TRC -> trace.
export function pirepSeverity(p) {
  const raw = (s) => String(s ?? "").trim().toUpperCase();
  if (p.hazard === "turb" && /(^|-)EXTM$/.test(raw(p.turb_intensity))) return "extreme";
  if (p.hazard === "ice" && raw(p.ice_intensity) === "TRC") return "trace";
  return p.severity;
}

// "/img/pirep-turb-moderate.svg", or null for reports without turbulence/icing (drawn as a grey dot).
export function pirepIcon(p) {
  return PIREP_ICONS[p.hazard]?.[pirepSeverity(p)] ?? null;
}

export function pirepRank(p) {
  return RANK[pirepSeverity(p)] ?? 0;
}

// ---------- popups (DOM nodes, text only: report text comes from an external source) ----------

function el(tag, text, cls) {
  const e = document.createElement(tag);
  if (text != null) e.textContent = text;
  if (cls) e.className = cls;
  return e;
}

function fl(v) {
  return v == null ? "?" : v === 0 ? "SFC" : `FL${String(v).padStart(3, "0")}`;
}

function utc(iso) {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return `${d.toISOString().slice(0, 16).replace("T", " ")} UTC`;
}

function layerText(base, top) {
  if (base == null && top == null) return "";
  if (base == null || top == null || base === top) return ` at ${fl(base ?? top)}`;
  return ` ${fl(Math.min(base, top))}–${fl(Math.max(base, top))}`;
}

export function featureDetails(p) {
  const box = el("div", null, "wx-popup");
  const dl = el("dl");
  const row = (k, v) => {
    if (v == null || v === "") return;
    dl.append(el("dt", k), el("dd", String(v)));
  };
  if (p.kind === "pirep") {
    const title = [p.report_type, p.aircraft, p.fl != null ? fl(p.fl) : null].filter(Boolean).join(" · ");
    box.append(el("h4", title));
    row("Observed", utc(p.obs_time));
    if (p.turb_intensity) {
      const extra = [p.turb_freq, p.turb_type].filter(Boolean).join(" ");
      row("Turbulence", `${p.turb_intensity}${extra ? ` ${extra}` : ""}${layerText(p.turb_base, p.turb_top)}`);
    }
    if (p.ice_intensity) {
      row("Icing", `${p.ice_intensity}${p.ice_type ? ` ${p.ice_type}` : ""}${layerText(p.ice_base, p.ice_top)}`);
    }
    if (p.temp_c != null) row("Temperature", `${p.temp_c} °C`);
    if (p.wind_dir != null && p.wind_kt != null) row("Wind", `${p.wind_dir}° / ${p.wind_kt} kt`);
  } else {
    const what = { sigmet: p.product || "SIGMET", isigmet: "International SIGMET", gairmet: "G-AIRMET" }[p.kind];
    box.append(el("h4", [what, p.id, p.hazard].filter(Boolean).join(" · ")));
    if (p.fir) row("FIR", p.fir);
    if (p.kind === "gairmet") {
      row("Product", p.product);
      row("Severity", p.severity);
      row("Due to", p.qualifier);
      if (p.level != null) row("Freezing level", p.level === "SFC" ? "SFC" : fl(Number(p.level)));
      if (p.base != null || p.top != null) row("Levels", `${p.base ?? "?"} – ${p.top ?? "?"} (hundreds of ft)`);
      row("Valid at", utc(p.valid_time));
      row("Issued / expires", `${utc(p.valid_from)} / ${utc(p.valid_to)}`);
    } else {
      row("Qualifier", p.qualifier);
      if (p.severity != null) row("Severity", p.severity);
      if (p.base_fl != null || p.top_fl != null) row("Levels", `${fl(p.base_fl)} – ${fl(p.top_fl)}`);
      row("Valid", `${utc(p.valid_from)} – ${utc(p.valid_to)}`);
    }
  }
  box.append(dl);
  if (p.raw) box.append(el("pre", p.raw));
  return box;
}

// ---------- controller: toggles, fetch, auto-refresh, FL filter ----------

/**
 * @param {object} opts
 * @param {{setFeatures(id: string, fc: object): void, clearFeatures(id: string): void}} opts.adapter
 * @param {() => (string|null)} opts.getLevel  current flight level of the tile layer ("FL340") or null
 * @param {URLSearchParams} opts.params  initial URL parameters (?overlays=pireps,sigmet&flfilter=1)
 * @param {() => void} opts.onChange  called when the toggles change (URL sync)
 */
export function initOverlays({ adapter, getLevel, params, onChange }) {
  const $ = (id) => document.getElementById(id);
  const boxes = new Map(
    [...document.querySelectorAll("input[data-overlay]")].map((b) => [b.dataset.overlay, b]),
  );
  const flBox = $("fl-filter");
  const status = new Map(); // id -> short status text
  const requests = new Map(); // id -> AbortController
  const wanted = new Set((params.get("overlays") ?? "").split(",").filter((s) => boxes.has(s)));
  flBox.checked = params.get("flfilter") === "1";

  const enabled = () => [...boxes].filter(([, b]) => b.checked).map(([id]) => id);

  function url(id) {
    if (id === "pireps") {
      const level = getLevel();
      return flBox.checked && level ? `/api/pireps?fl=${encodeURIComponent(level)}` : "/api/pireps";
    }
    return `/api/advisories?type=${encodeURIComponent(id)}`;
  }

  function renderStatus() {
    const parts = OVERLAYS.filter((o) => boxes.get(o.id)?.checked && status.has(o.id)).map(
      (o) => `${o.label} ${status.get(o.id)}`,
    );
    $("overlay-status").textContent = parts.join(" · ");
    $("pirep-key").hidden = !boxes.get("pireps").checked;
  }

  async function load(id) {
    requests.get(id)?.abort();
    const ctl = new AbortController();
    requests.set(id, ctl);
    status.set(id, "…");
    renderStatus();
    try {
      const r = await fetch(url(id), { signal: ctl.signal });
      if (!r.ok) throw new Error(`HTTP ${r.status}`);
      const fc = await r.json();
      if (!boxes.get(id).checked) return; // toggled off meanwhile
      adapter.setFeatures(id, fc);
      const m = fc.metadata ?? {};
      let text = String(fc.features.length);
      // truncated: some time window hit AWC's 400-report cap, so its oldest reports are missing
      if (m.truncated) text += " (a time window hit the AWC 400 cap; its oldest reports are missing)";
      if (m.incomplete) text += " (incomplete, some time windows failed)";
      if (m.stale) text += " (stale)";
      status.set(id, text);
    } catch (err) {
      if (err.name === "AbortError") return;
      console.error(err);
      status.set(id, "unavailable");
    } finally {
      if (requests.get(id) === ctl) requests.delete(id);
      renderStatus();
    }
  }

  function toggle(id) {
    if (boxes.get(id).checked) load(id);
    else {
      requests.get(id)?.abort();
      adapter.clearFeatures(id);
      status.delete(id);
      renderStatus();
    }
    onChange?.();
  }

  function updateFlFilterRow() {
    const level = getLevel();
    flBox.disabled = !level;
    $("fl-filter-row").classList.toggle("disabled", !level);
    $("fl-filter-level").textContent = level ?? "level (tile layer has none)";
  }

  for (const [id, box] of boxes) {
    box.checked = wanted.has(id);
    box.addEventListener("change", () => toggle(id));
  }
  flBox.addEventListener("change", () => {
    if (boxes.get("pireps").checked) load("pireps");
    onChange?.();
  });
  $("overlay-refresh").addEventListener("click", () => enabled().forEach(load));
  setInterval(() => enabled().forEach(load), REFRESH_MS);

  let lastLevel = getLevel();
  updateFlFilterRow();
  enabled().forEach(load);
  renderStatus();

  return {
    // the tile layer's level changed (or the layer switched): re-filter PIREPs when needed
    levelChanged() {
      const level = getLevel();
      if (level === lastLevel) return;
      lastLevel = level;
      updateFlFilterRow();
      if (boxes.get("pireps").checked && flBox.checked) load("pireps");
    },
    urlParams(p) {
      const on = enabled();
      if (on.length) p.set("overlays", on.join(","));
      else p.delete("overlays");
      // only while the filter applies: a layer without levels disables it
      if (flBox.checked && !flBox.disabled) p.set("flfilter", "1");
      else p.delete("flfilter");
    },
    active: () => enabled().length > 0,
  };
}
