import { test } from "node:test";
import assert from "node:assert/strict";
import * as L from "./logs.mjs";

const line = (o) => JSON.stringify(o);

test("errors are grouped by who wrote them and their shape, newest first", () => {
  const out = [
    line({ _SYSTEMD_UNIT: "NetworkManager.service", MESSAGE: "device wlan0: DHCP timed out after 45 s", __REALTIME_TIMESTAMP: "1000000" }),
    line({ _SYSTEMD_UNIT: "NetworkManager.service", MESSAGE: "device wlan0: DHCP timed out after 46 s", __REALTIME_TIMESTAMP: "3000000" }),
    line({ _SYSTEMD_UNIT: "session-2.scope", SYSLOG_IDENTIFIER: "pipewire", MESSAGE: "spa.alsa: hw:1: snd_pcm_open failed", __REALTIME_TIMESTAMP: "2000000" }),
    "not json",
    line({ _SYSTEMD_UNIT: "x.service", MESSAGE: "" }),
  ].join("\n");
  const p = L.parse(out);
  assert.equal(p.length, 2);
  assert.deepEqual(p[0], { who: "NetworkManager", message: "device wlan0: DHCP timed out after 46 s", at: 3000, count: 2 });
  assert.equal(p[1].who, "pipewire");
  assert.equal(L.summary(p).split("\n")[0], "NetworkManager: device wlan0: DHCP timed out after 46 s (2 times)");
});

test("names read like the app, and odd messages survive", () => {
  assert.equal(L.who({ _SYSTEMD_USER_UNIT: "app-flatpak-org.mozilla.firefox-1234.scope" }), "org.mozilla.firefox-1234");
  assert.equal(L.who({ _SYSTEMD_UNIT: "user@1000.service", _COMM: "kitty" }), "kitty");
  assert.equal(L.who({}), "the system");
  const bytes = L.parse(line({ SYSLOG_IDENTIFIER: "kernel", MESSAGE: [104, 105], __REALTIME_TIMESTAMP: "5" }));
  assert.equal(bytes[0].message, "hi");
  assert.equal(L.parse("").length, 0);
  assert.equal(L.parse(Array.from({ length: 40 }, (_, i) => line({ SYSLOG_IDENTIFIER: "a" + i, MESSAGE: "m" })).join("\n")).length, 20);
});
