// Devices with no driver (Settings, Health): from `lspci -vmmnnk` (PCI cards
// and chips) and a line per USB interface read from sysfs (USB_COMMAND), the
// ones Linux has not bound a driver to, with what to do about each.

import { BROADCOM_PLAN } from "./network.mjs";
import { XBOX_DONGLE_PLAN, hasXboxDongle } from "./game.mjs";

// Each USB interface: "vendor:product|interface class|driver|product name".
export const USB_COMMAND = ["sh", "-c",
  "for i in /sys/bus/usb/devices/*-*:*; do [ -e \"$i\" ] || continue; d=${i%:*}; " +
  "printf '%s:%s|%s|%s|%s\\n' \"$(cat $d/idVendor 2>/dev/null)\" \"$(cat $d/idProduct 2>/dev/null)\" " +
  "\"$(cat $i/bInterfaceClass 2>/dev/null)\" \"$(basename \"$(readlink $i/driver)\" 2>/dev/null)\" \"$(cat $d/product 2>/dev/null)\"; done"];

// PCI classes worth a driver: storage, network, display, multimedia,
// communication, input, USB and FireWire controllers, wireless, accelerators.
// Bridges, memory and system peripherals often have none and need none.
function pciWanted(cls) {
  const base = cls.slice(0, 2);
  if (["01", "02", "03", "04", "07", "09", "0d", "12"].includes(base)) return true;
  return cls === "0c03" || cls === "0c00";
}

// ACS (ACR122U, ACR1252U), whose NFC readers are smart card readers.
const CARD_READER_VENDORS = ["072f"];
const FINGERPRINT_VENDORS = ["06cb", "27c6", "138a", "04f3", "10a5", "1c7a", "2808"];

function bracket(text) {
  const m = /^(.*?)\s*\[([0-9a-f]{4})\]$/i.exec(String(text || "").trim());
  return m ? { name: m[1], id: m[2].toLowerCase() } : { name: String(text || "").trim(), id: "" };
}

// `lspci -vmmnnk`: blocks of "Key:\tvalue" lines, one block a device.
export function pciMissing(text) {
  const out = [];
  for (const block of String(text || "").split(/\n\s*\n/)) {
    const f = {};
    for (const line of block.split("\n")) {
      const m = /^(\w+):\s*(.*)$/.exec(line);
      if (m) f[m[1]] = m[2];
    }
    if (!f.Slot || f.Driver) continue;
    const cls = bracket(f.Class), vendor = bracket(f.Vendor), device = bracket(f.Device);
    if (!pciWanted(cls.id)) continue;
    const id = vendor.id + ":" + device.id;
    out.push({ bus: "pci", id, kind: cls.name, vendor: vendor.name,
               name: device.name, advice: advise("pci", vendor.id, cls.id, false, id), offer: offer("pci", id, cls.id) });
  }
  return out;
}

// USB devices none of whose interfaces has a driver (hubs left out).
export function usbMissing(text) {
  const devices = new Map();
  for (const line of String(text || "").split("\n")) {
    const [id, cls, driver, ...name] = line.split("|");
    if (!/^[0-9a-f]{4}:[0-9a-f]{4}$/i.test(id || "") || cls === "09") continue;
    const d = devices.get(id) || { id: id.toLowerCase(), name: name.join("|").trim(), classes: [], bound: false };
    d.classes.push(cls);
    if (driver) d.bound = true;
    devices.set(id, d);
  }
  const out = [];
  for (const d of devices.values()) {
    if (d.bound) continue;
    const vendorOnly = d.classes.every(c => c === "ff" || c === "fe");
    const vendor = d.id.slice(0, 4);
    out.push({ bus: "usb", id: d.id, kind: "USB device", vendor: "",
               name: d.name || "Unknown USB device", vendorOnly,
               advice: advise("usb", vendor, d.classes.join(","), vendorOnly, d.id), offer: offer("usb", d.id, "") });
  }
  return out;
}

// The FaceTime HD camera in MacBooks of about 2013 to 2017.
export const FACETIME_PLAN = {
  description: "Use the FaceTime HD camera (Apple's firmware)",
  changes: [{ option: "nexusos.hardware.facetimeCamera.enable", enabled: true }]
};

// A driver NexusOS can add for this device through Guardian -> { label, plan },
// or null. The same plans Settings, Network and Bluetooth offer.
export function offer(bus, id, cls) {
  id = String(id || "").toLowerCase();
  if (bus === "pci" && id === "14e4:1570") return { label: "Add the camera driver…", plan: FACETIME_PLAN };
  if (bus === "pci" && id.startsWith("14e4:") && cls === "0280") return { label: "Use Broadcom's driver…", plan: BROADCOM_PLAN };
  if (bus === "usb" && hasXboxDongle(id)) return { label: "Turn on…", plan: XBOX_DONGLE_PLAN };
  return null;
}

export function advise(bus, vendor, cls, vendorOnly, id) {
  id = String(id || "").toLowerCase();
  if (bus === "pci" && id === "14e4:1570")
    return "The FaceTime HD camera of a MacBook. Its driver is not part of Linux; NexusOS can add it, with Apple's own firmware, which is downloaded when you turn it on. Restart afterwards.";
  if (bus === "usb" && hasXboxDongle(id))
    return "The Xbox Wireless Adapter, for Xbox controllers and headsets. It needs Microsoft's own firmware, which is downloaded when you turn it on.";
  if (bus === "pci" && vendor === "14e4" && cls === "0280")
    return "Broadcom Wi-Fi: Linux has no driver for this chip. A supported USB or M.2 Wi-Fi card is the safest fix. Broadcom's own driver makes it work, but it is unmaintained and has known security flaws.";
  if (bus === "pci" && vendor === "10de" && cls.startsWith("03"))
    return "NVIDIA graphics use NVIDIA's own driver, set up when NexusOS finds the card at install. Ask Nexus how to add it for a card fitted since.";
  if (bus === "usb" && (String(cls).split(",").includes("0b") || CARD_READER_VENDORS.includes(vendor)))
    return "A smart card or NFC reader: it needs no driver, as apps reach it through the smart card service. Hold a card or tag to it and run pcsc_scan in a terminal to check.";
  if (bus === "usb" && vendorOnly && FINGERPRINT_VENDORS.includes(vendor))
    return "Probably a fingerprint reader: Settings, Accounts says whether it works. Many work through an app rather than a driver.";
  if (bus === "usb" && vendorOnly)
    return "Some devices (scanners, fingerprint readers, phones, controllers) are used by an app directly and need no driver. If it works, there is nothing to do.";
  return "This version of Linux has no driver for it. Look its id up on linux-hardware.org, or ask Nexus what to do.";
}

// Both lists, PCI first.
export function missing(pciText, usbText) {
  return pciMissing(pciText).concat(usbMissing(usbText));
}
