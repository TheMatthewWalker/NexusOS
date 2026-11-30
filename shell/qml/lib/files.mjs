// Files (Files.qml): the parts that are plain logic, tested with Node
// (tests/shell/files.test.mjs). Paths are absolute strings without a trailing
// slash, except "/".

export function clean(path) {
  let p = String(path || "/").replace(/\/+/g, "/");
  const parts = [];
  for (const seg of p.split("/")) {
    if (seg === "" || seg === ".") continue;
    if (seg === "..") parts.pop(); else parts.push(seg);
  }
  return "/" + parts.join("/");
}
export function join(dir, name) { return clean(dir + "/" + name) }
export function parent(path) { const p = clean(path); return p === "/" ? "/" : clean(p.slice(0, p.lastIndexOf("/")) || "/") }
export function baseName(path) { const p = clean(path); return p === "/" ? "/" : p.slice(p.lastIndexOf("/") + 1) }

// What the location bar was given: "~/Documents", "Documents" (from the current
// folder), "/etc", or a file:// URL; "" when it makes no sense.
export function fromInput(text, cwd, home) {
  let t = String(text || "").trim();
  if (!t) return "";
  if (t.startsWith("file://")) { try { t = decodeURIComponent(t.slice(7)) } catch (e) { return "" } }
  if (t === "~" || t.startsWith("~/")) t = home + t.slice(1);
  else if (!t.startsWith("/")) t = cwd + "/" + t;
  return clean(t);
}

// The breadcrumb: Home stands for the home folder, as in the places.
export function crumbs(path, home) {
  const p = clean(path), h = clean(home);
  const out = [];
  let rest = p;
  if (p === h || p.startsWith(h + "/")) { out.push({ label: "Home", path: h }); rest = p.slice(h.length) }
  else out.push({ label: "/", path: "/" });
  let at = out[0].path;
  for (const seg of rest.split("/").filter(Boolean)) {
    at = join(at, seg);
    out.push({ label: seg, path: at });
  }
  return out;
}

export function humanSize(bytes) {
  const b = Number(bytes) || 0;
  if (b < 1000) return b + (b === 1 ? " byte" : " bytes");
  const units = ["KB", "MB", "GB", "TB"];
  let v = b / 1000, i = 0;
  while (v >= 1000 && i < units.length - 1) { v /= 1000; i++ }
  return (v < 10 ? v.toFixed(1) : Math.round(v)) + " " + units[i];
}

const KINDS = [
  ["image", "Image", ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "heic", "tif", "tiff", "ico"]],
  ["video", "Video", ["mp4", "mkv", "webm", "mov", "avi", "m4v", "wmv"]],
  ["audio", "Audio", ["mp3", "flac", "ogg", "opus", "wav", "m4a", "aac"]],
  ["pdf", "PDF document", ["pdf"]],
  ["doc", "Document", ["odt", "doc", "docx", "rtf", "md", "pages"]],
  ["sheet", "Spreadsheet", ["ods", "xls", "xlsx", "csv", "numbers"]],
  ["slides", "Presentation", ["odp", "ppt", "pptx", "key"]],
  ["archive", "Archive", ["zip", "tar", "gz", "xz", "bz2", "zst", "7z", "rar", "tgz", "iso"]],
  ["code", "Code", ["js", "mjs", "ts", "py", "rs", "go", "c", "h", "cpp", "cs", "java", "kt", "sh", "nix", "qml", "json", "yaml", "yml", "toml", "html", "css", "xml", "sql", "rb", "php", "lua"]],
  ["text", "Text", ["txt", "log", "ini", "conf", "cfg"]],
  ["app", "Program", ["exe", "msi", "appimage", "flatpakref", "desktop", "deb", "rpm"]],
];
export function ext(name) {
  const n = String(name || "");
  const i = n.lastIndexOf(".");
  return i > 0 ? n.slice(i + 1).toLowerCase() : "";
}
export function kindOf(name, isDir) {
  if (isDir) return { kind: "folder", label: "Folder", ext: "" };
  const e = ext(name);
  for (const [kind, label, exts] of KINDS) if (exts.includes(e)) return { kind, label: e ? label + " (" + e.toUpperCase() + ")" : label, ext: e };
  return { kind: "other", label: e ? e.toUpperCase() + " file" : "File", ext: e };
}
export function isImage(name) { return kindOf(name, false).kind === "image" && ext(name) !== "heic" }

