// node --test tests/web/  (also run by tests/test_web_js.py when Node is installed)
import assert from "node:assert/strict";
import { mock, test } from "node:test";

import {
  debounce,
  fhrIndexForValid,
  formatRunValid,
  formatValid,
  nearestIndex,
  panelCollapsed,
  parseOpacity,
  validMs,
} from "../../web/util.js";

const GFS_FHRS = Array.from({ length: 17 }, (_, i) => i * 3); // f000-f048, 3-hourly
const IFI_FHRS = Array.from({ length: 18 }, (_, i) => i + 1); // IFI: f001-f018 (no f000)

test("formatValid / formatRunValid", () => {
  assert.equal(formatValid("2026121018", 1), "Thu 2026-12-10 19:00 UTC");
  assert.equal(formatValid("2026121018", 6), "Fri 2026-12-11 00:00 UTC");
  assert.equal(formatValid("latest", 1), "—");
  assert.equal(formatRunValid("2026121012", 6), "Run 2026-12-10 12Z · Valid Thu 2026-12-10 18:00 UTC");
  assert.equal(formatRunValid("latest", 0), "Valid —");
});

test("nearestIndex takes the first on ties", () => {
  assert.equal(nearestIndex([0, 3, 6], 4), 1);
  assert.equal(nearestIndex([0, 3, 6], 4.5), 1);
  assert.equal(nearestIndex([0, 3, 6], 100), 2);
});

test("layer switch keeps the valid time, not the forecast hour", () => {
  // DAFS run 18Z f001 = 19Z; GFS run 12Z -> f006 (18Z) or f009 (21Z): 18Z is nearer
  const target = validMs("2026121018", 1);
  const i = fhrIndexForValid(GFS_FHRS, "2026121012", target);
  assert.equal(GFS_FHRS[i], 6);
  // GFS 12Z f006 (18Z) -> DAFS run 18Z: f000 does not exist, nearest is f001
  assert.equal(IFI_FHRS[fhrIndexForValid(IFI_FHRS, "2026121018", validMs("2026121012", 6))], 1);
  // exact match across runs: GFS 12Z f009 = 21Z -> DAFS 18Z f003
  assert.equal(IFI_FHRS[fhrIndexForValid(IFI_FHRS, "2026121018", validMs("2026121012", 9))], 3);
  // beyond the end clamps to the last hour
  assert.equal(GFS_FHRS[fhrIndexForValid(GFS_FHRS, "2026121012", validMs("2026121018", 60))], 48);
  // unknown run or target -> null (caller falls back to the forecast hour)
  assert.equal(fhrIndexForValid(GFS_FHRS, "latest", target), null);
  assert.equal(fhrIndexForValid(GFS_FHRS, "2026121012", null), null);
});

test("panelCollapsed: URL beats storage beats width", () => {
  assert.equal(panelCollapsed({ width: 390 }), true);
  assert.equal(panelCollapsed({ width: 1400 }), false);
  assert.equal(panelCollapsed({ stored: "1", width: 390 }), false);
  assert.equal(panelCollapsed({ stored: "0", width: 1400 }), true);
  assert.equal(panelCollapsed({ param: "1", stored: "0", width: 390 }), false);
  assert.equal(panelCollapsed({ param: "0", stored: "1", width: 1400 }), true);
  assert.equal(panelCollapsed({ param: "x", stored: null, width: 599 }), true);
  assert.equal(panelCollapsed(), false);
});

test("parseOpacity", () => {
  assert.equal(parseOpacity("60"), 0.6);
  assert.equal(parseOpacity("0"), 0);
  assert.equal(parseOpacity("100"), 1);
  for (const bad of [null, "", "101", "-5", "0.5", "abc"]) assert.equal(parseOpacity(bad), null, bad);
});

test("debounce: a burst of schedules makes one call; flush runs a pending call now", () => {
  mock.timers.enable({ apis: ["setTimeout"] });
  try {
    let calls = 0;
    const d = debounce(() => calls++, 250, globalThis);
    for (let i = 0; i < 12; i++) {
      d.schedule(); // a slider drag: one input event every 60 ms
      mock.timers.tick(60);
    }
    assert.equal(calls, 0);
    mock.timers.tick(250);
    assert.equal(calls, 1);
    d.schedule();
    assert.equal(d.pending(), true);
    d.flush(); // release of the slider
    assert.equal(calls, 2);
    d.flush(); // nothing pending -> no extra call
    mock.timers.tick(1000);
    assert.equal(calls, 2);
    d.schedule();
    d.cancel();
    mock.timers.tick(1000);
    assert.equal(calls, 2);
  } finally {
    mock.timers.reset();
  }
});
