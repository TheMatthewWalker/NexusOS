import { test } from "node:test";
import assert from "node:assert/strict";
import * as K from "./shortcuts.mjs";

const META = 0x10000000, SHIFT = 0x02000000, CTRL = 0x04000000;

test("a key press becomes Hyprland's keys, and plain typing is refused", () => {
  assert.deepEqual(K.fromEvent(0x4e, META | SHIFT), { mods: "SUPER SHIFT", key: "N" });
  assert.deepEqual(K.fromEvent(0x20, CTRL), { mods: "CTRL", key: "Space" });
  assert.deepEqual(K.fromEvent(0x01000031, META), { mods: "SUPER", key: "F2" });
  assert.equal(K.fromEvent(0x4e, 0), null);
  assert.equal(K.fromEvent(0x4e, SHIFT), null);
  assert.equal(K.fromEvent(0x01000022, META), null);          // Super on its own
  assert.equal(K.label({ mods: "SUPER SHIFT", key: "slash" }), "Super+Shift+/");
});

test("saved shortcuts, clashes and the hyprctl keywords", () => {
  const now = K.current(JSON.stringify({ apps: { mods: "SUPER SHIFT", key: "A" }, bad: { mods: "rm -rf", key: "x" }, code: { mods: "SUPER; exec", key: "C" } }));
  assert.deepEqual(now.find(a => a.name === "apps"), { name: "apps", label: "Apps", mods: "SUPER SHIFT", key: "A", changed: true });
  assert.equal(now.find(a => a.name === "code").changed, false);
  assert.equal(K.current("not json").length, K.ACTIONS.length);
  assert.match(K.clash("apps", { mods: "SUPER", key: "L" }, now), /already used by the desktop/);
  assert.match(K.clash("apps", { mods: "SUPER", key: "I" }, now), /already opens Settings/);
  assert.equal(K.clash("apps", { mods: "SUPER", key: "A" }, now), "");
  assert.deepEqual(K.rebind("apps", { mods: "SUPER", key: "A" }, { mods: "SUPER SHIFT", key: "A" }),
                   ["keyword unbind SUPER, A", "keyword bind SUPER SHIFT, A, global, nexus:apps"]);
  assert.deepEqual(K.allRebinds(now), ["keyword unbind SUPER, A", "keyword bind SUPER SHIFT, A, global, nexus:apps"]);
});
