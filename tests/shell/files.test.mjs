import { test } from "node:test";
import assert from "node:assert/strict";
import * as F from "./files.mjs";

const HOME = "/home/ada";

test("paths are cleaned, joined and split", () => {
  assert.equal(F.clean("//home/ada/./Documents/../Music/"), "/home/ada/Music");
  assert.equal(F.clean("/.."), "/");
  assert.equal(F.join("/home/ada", "a b.txt"), "/home/ada/a b.txt");
  assert.equal(F.parent("/home/ada"), "/home");
  assert.equal(F.parent("/home"), "/");
  assert.equal(F.parent("/"), "/");
  assert.equal(F.baseName("/home/ada/x.tar.gz"), "x.tar.gz");
});

test("the location bar takes ~, relative names and file URLs", () => {
  assert.equal(F.fromInput("~/Documents", "/tmp", HOME), "/home/ada/Documents");
  assert.equal(F.fromInput("~", "/tmp", HOME), HOME);
  assert.equal(F.fromInput("Music", HOME, HOME), "/home/ada/Music");
  assert.equal(F.fromInput("file:///home/ada/My%20Files", "/", HOME), "/home/ada/My Files");
  assert.equal(F.fromInput("  ", "/", HOME), "");
});

test("breadcrumbs start at Home inside it, at / outside", () => {
  assert.deepEqual(F.crumbs("/home/ada/Documents/Work", HOME).map(c => c.label), ["Home", "Documents", "Work"]);
  assert.equal(F.crumbs("/home/ada/Documents/Work", HOME)[2].path, "/home/ada/Documents/Work");
  assert.deepEqual(F.crumbs("/etc/nixos", HOME).map(c => c.label), ["/", "etc", "nixos"]);
  assert.deepEqual(F.crumbs("/home/adam", HOME).map(c => c.label), ["/", "home", "adam"]);
});

test("sizes read as people say them", () => {
  assert.equal(F.humanSize(1), "1 byte");
  assert.equal(F.humanSize(999), "999 bytes");
  assert.equal(F.humanSize(1500), "1.5 KB");
  assert.equal(F.humanSize(25_000_000), "25 MB");
  assert.equal(F.humanSize(3_200_000_000), "3.2 GB");
});

test("kinds come from the extension", () => {
  assert.equal(F.kindOf("Photos", true).kind, "folder");
  assert.equal(F.kindOf("IMG_01.JPG").kind, "image");
  assert.equal(F.kindOf("IMG_01.JPG").label, "Image (JPG)");
  assert.equal(F.kindOf("budget.xlsx").kind, "sheet");
  assert.equal(F.kindOf("backup.tar.gz").kind, "archive");
  assert.equal(F.kindOf(".bashrc").kind, "other");
  assert.equal(F.kindOf("README").label, "File");
  assert.ok(F.isImage("a.png"));
  assert.ok(!F.isImage("a.heic"));
  for (const k of ["folder", "image", "pdf", "code", "other"]) assert.equal(F.KIND_COLOURS[k].length, 2);
});

test("special folders under home", () => {
  assert.equal(F.specialFolder(HOME, HOME), "home");
  assert.equal(F.specialFolder("/home/ada/Downloads", HOME), "downloads");
  assert.equal(F.specialFolder("/home/ada/Work/Downloads", HOME), "");
});

test("dates are relative when near", () => {
  const now = new Date(2026, 10, 30, 12, 0).getTime();
  assert.equal(F.dateLabel(new Date(2026, 10, 30, 9, 5).getTime(), now), "Today 09:05");
  assert.equal(F.dateLabel(new Date(2026, 10, 29, 23, 59).getTime(), now), "Yesterday 23:59");
  assert.equal(F.dateLabel(new Date(2026, 10, 26, 8, 0).getTime(), now), "Thursday");
  assert.equal(F.dateLabel(new Date(2026, 2, 3).getTime(), now), "3 Mar");
  assert.equal(F.dateLabel(new Date(2024, 2, 3).getTime(), now), "3 Mar 2024");
  assert.equal(F.dateLabel(NaN, now), "");
});