// Colours for a kind's icon, from the shell's palette.
export const KIND_COLOURS = {
  folder: ["#8fa6ff", "#5d74e6"], image: ["#ff9a76", "#c86dd7"], video: ["#ffb86b", "#f06b5a"], audio: ["#f78fd1", "#a663e8"],
  pdf: ["#ff8f8f", "#d9475b"], doc: ["#8fb8ff", "#4f7be8"], sheet: ["#8fe3b0", "#2fa36b"], slides: ["#ffc98f", "#e88a3a"],
  archive: ["#ffe08f", "#d9a73a"], code: ["#b9adff", "#7C6BFF"], text: ["#e3eaff", "#b8c4e6"], app: ["#9ae6ff", "#3aa7d9"],
  other: ["#e3eaff", "#b8c4e6"],
};

// Folders that deserve their own glyph and colour, like the places.
export function specialFolder(path, home) {
  const map = { Documents: "documents", Downloads: "downloads", Pictures: "pictures", Music: "music", Videos: "videos",
                Desktop: "desktop", Public: "public", Templates: "templates", Projects: "code" };
  const p = clean(path);
  if (p === clean(home)) return "home";
  return parent(p) === clean(home) ? (map[baseName(p)] || "") : "";
}

// "Today 14:05", "Yesterday 09:30", "Monday", "3 Nov", "3 Nov 2024".
export function dateLabel(ms, now) {
  const d = new Date(ms), n = now ? new Date(now) : new Date();
  if (!isFinite(d)) return "";
  const pad = x => String(x).padStart(2, "0");
  const time = pad(d.getHours()) + ":" + pad(d.getMinutes());
  const day = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
  const diff = Math.round((day(n) - day(d)) / 86400000);
  const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  if (diff === 0) return "Today " + time;
  if (diff === 1) return "Yesterday " + time;
  if (diff > 1 && diff < 7) return ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][d.getDay()];
  return d.getDate() + " " + months[d.getMonth()] + (d.getFullYear() === n.getFullYear() ? "" : " " + d.getFullYear());
}

// The clipboard as other apps read it: text/uri-list.
export function uriList(paths) {
  return paths.map(p => "file://" + clean(p).split("/").map(encodeURIComponent).join("/")).join("\r\n") + "\r\n";
}
export function parseUriList(text) {
  const out = [];
  for (const line of String(text || "").split(/\r?\n/)) {
    const l = line.trim();
    if (!l || l.startsWith("#")) continue;
    if (l.startsWith("file://")) { try { out.push(clean(decodeURIComponent(l.slice(7).replace(/^localhost/, "")))) } catch (e) {} }
    else if (l.startsWith("/")) out.push(clean(l));
  }
  return out;
}

// The helper prints one JSON object a line: progress lines, then the result.
export function lastJson(text) {
  const lines = String(text || "").trim().split("\n").reverse();
  for (const l of lines) { try { return JSON.parse(l) } catch (e) {} }
  return { error: "No answer from Files' helper." };
}
export function progressOf(line) {
  try {
    const o = JSON.parse(line);
    if (typeof o.progress === "number" && o.total > 0) return { fraction: Math.min(1, o.progress / o.total), file: String(o.file || "") };
  } catch (e) {}
  return null;
}

// The filter bar (Ctrl+I): names containing the text, any case.
export function filterRows(rows, text) {
  const t = String(text || "").trim().toLowerCase();
  return t ? rows.filter(r => r.name.toLowerCase().includes(t)) : rows;
}

// Folders first, then by the chosen column; names compared as people read them ("2" before "10").
const collator = typeof Intl !== "undefined" ? new Intl.Collator(undefined, { numeric: true, sensitivity: "base" }) : null;
function byName(a, b) { return collator ? collator.compare(a.name, b.name) : a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1 }
export function sortRows(rows, by, descending) {
  const key = {
    name: () => 0,
    modified: (a, b) => (a.modified || 0) - (b.modified || 0),
    size: (a, b) => (a.size || 0) - (b.size || 0),
    type: (a, b) => (ext(a.name) < ext(b.name) ? -1 : ext(a.name) > ext(b.name) ? 1 : 0),
  }[by] || (() => 0);
  const dir = descending ? -1 : 1;
  return rows.slice().sort((a, b) => {
    if (!!a.isDir !== !!b.isDir) return a.isDir ? -1 : 1;
    return dir * (key(a, b) || byName(a, b));
  });
}

