import { test } from "node:test";
import assert from "node:assert/strict";
import * as H from "./hardware.mjs";

const LSPCI = `Slot:	00:02.0
Class:	VGA compatible controller [0300]
Vendor:	Intel Corporation [8086]
Device:	Alder Lake-P GT2 [46a6]
Driver:	i915
Module:	i915

Slot:	00:1f.4
Class:	SMBus [0c05]
Vendor:	Intel Corporation [8086]
Device:	Alder Lake PCH-P SMBus [51a3]

Slot:	00:00.0
Class:	Host bridge [0600]
Vendor:	Intel Corporation [8086]
Device:	12th Gen Core Processor Host Bridge [4621]

Slot:	01:00.0
Class:	3D controller [0302]
Vendor:	NVIDIA Corporation [10de]
Device:	GA107M [GeForce RTX 3050 Mobile] [25a2]

Slot:	02:00.0
Class:	Network controller [0280]
Vendor:	Broadcom Inc. and subsidiaries [14e4]
Device:	BCM4360 802.11ac Dual Band Wireless Network Adapter [43a0]

Slot:	03:00.0
Class:	Card reader [ff00]
Vendor:	Realtek [10ec]
Device:	Something [5260]

Slot:	04:00.0
Class:	Multimedia controller [0480]
Vendor:	Acme [1234]
Device:	Capture card [abcd]

Slot:	05:00.0
Class:	Multimedia controller [0480]
Vendor:	Broadcom Inc. and subsidiaries [14e4]
Device:	720p FaceTime HD Camera [1570]
`;

const USB = [
  "1d6b:0002|09||xHCI Host Controller",
  "046d:c52b|03|usbhid|USB Receiver",
  "046d:c52b|03||USB Receiver",
  "06cb:00bd|ff||",
  "04a9:1913|ff||CanoScan",
  "0bda:b812|ff||",
  "1234:5678|0e||Webcam",
  "072f:2200|0b||ACR122U PICC Interface",
  "045e:02fe|ff||XBOX ACC",
  "garbage line",
].join("\n");

test("PCI devices that need a driver and have none", () => {
  const p = H.pciMissing(LSPCI);
  assert.deepEqual(p.map(d => d.id), ["10de:25a2", "14e4:43a0", "1234:abcd", "14e4:1570"]);
  assert.equal(p[0].name, "GA107M [GeForce RTX 3050 Mobile]");
  assert.equal(p[0].kind, "3D controller");
  assert.match(p[0].advice, /NVIDIA/);
  assert.match(p[1].advice, /safest fix/);
  assert.match(p[2].advice, /linux-hardware\.org/);
  // Drivers NexusOS can add through Guardian: the same plans Network and Bluetooth offer.
  assert.equal(p[0].offer, null);
  assert.deepEqual(p[1].offer.plan.changes, [{ option: "nexusos.hardware.broadcomWifi.enable", enabled: true }]);
  assert.equal(p[2].offer, null);
  assert.match(p[3].advice, /FaceTime HD camera/);
  assert.equal(p[3].offer.label, "Add the camera driver…");
  assert.deepEqual(p[3].offer.plan.changes, [{ option: "nexusos.hardware.facetimeCamera.enable", enabled: true }]);
});

test("USB devices with no driver on any interface; hubs left out", () => {
  const u = H.usbMissing(USB);
  assert.deepEqual(u.map(d => d.id), ["06cb:00bd", "04a9:1913", "0bda:b812", "1234:5678", "072f:2200", "045e:02fe"]);
  assert.match(u[0].advice, /fingerprint/);
  assert.match(u[1].advice, /used by an app directly/);
  assert.equal(u[2].name, "Unknown USB device");
  assert.match(u[3].advice, /no driver/);
  assert.equal(u[3].vendorOnly, false);
  assert.match(u[4].advice, /smart card or NFC reader/);
  assert.equal(u[4].offer, null);
  assert.match(u[5].advice, /Xbox Wireless Adapter/);
  assert.deepEqual(u[5].offer.plan.changes, [{ option: "nexusos.gaming.xboxDongle.enable", enabled: true }]);
  assert.match(H.advise("usb", "1234", "0b"), /pcsc_scan/);
});

test("nothing in, nothing out", () => {
  assert.deepEqual(H.missing("", ""), []);
  assert.deepEqual(H.missing(null, undefined), []);
  assert.equal(H.USB_COMMAND[0], "sh");
});
