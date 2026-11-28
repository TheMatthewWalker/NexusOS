// Changeable keyboard shortcuts (Settings, Desktop): the shell's own actions,
// bound in Hyprland as "global, nexus:NAME" (nix/modules/desktop.nix). A
// change unbinds the old keys and binds the new (hyprctl keyword), and is
// kept in desktop.json. Tested with Node (tests/shell/shortcuts.test.mjs).

export const ACTIONS = [
  { name: "toggle", label: "Nexus", mods: "SUPER", key: "Space" },
  { name: "settings", label: "Settings", mods: "SUPER", key: "I" },
  { name: "apps", label: "Apps", mods: "SUPER", key: "A" },
  { name: "search", label: "Search", mods: "SUPER", key: "S" },
  { name: "overview", label: "All windows", mods: "SUPER", key: "Tab" },
  { name: "code", label: "Code", mods: "SUPER", key: "C" },
  { name: "images", label: "Images", mods: "SUPER", key: "G" },
];

// Other keys taken by the desktop (not changeable here), so a new shortcut cannot clash.
export const TAKEN = (() => {
  const t = ["SUPER+V", "SUPER SHIFT+V", "SUPER+L", "SUPER+Return", "SUPER+E", "SUPER SHIFT+E", "SUPER+D", "SUPER+Q",
    "SUPER+M", "SUPER+F", "SUPER+T", "SUPER SHIFT+T", "SUPER+Escape", "SUPER+period", "SUPER SHIFT+slash", "SUPER SHIFT+S",
    "SUPER ALT+S", "SUPER ALT+R", "SUPER SHIFT+R", "CTRL ALT+T", "CTRL SHIFT+Escape", "ALT+Tab", "ALT SHIFT+Tab",
    "SUPER+left", "SUPER+right", "SUPER+up", "SUPER+down", "SUPER+plus", "SUPER+minus", "SUPER+equal"];
  for (let n = 0; n <= 9; n++) t.push("SUPER+" + n, "SUPER SHIFT+" + n);
  return t;
})();

// Qt key codes that are not their own letter: -> xkb key names Hyprland reads.
const NAMED = { 0x20: "Space", 0x01000004: "Return", 0x01000005: "Return", 0x01000001: "Tab", 0x01000003: "BackSpace",
  0x01000007: "Delete", 0x01000010: "Home", 0x01000011: "End", 0x01000016: "Prior", 0x01000017: "Next",
  0x01000012: "Left", 0x01000013: "Up", 0x01000014: "Right", 0x01000015: "Down", 0x2f: "slash", 0x2c: "comma",
  0x2e: "period", 0x3b: "semicolon", 0x2d: "minus", 0x3d: "equal", 0x5b: "bracketleft", 0x5d: "bracketright" };
const MODIFIER_KEYS = [0x01000020, 0x01000021, 0x01000022, 0x01000023, 0x01000053, 0x01000054, 0x01000055];
const SHIFT = 0x02000000, CTRL = 0x04000000, ALT = 0x08000000, META = 0x10000000;

// A key press in Qt terms -> { mods, key } in Hyprland's, or null (a modifier
// alone, an unknown key, or no Super/Ctrl/Alt: a shortcut must not be plain typing).
export function fromEvent(key, modifiers) {
  if (MODIFIER_KEYS.includes(key)) return null;
  let name = NAMED[key];
  if (!name && key >= 0x41 && key <= 0x5a) name = String.fromCharCode(key);
  if (!name && key >= 0x30 && key <= 0x39) name = String.fromCharCode(key);
  if (!name && key >= 0x01000030 && key <= 0x0100003b) name = "F" + (key - 0x01000030 + 1);
  if (!name) return null;
  const mods = [];
  if (modifiers & META) mods.push("SUPER");
  if (modifiers & CTRL) mods.push("CTRL");
  if (modifiers & ALT) mods.push("ALT");
  if (!mods.length) return null;
  if (modifiers & SHIFT) mods.push("SHIFT");
  return { mods: mods.join(" "), key: name };
}

// Hyprland reads key names in any case ("Left" and "left" are one key).
export function id(c) { return (c.mods + "+" + c.key).toLowerCase() }
// "SUPER SHIFT" + "N" -> "Super+Shift+N"
export function label(c) {
  const word = { SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" };
  const key = { Space: "Space", Return: "Enter", slash: "/", comma: ",", period: ".", Prior: "Page Up", Next: "Page Down" }[c.key] || c.key;
  return c.mods.split(" ").map(m => word[m] || m).concat([key]).join("+");
}

// desktop.json's "shortcuts" (JSON text {name: {mods, key}}) -> each action with the keys it has now.
export function current(text) {
  let saved = {};
  try { saved = JSON.parse(text || "{}") || {} } catch (e) { saved = {} }
  return ACTIONS.map(a => {
    const s = saved[a.name];
    const ok = s && typeof s.mods === "string" && typeof s.key === "string" && /^[A-Z ]+$/.test(s.mods) && /^[A-Za-z0-9]+$/.test(s.key);
    return Object.assign({}, a, ok ? { mods: s.mods, key: s.key, changed: true } : { changed: false });
  });
}

// What is wrong with giving `name` the keys `c`, or "".
export function clash(name, c, actions) {
  if (TAKEN.some(t => t.toLowerCase() === id(c))) return label(c) + " is already used by the desktop.";
  const other = actions.find(a => a.name !== name && id(a) === id(c));
  return other ? label(c) + " already opens " + other.label + "." : "";
}

// hyprctl keywords to move `name` from its keys now (`from`) to `to`.
export function rebind(name, from, to) {
  return ["keyword unbind " + from.mods + ", " + from.key, "keyword bind " + to.mods + ", " + to.key + ", global, nexus:" + name];
}
// Every change from the defaults, for applying at login.
export function allRebinds(actions) {
  const out = [];
  for (const a of actions) {
    if (!a.changed) continue;
    const d = ACTIONS.find(x => x.name === a.name);
    out.push(...rebind(a.name, d, a));
  }
  return out;
}