// The helper's lists as rows: { name, path, isDir, size, modified, ... }.
export function trashRows(items) {
  return (items || []).map(i => ({ name: i.name, path: i.trashPath, isDir: !!i.isDir, size: 0,
                                   modified: Date.parse(i.deleted) || 0, from: i.from || "", trashName: i.name }));
}
export function pathRows(items, key) {
  return (items || []).map(i => {
    const p = typeof i === "string" ? i : i[key || "path"];
    return { name: baseName(p), path: p, isDir: !!(i && i.isDir), size: 0, modified: Date.parse(i && i.when) || 0, from: parent(p) };
  });
}

// Undo (Ctrl+Z): what the helper is asked to put things back. Entries are
// what was done: { op: "move"|"rename", pairs } | { op: "copy", paths }
// | { op: "trash", names } | { op: "make", path }.
export function undoPlan(entry) {
  if (!entry) return null;
  if ((entry.op === "move" || entry.op === "rename") && entry.pairs && entry.pairs.length)
    return { args: ["move-pairs"], stdin: JSON.stringify(entry.pairs.map(([a, b]) => [b, a]).reverse()), label: entry.op === "move" ? "Move" : "Rename" };
  if (entry.op === "copy" && entry.paths && entry.paths.length) return { args: ["trash", ...entry.paths], label: "Copy" };
  if (entry.op === "make" && entry.path) return { args: ["trash", entry.path], label: "New item" };
  if (entry.op === "trash") {
    const names = (entry.names || []).filter(Boolean);
    return names.length ? { args: ["restore", ...names], label: "Move to Trash" } : null;
  }
  return null;
}
// Turns a finished helper answer into the undo entry for it, or null.
export function undoEntry(op, result) {
  if (!result || result.error) return null;
  if ((op === "move" || op === "rename" || op === "bulk-rename") && result.pairs && result.pairs.length)
    return { op: op === "move" ? "move" : "rename", pairs: result.pairs };
  if (op === "copy" && result.pairs && result.pairs.length) return { op: "copy", paths: result.pairs.map(p => p[1]) };
  if (op === "duplicate" && result.done && result.done.length) return { op: "copy", paths: result.done };
  if (op === "trash") {
    const names = (result.trashed || []).map(t => t.name).filter(Boolean);
    return names.length ? { op: "trash", names } : null;
  }
  if ((op === "mkdir" || op === "newfile") && result.path) return { op: "make", path: result.path };
  return null;
}

// What a finished operation says, in the strip at the bottom.
export function doneText(op, result) {
  if (!result) return "";
  if (result.error) return result.error;
  const errs = result.errors || [];
  const n = x => x === 1 ? "1 item" : x + " items";
  let text = {
    copy: () => "Copied " + n((result.pairs || []).length) + ".",
    move: () => "Moved " + n((result.pairs || []).length) + ".",
    trash: () => "Moved " + n((result.trashed || []).length) + " to the Trash.",
    restore: () => "Put back " + n((result.restored || []).length) + ".",
    delete: () => "Deleted " + n((result.deleted || []).length) + " for good.",
    duplicate: () => "Duplicated " + n((result.done || []).length) + ".",
    "bulk-rename": () => "Renamed " + n((result.pairs || []).length) + ".",
    compress: () => "Made " + baseName(result.path || "") + ".",
    extract: () => "Extracted into " + baseName(result.path || "") + ".",
  }[op];
  text = text ? text() : "";
  if (errs.length) text = (text ? text + " " : "") + (errs.length === 1 ? errs[0] : errs.length + " could not be done: " + errs[0]);
  return text;
}

// The extension a rename keeps, as the helper splits it: ".tar.gz", ".jpg", none for ".bashrc".
export function splitExt(name) {
  const n = String(name || "");
  if (n.startsWith(".") && n.split(".").length === 2) return [n, ""];
  for (const d of [".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst"])
    if (n.toLowerCase().endsWith(d) && n.length > d.length) return [n.slice(0, -d.length), n.slice(-d.length)];
  const i = n.lastIndexOf(".");
  return i > 0 ? [n.slice(0, i), n.slice(i)] : [n, ""];
}

