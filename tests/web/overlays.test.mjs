// node --test tests/web/  (also run by tests/test_web_js.py when Node is installed)
import assert from "node:assert/strict";
import { test } from "node:test";

import { PIREP_ICONS, pirepIcon, pirepRank, pirepSeverity } from "../../web/overlays.js";

const pirep = (hazard, severity, extra = {}) => ({ kind: "pirep", hazard, severity, ...extra });

test("EXTM turbulence -> extreme, TRC icing -> trace", () => {
  assert.equal(pirepSeverity(pirep("turb", "severe", { turb_intensity: "EXTM" })), "extreme");
  assert.equal(pirepSeverity(pirep("turb", "severe", { turb_intensity: "SEV-EXTM" })), "extreme");
  assert.equal(pirepSeverity(pirep("turb", "severe", { turb_intensity: "SEV" })), "severe");
  assert.equal(pirepSeverity(pirep("ice", "light", { ice_intensity: "TRC" })), "trace");
  assert.equal(pirepSeverity(pirep("ice", "light", { ice_intensity: "TRC-LGT" })), "light");
  assert.equal(pirepSeverity(pirep("ice", "light", { ice_intensity: "LGT" })), "light");
  // the refinement only applies to the symbol's own hazard
  assert.equal(pirepSeverity(pirep("turb", "light", { turb_intensity: "LGT", ice_intensity: "TRC" })), "light");
});

test("pirepIcon / pirepRank", () => {
  assert.equal(pirepIcon(pirep("turb", "severe", { turb_intensity: "EXTM" })), "/img/pirep-turb-extreme.svg");
  assert.equal(pirepIcon(pirep("ice", "light", { ice_intensity: "TRC" })), "/img/pirep-ice-trace.svg");
  assert.equal(pirepIcon(pirep("ice", "moderate")), "/img/pirep-ice-moderate.svg");
  assert.equal(pirepIcon(pirep("none", "none")), null);
  assert.equal(pirepIcon(pirep("other", "none")), null);
  assert.ok(pirepRank(pirep("turb", "severe", { turb_intensity: "EXTM" })) > pirepRank(pirep("turb", "severe")));
  assert.ok(pirepRank(pirep("ice", "light", { ice_intensity: "TRC" })) < pirepRank(pirep("ice", "light")));
  assert.equal(Object.values(PIREP_ICONS).flatMap(Object.values).length, 8);
});