test("the clipboard is a uri-list both ways", () => {
  const text = F.uriList(["/home/ada/a b.txt", "/home/ada/ü#1"]);
  assert.equal(text, "file:///home/ada/a%20b.txt\r\nfile:///home/ada/%C3%BC%231\r\n");
  assert.deepEqual(F.parseUriList(text), ["/home/ada/a b.txt", "/home/ada/ü#1"]);
  assert.deepEqual(F.parseUriList("# comment\nfile://localhost/etc/hosts\n/tmp/x\nhttps://example.com\n"), ["/etc/hosts", "/tmp/x"]);
});

test("the helper's answer and progress lines", () => {
  const out = '{"progress": 1, "total": 4, "file": "a"}\n{"done": 4, "pairs": [], "errors": []}\n';
  assert.equal(F.lastJson(out).done, 4);
  assert.ok(F.lastJson("").error);
  assert.deepEqual(F.progressOf('{"progress": 1, "total": 4, "file": "a"}'), { fraction: 0.25, file: "a" });
  assert.equal(F.progressOf('{"done": 1}'), null);
  assert.equal(F.progressOf("junk"), null);
});

test("filter, status bar and drop action", () => {
  assert.equal(F.statusText(12, 0, 0, 0), "12 items");
  assert.equal(F.statusText(1, 0, 0, 5_000_000_000), "1 item · 5.0 GB free");
  assert.equal(F.statusText(12, 3, 2_000_000, 0), "3 selected (2.0 MB)");
  assert.equal(F.dropAction(false, false, true), "move");
  assert.equal(F.dropAction(false, false, false), "copy");
  assert.equal(F.dropAction(true, false, true), "copy");
  assert.equal(F.dropAction(false, true, false), "move");
});

test("selection with clicks and arrow keys", () => {
  assert.deepEqual(F.select([1, 2], 5, "only", -1), [5]);
  assert.deepEqual(F.select([1, 2], 2, "toggle", -1), [1]);
  assert.deepEqual(F.select([1], 4, "range", 2), [1, 2, 3, 4]);
  assert.deepEqual(F.select([], 0, "range", 3), [0, 1, 2, 3]);
  assert.equal(F.moveIndex(5, "down", 20, 4), 9);
  assert.equal(F.moveIndex(18, "down", 20, 4), 19);
  assert.equal(F.moveIndex(1, "up", 20, 4), 0);
  assert.equal(F.moveIndex(7, "end", 20, 4), 19);
  assert.equal(F.moveIndex(-1, "right", 20, 4), 0);
  assert.equal(F.moveIndex(3, "left", 0, 4), -1);
});

test("the saved session is checked before use", () => {
  const s = F.session("", HOME);
  assert.deepEqual(s.tabs, [{ left: HOME, right: "", split: false }]);
  assert.equal(s.view, "icons");
  assert.ok(s.sidebar && s.info && !s.hidden);
  const t = F.session(JSON.stringify({ tabs: [{ left: "/etc/", right: "/tmp", split: true }, { left: "relative" }],
                                       current: 9, view: "details", sort: "size", zoom: 9, hidden: true, info: false,
                                       places: ["/srv", 3, "x"] }), HOME);
  assert.deepEqual(t.tabs, [{ left: "/etc", right: "/tmp", split: true }]);
  assert.equal(t.current, 0);
  assert.equal(t.view, "details");
  assert.equal(t.sort, "size");
  assert.equal(t.zoom, 2);
  assert.ok(t.hidden && !t.info);
  assert.deepEqual(t.places, ["/srv"]);
  assert.equal(F.session("{bad", HOME).view, "icons");
});

test("the places", () => {
  const p = F.places(HOME);
  assert.equal(p[0].path, HOME);
  assert.ok(p.some(x => x.path === "trash:"));
  assert.ok(p.some(x => x.path === "recent:"));
});

test("filter and sort keep folders first", () => {
  const rows = [
    { name: "b10.txt", isDir: false, size: 5, modified: 3 }, { name: "b2.txt", isDir: false, size: 50, modified: 1 },
    { name: "Zed", isDir: true, size: 0, modified: 2 }, { name: "alpha.PDF", isDir: false, size: 1, modified: 9 },
  ];
  assert.deepEqual(F.sortRows(rows, "name", false).map(r => r.name), ["Zed", "alpha.PDF", "b2.txt", "b10.txt"]);
  assert.deepEqual(F.sortRows(rows, "size", true).map(r => r.name), ["Zed", "b2.txt", "b10.txt", "alpha.PDF"]);
  assert.deepEqual(F.sortRows(rows, "modified", false).map(r => r.name), ["Zed", "b2.txt", "b10.txt", "alpha.PDF"]);
  assert.deepEqual(F.sortRows(rows, "type", false).map(r => r.name), ["Zed", "alpha.PDF", "b2.txt", "b10.txt"]);
  assert.deepEqual(F.filterRows(rows, " B1").map(r => r.name), ["b10.txt"]);
  assert.equal(F.filterRows(rows, "").length, 4);
});

