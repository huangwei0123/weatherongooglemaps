// Pure helpers for the wogm front-end (no DOM access), so they can be unit-tested with
// `node --test tests/web/` (see tests/test_web_js.py).

const HOUR_MS = 3600e3;
const WEEKDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

export function pad3(n) {
  return String(n).padStart(3, "0");
}

export function isRunId(run) {
  return typeof run === "string" && /^\d{10}$/.test(run);
}

/** "2026121012" -> Date (UTC). */
export function runDate(run) {
  return new Date(Date.UTC(+run.slice(0, 4), +run.slice(4, 6) - 1, +run.slice(6, 8), +run.slice(8, 10)));
}

/** "2026121012" -> "2026-12-10 12Z". */
export function formatRun(run) {
  return `${run.slice(0, 4)}-${run.slice(4, 6)}-${run.slice(6, 8)} ${run.slice(8, 10)}Z`;
}

/** Valid time (ms since epoch) of run + fhr, or null when the run id is unknown ("latest"). */
export function validMs(run, fhr) {
  return isRunId(run) ? runDate(run).getTime() + fhr * HOUR_MS : null;
}

/** ms since epoch -> "Thu 2026-12-10 13:00 UTC". */
export function formatValidMs(ms) {
  const d = new Date(ms);
  const iso = d.toISOString(); // YYYY-MM-DDTHH:MM:SS.sssZ, always UTC
  return `${WEEKDAYS[d.getUTCDay()]} ${iso.slice(0, 10)} ${iso.slice(11, 16)} UTC`;
}

/** "Thu 2026-12-10 13:00 UTC" for run + fhr, or "—" when the run is unknown. */
export function formatValid(run, fhr) {
  const ms = validMs(run, fhr);
  return ms === null ? "—" : formatValidMs(ms);
}

/** "Run 2026-12-10 12Z · Valid Thu 2026-12-10 13:00 UTC" (the label shown for every layer). */
export function formatRunValid(run, fhr) {
  if (!isRunId(run)) return "Valid —";
  return `Run ${formatRun(run)} · Valid ${formatValid(run, fhr)}`;
}

/** Index of the list element nearest to value (first one on ties). */
export function nearestIndex(list, value) {
  return list.reduce((best, h, i) => (Math.abs(h - value) < Math.abs(list[best] - value) ? i : best), 0);
}

/**
 * Forecast-hour index of a layer (fhrs, run) whose valid time is nearest to targetMs.
 * Used on a layer switch so the valid time, not the forecast hour, is preserved: f001 of a DAFS
 * run 2026121018 (valid 19Z) maps to f006 of GFS run 2026121012 (valid 18Z), not f000.
 * Returns null when the run or the target is unknown (the caller falls back to the fhr).
 */
export function fhrIndexForValid(fhrs, run, targetMs) {
  if (!isRunId(run) || targetMs == null || !fhrs.length) return null;
  const base = runDate(run).getTime();
  return nearestIndex(
    fhrs.map((h) => base + h * HOUR_MS),
    targetMs,
  );
}

/**
 * Whether the control panel starts collapsed: the URL parameter panel=0|1 wins, then the stored
 * choice ("0"/"1" in localStorage), then collapsed on narrow screens (< 600 px).
 */
export function panelCollapsed({ param = null, stored = null, width = Infinity } = {}) {
  if (param === "0" || param === "1") return param === "0";
  if (stored === "0" || stored === "1") return stored === "0";
  return width < 600;
}

/** opacity=60 (percent, 0-100) -> 0.6; anything else -> null. */
export function parseOpacity(value) {
  if (value == null || !/^\d{1,3}$/.test(String(value).trim())) return null;
  const n = Number(value);
  return n <= 100 ? n / 100 : null;
}

/**
 * Trailing debounce: schedule() (re)starts a timer that calls fn after ms; flush() calls fn now if a
 * call is pending; cancel() drops it. The timer functions are injectable for tests.
 */
export function debounce(fn, ms, timers = globalThis) {
  let handle = null;
  const run = () => {
    handle = null;
    fn();
  };
  return {
    schedule() {
      if (handle !== null) timers.clearTimeout(handle);
      handle = timers.setTimeout(run, ms);
    },
    flush() {
      if (handle === null) return;
      timers.clearTimeout(handle);
      run();
    },
    cancel() {
      if (handle !== null) timers.clearTimeout(handle);
      handle = null;
    },
    pending: () => handle !== null,
  };
}
