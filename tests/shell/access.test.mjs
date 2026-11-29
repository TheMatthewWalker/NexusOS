import assert from "node:assert/strict";
import { test } from "node:test";
import * as A from "./access.mjs";

test("zoom steps through the levels and stops at the ends", () => {
  assert.equal(A.zoomStep(1, 1), 1.5);
  assert.equal(A.zoomStep(2, 1), 3);
  assert.equal(A.zoomStep(4, 1), 4);
  assert.equal(A.zoomStep(1.5, -1), 1);
  assert.equal(A.zoomStep(1, -1), 1);
  assert.equal(A.zoomStep(2.5, -1), 2);
});

test("only known filters become a shader path", () => {
  assert.equal(A.shader("protanopia", "/s"), "/s/filters/protanopia.frag");
  assert.equal(A.shader("none", "/s"), "[[EMPTY]]");
  assert.equal(A.shader("../../etc/x", "/s"), "[[EMPTY]]");
  assert.equal(A.filterLabel("invert"), "Inverted");
});

test("sticky keys are a Guardian change, on or off", () => {
  assert.deepEqual(A.stickyPlan(true).changes, [{ option: "nexusos.accessibility.stickyKeys.enable", enabled: true }]);
  assert.deepEqual(A.stickyPlan(false).changes, [{ option: "nexusos.accessibility.stickyKeys.enable", enabled: false }]);
});

test("slow and bounce keys are Guardian changes, and read from the filter's unit", () => {
  assert.deepEqual(A.filterPlan("slow", true).changes, [{ option: "nexusos.accessibility.slowKeys.enable", enabled: true }]);
  assert.deepEqual(A.filterPlan("bounce", false).changes, [{ option: "nexusos.accessibility.bounceKeys.enable", enabled: false }]);
  assert.deepEqual(A.filterState("ExecStart=/nix/store/x/bin/python3 -I /nix/store/y.py --slow 500 --bounce 0"), { slow: 500, bounce: 0 });
  assert.deepEqual(A.filterState(""), { slow: 0, bounce: 0 });
});