// Dolphin's bulk rename: one pattern for many, "#" for the number (the helper's pattern_names).
export function renamePreview(pattern, names) {
  const p = String(pattern || "").trim();
  if (!p || p.includes("/")) return [];
  const count = names.length;
  const hashes = Math.max(0, ...(p.match(/#+/g) || []).map(h => h.length));
  const width = hashes ? Math.max(hashes, String(count).length) : String(count).length;
  return names.map((n, i) => {
    const num = String(i + 1).padStart(width, "0");
    return (hashes ? p.replace(/#+/, num) : p + " " + num) + splitExt(n)[1];
  });
}

// The status bar.
export function statusText(count, selected, selectedBytes, free) {
  const items = count === 1 ? "1 item" : count + " items";
  const sel = selected > 0 ? (selected === 1 ? "1 selected" : selected + " selected") + (selectedBytes > 0 ? " (" + humanSize(selectedBytes) + ")" : "") : "";
  return [sel || items, free > 0 ? humanSize(free) + " free" : ""].filter(Boolean).join(" · ");
}

// What a drag does: Ctrl copies, Shift moves; otherwise move within a disk, copy onto another.
export function dropAction(ctrl, shift, sameDisk) {
  if (ctrl) return "copy";
  if (shift) return "move";
  return sameDisk ? "move" : "copy";
}

// Selection with the keyboard and mouse, as indexes into the shown list.
export function select(current, index, mode, anchor) {
  const set = new Set(current);
  if (mode === "toggle") { set.has(index) ? set.delete(index) : set.add(index); return [...set].sort((a, b) => a - b) }
  if (mode === "range" && anchor >= 0) {
    const [a, b] = anchor < index ? [anchor, index] : [index, anchor];
    for (let i = a; i <= b; i++) set.add(i);
    return [...set].sort((x, y) => x - y);
  }
  return [index];
}
// Moving the current item with the arrow keys in a grid of `columns`.
export function moveIndex(index, key, count, columns) {
  if (count <= 0) return -1;
  const step = { left: -1, right: 1, up: -columns, down: columns, home: -Infinity, end: Infinity }[key];
  if (step === undefined) return index;
  if (index < 0) return 0;
  return Math.max(0, Math.min(count - 1, step === -Infinity ? 0 : step === Infinity ? count - 1 : index + step));
}

// Saved state (~/.config/nexusos/files.json): tabs, the view, places added.
export const VIEWS = ["icons", "compact", "details"];
export const SORTS = ["name", "modified", "size", "type"];
export function session(raw, home) {
  let s = {};
  try { s = JSON.parse(raw || "{}") || {} } catch (e) {}
  const goodPath = p => typeof p === "string" && p.startsWith("/");
  const tabs = (Array.isArray(s.tabs) ? s.tabs : []).filter(t => t && goodPath(t.left)).slice(0, 12)
    .map(t => ({ left: clean(t.left), right: goodPath(t.right) ? clean(t.right) : "", split: !!t.split }));
  return {
    tabs: tabs.length ? tabs : [{ left: clean(home), right: "", split: false }],
    current: Math.min(Math.max(0, Number(s.current) || 0), Math.max(0, tabs.length - 1)),
    view: VIEWS.includes(s.view) ? s.view : "icons",
    sort: SORTS.includes(s.sort) ? s.sort : "name",
    descending: !!s.descending,
    zoom: Math.min(2, Math.max(0.6, Number(s.zoom) || 1)),
    hidden: !!s.hidden,
    sidebar: s.sidebar !== false,
    info: s.info !== false,
    places: (Array.isArray(s.places) ? s.places : []).filter(goodPath).map(clean).slice(0, 30),
  };
}

// The places in the sidebar, before those the person added.
export function places(home) {
  const h = clean(home);
  return [
    { label: "Home", path: h, icon: "home" },
    { label: "Recent", path: "recent:", icon: "recent" },
    { label: "Desktop", path: h + "/Desktop", icon: "desktop" },
    { label: "Documents", path: h + "/Documents", icon: "documents" },
    { label: "Downloads", path: h + "/Downloads", icon: "downloads" },
    { label: "Pictures", path: h + "/Pictures", icon: "pictures" },
    { label: "Music", path: h + "/Music", icon: "music" },
    { label: "Videos", path: h + "/Videos", icon: "videos" },
    { label: "Trash", path: "trash:", icon: "trash" },
  ];
}

export function fileUrl(path) { return "file://" + clean(path).split("/").map(encodeURIComponent).join("/") }

// "Find or ask…": a few words find names here; a question goes to Nexus.
export function isQuestion(text) {
  const t = String(text || "").trim();
  if (!t) return false;
  if (t.endsWith("?")) return true;
  if (/^(what|where|which|who|why|how|when|show|find me|can|could|is|are|do|does|tidy|summari[sz]e|organi[sz]e)\b/i.test(t)) return true;
  return t.split(/\s+/).length >= 4;
}