test("trash, recent and search answers become rows", () => {
  const t = F.trashRows([{ name: "a (2).txt", trashPath: "/h/.local/share/Trash/files/a (2).txt", from: "/h/a.txt", deleted: "2026-11-30T10:00:00", isDir: false }]);
  assert.equal(t[0].trashName, "a (2).txt");
  assert.equal(t[0].from, "/h/a.txt");
  assert.ok(t[0].modified > 0);
  const r = F.pathRows([{ path: "/h/Docs/x.pdf", when: "2026-11-30T10:00:00Z" }]);
  assert.deepEqual([r[0].name, r[0].from], ["x.pdf", "/h/Docs"]);
  assert.equal(F.pathRows(["/h/y"])[0].name, "y");
});

test("undo puts things back", () => {
  const move = F.undoEntry("move", { pairs: [["/a/x", "/b/x"], ["/a/y", "/b/y (2)"]] });
  assert.deepEqual(move, { op: "move", pairs: [["/a/x", "/b/x"], ["/a/y", "/b/y (2)"]] });
  const plan = F.undoPlan(move);
  assert.deepEqual(plan.args, ["move-pairs"]);
  assert.deepEqual(JSON.parse(plan.stdin), [["/b/y (2)", "/a/y"], ["/b/x", "/a/x"]]);
  assert.deepEqual(F.undoPlan(F.undoEntry("copy", { pairs: [["/a/x", "/b/x"]] })).args, ["trash", "/b/x"]);
  assert.deepEqual(F.undoPlan(F.undoEntry("trash", { trashed: [{ path: "/a/x", name: "x" }, { path: "/usb/y", name: null }] })).args, ["restore", "x"]);
  assert.equal(F.undoEntry("trash", { trashed: [{ path: "/usb/y", name: null }] }), null);
  assert.deepEqual(F.undoPlan(F.undoEntry("mkdir", { path: "/a/New folder" })).args, ["trash", "/a/New folder"]);
  assert.equal(F.undoEntry("rename", { pairs: [] }), null);
  assert.equal(F.undoEntry("copy", { error: "x" }), null);
  assert.equal(F.undoPlan(null), null);
});

test("finished operations are said plainly", () => {
  assert.equal(F.doneText("copy", { pairs: [[1, 2]], errors: [] }), "Copied 1 item.");
  assert.equal(F.doneText("trash", { trashed: [{}, {}], errors: [] }), "Moved 2 items to the Trash.");
  assert.equal(F.doneText("move", { pairs: [], errors: ["a: Permission denied"] }), "Moved 0 items. a: Permission denied");
  assert.equal(F.doneText("copy", { error: "Nope." }), "Nope.");
});

test("bulk rename previews what the helper does", () => {
  assert.deepEqual(F.renamePreview("Holiday #", ["a.jpg", "b.JPG", "c"]), ["Holiday 1.jpg", "Holiday 2.JPG", "Holiday 3"]);
  assert.deepEqual(F.renamePreview("Scan ##", ["x.pdf"]), ["Scan 01.pdf"]);
  assert.deepEqual(F.renamePreview("Back", ["a.tar.gz", ".bashrc"]), ["Back 1.tar.gz", "Back 2"]);
  assert.equal(F.renamePreview("Day #", new Array(12).fill("p.png"))[0], "Day 01.png");
  assert.deepEqual(F.renamePreview("a/b", ["x"]), []);
  assert.deepEqual(F.splitExt("photo.jpeg"), ["photo", ".jpeg"]);
});

test("questions go to Nexus, names are searched", () => {
  assert.ok(F.isQuestion("where are my tax forms?"));
  assert.ok(F.isQuestion("invoices from March last year"));
  assert.ok(F.isQuestion("Show photos from Cornwall"));
  assert.ok(!F.isQuestion("invoice"));
  assert.ok(!F.isQuestion("report 2026"));
  assert.ok(!F.isQuestion(""));
  assert.equal(F.fileUrl("/a b/c#"), "file:///a%20b/c%23");
});
