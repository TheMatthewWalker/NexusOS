import QtQuick
import Quickshell
import Quickshell.Io
import "settings"
import "files"
import "lib/files.mjs" as F

// Files: NexusOS's file manager (design: the Files mock-up, glass with a
// sidebar, breadcrumb, "Find or ask…", tiles and an info panel), with what
// makes Dolphin quick to work in: tabs (Ctrl+T), split view (F3) with
// dragging between the two sides, icons/compact/details views (Ctrl+1/2/3)
// and zoom, an editable location (Ctrl+L), a filter (Ctrl+I), hidden files
// (Ctrl+H), cut/copy/paste that other apps understand, undo (Ctrl+Z), the
// Trash with Put back, bulk rename, archives, drives, a terminal here (F4),
// and a session that comes back as it was left.
// The work on files is nexus-files-helper (scripts/desktop/nexus_files.py),
// as the person; the logic is lib/files.mjs. Opened with Super+E, or
// `nexus-shell-ipc call files open <path>` (folders opened from other apps).
NexusWindow {
    id: win
    property var theme
    property var bridge
    signal askNexus(string text)
    signal useAsWallpaper(string path)
    title: I18n.t("Files")
    visible: false
    implicitWidth: 1240; implicitHeight: 800
    minimumSize: Qt.size(760, 480)
    color: "#05071A"

    readonly property string home: Quickshell.env("HOME") || "/"
    readonly property var helper: (Quickshell.env("NEXUS_FILES_HELPER") || "nexus-files-helper").split(" ")
    readonly property string hyprctl: Quickshell.env("NEXUS_HYPRCTL") || "hyprctl"
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")) + "/nexusos"

    // The view, shared by every tab, and remembered.
    property string view: "icons"
    property real zoom: 1
    property string sort: "name"
    property bool descending: false
    property bool hidden: false
    property bool sidebarOn: true
    property bool infoOn: true
    property var places: []
    property var drives: []

    property int current: 0
    property var activeTab: null
    readonly property var activePane: activeTab ? activeTab.activePane : null
    property var clip: ({ paths: [], cut: false })
    property var cutMap: ({})
    property var undoStack: []
    property var jobs: []
    property string notice: ""
    property bool editingLocation: false

    function open(path) {
        if (visible) Quickshell.execDetached([hyprctl, "dispatch", "focuswindow", "title:^(Files)$"]);
        visible = true;
        const p = path ? F.fromInput(path, home, home) : "";
        if (p && activePane && p !== activePane.path) {
            if (activePane.path === home && activePane.back.length === 0 && tabModel.count === 1) activePane.go(p);
            else newTab(p);
        }
        drivesProc.exec(helper.concat(["drives"]));
        Qt.callLater(() => { if (win.activePane) win.activePane.forceActiveFocus() });
    }

    // ---- Session (~/.config/nexusos/files.json) ----
    FileView { id: sessionFile; path: win.configDir + "/files.json"; blockLoading: true; printErrors: false }
    function restoreSession() {
        let raw = "";
        try { raw = sessionFile.text() } catch (e) {}
        const s = F.session(raw, home);
        view = s.view; zoom = s.zoom; sort = s.sort; descending = s.descending; hidden = s.hidden;
        sidebarOn = s.sidebar; infoOn = s.info; places = s.places;
        tabModel.clear();
        for (const t of s.tabs) tabModel.append({ leftPath: t.left, rightPath: t.right || t.left, splitOn: t.split, title: "" });
        current = s.current;
    }
    function save() { saveTimer.restart() }
    Timer {
        id: saveTimer
        interval: 800
        onTriggered: {
            const tabs = [];
            for (let i = 0; i < tabsRepeater.count; i++) {
                const t = tabsRepeater.itemAt(i);
                if (!t) continue;
                const real = p => p.mode === "folder" ? p.path : win.home;
                tabs.push({ left: real(t.leftPane), right: real(t.rightPane), split: t.split });
            }
            sessionFile.setText(JSON.stringify({ tabs: tabs, current: win.current, view: win.view, sort: win.sort, descending: win.descending,
                                                 zoom: win.zoom, hidden: win.hidden, sidebar: win.sidebarOn, info: win.infoOn, places: win.places }, null, 1));
        }
    }
    Component.onCompleted: restoreSession()
    onViewChanged: save()
    onZoomChanged: save()
    onHiddenChanged: save()
    onSidebarOnChanged: save()
    onInfoOnChanged: save()
    onCurrentChanged: save()

    // ---- Tabs ----
    ListModel { id: tabModel }
    function newTab(path) {
        const p = path || (activePane && activePane.mode === "folder" ? activePane.path : home);
        tabModel.insert(current + 1, { leftPath: p, rightPath: p, splitOn: false, title: "" });
        current = current + 1;
        save();
    }
    function closeTab(i) {
        if (tabModel.count <= 1) { win.visible = false; return }
        const idx = i === undefined ? current : i;
        tabModel.remove(idx);
        if (current >= tabModel.count) current = tabModel.count - 1;
        else if (idx < current) current = current - 1;
        win.activeTab = tabsRepeater.itemAt(current);
        save();
    }
    function cycleTab(step) { current = (current + step + tabModel.count) % tabModel.count }
    function toggleSplit() {
        if (!activeTab) return;
        activeTab.split = !activeTab.split;
        if (activeTab.split) {
            if (activeTab.rightPane.path !== activeTab.leftPane.path && activeTab.rightPane.back.length === 0) activeTab.rightPane.go(activeTab.leftPane.path);
            activeTab.side = 1; activeTab.rightPane.forceActiveFocus();
        } else { activeTab.side = 0; activeTab.leftPane.forceActiveFocus() }
        save();
    }
    function setZoom(z) { zoom = Math.round(Math.min(2, Math.max(0.6, z)) * 10) / 10 }

    // ---- Work on files: the helper, one process a job ----
    Component {
        id: jobComponent
        Process {
            id: job
            property string op
            property string label
            property bool long: false
            property var opts: ({})
            property string stdinText: ""
            property real fraction: 0
            property string file: ""
            property string last: ""
            stdinEnabled: stdinText !== ""
            stdout: SplitParser {
                onRead: line => {
                    const p = F.progressOf(line);
                    if (p) { job.fraction = p.fraction; job.file = p.file } else if (line.trim()) job.last = line;
                }
            }
            onStarted: if (stdinText) { write(stdinText); stdinEnabled = false }
            onExited: code => win.finished(job, code)
        }
    }
    readonly property var longOps: ["copy", "move", "delete", "compress", "extract", "duplicate", "move-pairs"]
    readonly property var opLabels: ({ copy: "Copying", move: "Moving", delete: "Deleting", compress: "Compressing", extract: "Extracting",
                                       duplicate: "Duplicating", "move-pairs": "Putting back", trash: "Moving to the Trash" })
    function run(op, args, opts) {
        const o = opts || {};
        const job = jobComponent.createObject(win, { op: op, opts: o, long: longOps.includes(op), stdinText: o.stdin || "",
                                                     label: o.label || I18n.t(opLabels[op] || "Working") });
        jobs = jobs.concat([job]);
        job.exec(helper.concat([op]).concat(args));
        return job;
    }
    function finished(job, code) {
        const result = F.lastJson(job.last);
        jobs = jobs.filter(j => j !== job);
        if (job.opts.quiet !== true) {
            const text = F.doneText(job.op, result);
            if (text) notice = (job.opts.undo ? I18n.t("Undone.") + " " : "") + text;
            else if (result.error) notice = result.error;
        }
        if (!job.opts.undo) {
            const entry = F.undoEntry(job.op, result);
            if (entry) undoStack = undoStack.concat([entry]).slice(-30);
        }
        if (result.path && activePane && F.parent(result.path) === activePane.path) activePane.selectPath(result.path);
        if (result.pairs && result.pairs.length === 1 && activePane) activePane.selectPath(result.pairs[0][1]);
        // The Trash, Recent and search lists are not watched: read them again.
        forEachPane(p => { if (p.mode !== "folder") p.reload() });
        if (job.opts.then) job.opts.then(result);
        job.destroy();
    }
    function forEachPane(fn) {
        for (let i = 0; i < tabsRepeater.count; i++) {
            const t = tabsRepeater.itemAt(i);
            if (t) { fn(t.leftPane); if (t.split) fn(t.rightPane) }
        }
    }

    // ---- What the keys and menus do ----
    function targets() { return activePane ? activePane.targets() : [] }
    function here() { return activePane && activePane.mode === "folder" ? activePane.path : "" }
    function openFiles(paths) {
        for (const p of paths) Quickshell.execDetached(["xdg-open", p]);
    }
    function openSelection() {
        if (!activePane) return;
        const rows = activePane.selectedRows.length ? activePane.selectedRows : activePane.currentRow ? [activePane.currentRow] : [];
        if (rows.length === 1 && rows[0].isDir) activePane.open(rows[0], false);
        else rows.forEach(r => r.isDir ? newTab(r.path) : openFiles([r.path]));
    }
    function copy(cut) {
        const paths = targets();
        if (!paths.length) return;
        clip = { paths: paths, cut: cut };
        const m = {};
        if (cut) for (const p of paths) m[p] = true;
        cutMap = m;
        Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", "--", F.uriList(paths)]);
        notice = (cut ? I18n.t("Cut") : I18n.t("Copied")) + " " + (paths.length === 1 ? F.baseName(paths[0]) : paths.length + " " + I18n.t("items"))
                 + ". " + I18n.t("Paste with Ctrl+V.");
    }
    function paste(into) {
        const dest = into || here();
        if (!dest) { notice = I18n.t("Open a folder to paste into."); return }
        pasteProc.dest = dest;
        pasteProc.exec(["wl-paste", "--no-newline", "--type", "text/uri-list"]);
        pasteFallback.restart();
    }
    Timer { id: pasteFallback; interval: 1500; onTriggered: if (pasteProc.dest) win.pastePaths([], pasteProc.dest) }
    Process {
        id: pasteProc
        property string dest: ""
        stdout: StdioCollector { onStreamFinished: { pasteFallback.stop(); if (pasteProc.dest) win.pastePaths(F.parseUriList(text), pasteProc.dest) } }
    }
    function pastePaths(fromClipboard, dest) {
        pasteProc.dest = "";
        const same = fromClipboard.length === clip.paths.length && fromClipboard.every(p => clip.paths.includes(p));
        const paths = fromClipboard.length ? fromClipboard : clip.paths;
        if (!paths.length) { notice = I18n.t("Nothing to paste: copy some files first."); return }
        const cut = clip.cut && (same || !fromClipboard.length);
        run(cut ? "move" : "copy", [dest].concat(paths));
        if (cut) { clip = { paths: [], cut: false }; cutMap = ({}) }
    }
    function mountOf(p) {
        let best = "/";
        for (const d of drives) if (d.mount && (p === d.mount || p.startsWith(d.mount + "/")) && d.mount.length > best.length) best = d.mount;
        return best;
    }
    function dropInto(paths, dest, action) {
        if (dest === "trash:") { run("trash", paths); return }
        const same = paths.every(p => mountOf(p) === mountOf(dest));
        const op = action === "copy" ? "copy" : F.dropAction(false, false, same);
        const moving = paths.filter(p => F.parent(p) !== dest && p !== dest);
        if (moving.length) run(op, [dest].concat(moving));
    }
    function trash() {
        if (!activePane) return;
        if (activePane.mode === "trash") { deleteForever(); return }
        const paths = targets();
        if (paths.length) run("trash", paths);
    }
    function deleteForever() {
        const paths = targets();
        if (!paths.length) return;
        dialog.ask({ title: paths.length === 1 ? "Delete “" + F.baseName(paths[0]) + "” for good?" : "Delete " + paths.length + " items for good?",
                     message: I18n.t("This cannot be undone. Move to the Trash (Del) if you might want it back."),
                     confirm: "Delete", danger: true, accept: () => win.run("delete", paths) });
    }
    function emptyTrash() {
        dialog.ask({ title: "Empty the Trash?", message: I18n.t("Everything in the Trash is deleted for good."), confirm: "Empty Trash",
                     danger: true, accept: () => win.run("empty-trash", []) });
    }
    function restore(paths) {
        const names = (paths || targets()).map(p => F.baseName(p));
        if (names.length) run("restore", names);
    }
    function rename() {
        if (!activePane || activePane.mode === "trash") return;
        const paths = targets();
        if (paths.length === 1) {
            dialog.ask({ title: "Rename", text: F.baseName(paths[0]), selectStem: true, confirm: "Rename",
                         accept: name => { if (name !== F.baseName(paths[0])) win.run("rename", [paths[0], name]) } });
        } else if (paths.length > 1) {
            dialog.ask({ title: "Rename " + paths.length + " items", text: "Item #", bulkNames: paths.map(p => F.baseName(p)), confirm: "Rename",
                         accept: pattern => win.run("bulk-rename", [pattern].concat(paths)) });
        }
    }
    function newItem(kind) {
        const dir = here();
        if (!dir) return;
        dialog.ask({ title: kind === "mkdir" ? "New folder" : "New file", text: kind === "mkdir" ? I18n.t("New folder") : I18n.t("Untitled.txt"),
                     selectStem: kind !== "mkdir", confirm: "Create", accept: name => win.run(kind, [dir, name]) });
    }
    function duplicate() { const p = targets(); if (p.length && here()) run("duplicate", p) }
    function compress() {
        const paths = targets(), dir = here();
        if (!paths.length || !dir) return;
        const suggested = paths.length === 1 ? F.splitExt(F.baseName(paths[0]))[0] + ".zip" : I18n.t("Archive") + ".zip";
        dialog.ask({ title: "Compress to a zip", text: suggested, selectStem: true, confirm: "Compress",
                     accept: name => win.run("compress", [F.join(dir, name.toLowerCase().endsWith(".zip") ? name : name + ".zip")].concat(paths)) });
    }
    function extract() { for (const p of targets()) if (F.kindOf(p, false).kind === "archive") run("extract", [p]) }
    function undo() {
        if (!undoStack.length) { notice = I18n.t("Nothing to undo."); return }
        const entry = undoStack[undoStack.length - 1];
        undoStack = undoStack.slice(0, -1);
        const plan = F.undoPlan(entry);
        if (plan) run(plan.args[0], plan.args.slice(1), { stdin: plan.stdin, undo: true, label: I18n.t("Undoing") + " " + I18n.t(plan.label) });
    }
    function terminalHere(dir) {
        const d = dir || here() || home;
        Quickshell.execDetached(["sh", "-c", 'cd "$1" && exec "${TERMINAL:-kitty}"', "sh", d]);
    }
    function copyPaths(paths) {
        Quickshell.execDetached(["wl-copy", "--", paths.join("\n")]);
        notice = I18n.t("Copied the path.");
    }
    function addPlace(path) {
        const p = path || here();
        if (!p || places.includes(p) || F.places(home).some(x => x.path === p)) return;
        places = places.concat([p]); save();
        notice = I18n.t("Added to Places.");
    }
    function removePlace(path) { places = places.filter(p => p !== path); save() }
    function properties() {
        infoOn = true;
        Qt.callLater(() => info.measure());
    }
    function chooseView(v) { view = v }
    function openWith(path, x, y) {
        appsProc.target = path; appsProc.at = Qt.point(x, y);
        appsProc.exec(helper.concat(["apps-for", path]));
    }
    Process {
        id: appsProc
        property string target
        property point at
        stdout: StdioCollector {
            onStreamFinished: {
                const r = F.lastJson(text);
                const apps = (r.apps || []).map(a => ({ label: a.name + (a.default ? "  (" + I18n.t("default") + ")" : ""),
                                                        run: () => win.run("launch", [a.id, appsProc.target], { quiet: true }) }));
                if (!apps.length) { win.notice = I18n.t("No app here opens this kind of file. Get one from Apps."); return }
                menu.show(appsProc.at.x, appsProc.at.y, apps);
            }
        }
    }

    // ---- Drives ----
    Process { id: drivesProc; stdout: StdioCollector { onStreamFinished: { const r = F.lastJson(text); if (r.drives) win.drives = r.drives } } }
    Timer { interval: 4000; repeat: true; running: win.visible; onTriggered: drivesProc.exec(win.helper.concat(["drives"])) }
    function openDrive(d, newTabToo) {
        if (d.mount) { newTabToo ? newTab(d.mount) : activePane.go(d.mount); return }
        run("mount", [d.device], { quiet: true, then: r => {
            if (r.error) { win.notice = r.error; return }
            drivesProc.exec(win.helper.concat(["drives"]));
            if (r.mount) win.activePane.go(r.mount);
        } });
    }
    function ejectDrive(d) {
        forEachPane(p => { if (p.mode === "folder" && (p.path === d.mount || p.path.startsWith(d.mount + "/"))) p.go(home) });
        const how = !d.device ? ["unmount-path", d.mount] : [d.removable ? "eject" : "unmount", d.device];
        run(how[0], [how[1]], { quiet: true, then: r => {
            win.notice = r.error ? r.error : d.label + " " + I18n.t("can be removed now.");
            drivesProc.exec(win.helper.concat(["drives"]));
        } });
    }

    // ---- The right-click menu ----
    function showMenu(pane, row, x, y) {
        const items = [];
        const add = (label, shortcut, fn, extra) => items.push(Object.assign({ label: I18n.t(label), shortcut: shortcut, run: fn }, extra || {}));
        const sep = () => { if (items.length && !items[items.length - 1].separator) items.push({ separator: true }) };
        const sel = pane.targets();
        if (pane.mode === "trash") {
            if (row) { add("Put back", "", () => restore()); add("Delete for good", "Del", () => deleteForever(), { danger: true }); sep() }
            add("Empty Trash", "", () => emptyTrash(), { danger: true, enabled: pane.rows.length > 0 });
        } else if (row) {
            const many = sel.length > 1;
            add(many ? "Open " + sel.length + " items" : "Open", "Enter", () => openSelection());
            if (!many && row.isDir) { add("Open in new tab", "Middle-click", () => newTab(row.path)); add("Open in split view", "", () => { if (!activeTab.split) toggleSplit(); activeTab.rightPane.go(row.path) }) }
            if (!many && !row.isDir) add("Open with…", "", () => openWith(row.path, x, y));
            if (pane.mode !== "folder") add("Show in its folder", "", () => { pane.go(F.parent(row.path)); pane.selectPath(row.path) });
            sep();
            add("Cut", "Ctrl+X", () => copy(true));
            add("Copy", "Ctrl+C", () => copy(false));
            if (!many && row.isDir && clip.paths.length) add("Paste into this folder", "", () => paste(row.path));
            add("Duplicate", "Ctrl+D", () => duplicate(), { enabled: pane.mode === "folder" });
            add(many ? "Rename " + sel.length + " items…" : "Rename…", "F2", () => rename());
            add("Move to Trash", "Del", () => trash());
            add("Delete for good", "Shift+Del", () => deleteForever(), { danger: true });
            sep();
            add("Compress to zip…", "", () => compress(), { enabled: pane.mode === "folder" });
            if (sel.some(p => F.kindOf(p, false).kind === "archive")) add("Extract here", "", () => extract());
            sep();
            add(many ? "Copy paths" : "Copy path", "", () => copyPaths(sel));
            if (!many && row.isDir) { add("Open terminal here", "", () => terminalHere(row.path)); add("Add to Places", "", () => addPlace(row.path)) }
            if (!many && F.isImage(row.name)) add("Use as wallpaper", "", () => useAsWallpaper(row.path));
            add("Ask Nexus about " + (many ? "these" : "this"), "", () => askNexus("Tell me about " + sel.join(", ")));
            add("Properties", "Alt+Enter", () => properties());
        } else {
            if (pane.mode === "folder") {
                add("New folder…", "Ctrl+Shift+N", () => newItem("mkdir"));
                add("New file…", "", () => newItem("newfile"));
                add("Paste", "Ctrl+V", () => paste(), { enabled: true });
                sep();
            }
            add("Select all", "Ctrl+A", () => pane.selectAll());
            add((hidden ? "✓ " : "") + I18n.t("Show hidden files"), "Ctrl+H", () => { hidden = !hidden });
            add((view === "icons" ? "✓ " : "") + I18n.t("Icons"), "Ctrl+1", () => chooseView("icons"));
            add((view === "compact" ? "✓ " : "") + I18n.t("Compact"), "Ctrl+2", () => chooseView("compact"));
            add((view === "details" ? "✓ " : "") + I18n.t("Details"), "Ctrl+3", () => chooseView("details"));
            sep();
            if (pane.mode === "folder") { add("Open terminal here", "F4", () => terminalHere()); add("Add to Places", "Ctrl+B", () => addPlace()) }
            add("Reload", "F5", () => pane.reload());
        }
        const local = win.contentItem.mapFromItem(null, x, y);
        menu.show(local.x, local.y, items);
    }

    // ---- Keys (as in Dolphin) ----
    component Key: Shortcut { context: Qt.WindowShortcut; enabled: win.visible && !dialog.visible && !menu.visible }
    Key { sequence: "Ctrl+T"; onActivated: win.newTab() }
    Key { sequence: "Ctrl+W"; onActivated: win.closeTab() }
    Key { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: win.cycleTab(1) }
    Key { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; onActivated: win.cycleTab(-1) }
    Key { sequence: "F3"; onActivated: win.toggleSplit() }
    Key { sequence: "F9"; onActivated: win.sidebarOn = !win.sidebarOn }
    Key { sequence: "F11"; onActivated: win.infoOn = !win.infoOn }
    Key { sequence: "F4"; onActivated: win.terminalHere() }
    Key { sequences: ["F5", "Ctrl+R"]; onActivated: if (win.activePane) win.activePane.reload() }
    Key { sequence: "F2"; onActivated: win.rename() }
    Key { sequence: "Del"; onActivated: win.trash() }
    Key { sequence: "Shift+Del"; onActivated: win.deleteForever() }
    Key { sequence: "Ctrl+Z"; onActivated: win.undo() }
    Key { sequence: "Ctrl+C"; onActivated: win.copy(false) }
    Key { sequence: "Ctrl+X"; onActivated: win.copy(true) }
    Key { sequence: "Ctrl+V"; onActivated: win.paste() }
    Key { sequence: "Ctrl+A"; onActivated: if (win.activePane) win.activePane.selectAll() }
    Key { sequence: "Ctrl+Shift+A"; onActivated: if (win.activePane) win.activePane.invertSelection() }
    Key { sequences: ["Ctrl+H", "Alt+."]; onActivated: win.hidden = !win.hidden }
    Key { sequence: "Ctrl+I"; onActivated: { filterBar.shown = true; filterInput.forceActiveFocus() } }
    Key { sequences: ["Ctrl+L", "Alt+D"]; onActivated: win.editLocation() }
    Key { sequence: "Ctrl+F"; onActivated: findInput.forceActiveFocus() }
    Key { sequence: "Ctrl+Shift+N"; onActivated: win.newItem("mkdir") }
    Key { sequence: "Ctrl+D"; onActivated: win.duplicate() }
    Key { sequence: "Ctrl+B"; onActivated: win.addPlace() }
    Key { sequence: "Ctrl+1"; onActivated: win.view = "icons" }
    Key { sequence: "Ctrl+2"; onActivated: win.view = "compact" }
    Key { sequence: "Ctrl+3"; onActivated: win.view = "details" }
    Key { sequences: ["Ctrl++", "Ctrl+="]; onActivated: win.setZoom(win.zoom + 0.1) }
    Key { sequence: "Ctrl+-"; onActivated: win.setZoom(win.zoom - 0.1) }
    Key { sequence: "Ctrl+0"; onActivated: win.setZoom(1) }
    Key { sequence: "Alt+Left"; onActivated: if (win.activePane) win.activePane.goBack() }
    Key { sequence: "Alt+Right"; onActivated: if (win.activePane) win.activePane.goForward() }
    Key { sequence: "Alt+Up"; onActivated: if (win.activePane) win.activePane.goUp() }
    Key { sequence: "Alt+Home"; onActivated: if (win.activePane) win.activePane.go(win.home) }
    Key { sequence: "Alt+Return"; onActivated: win.properties() }
    Key { sequence: "Shift+F10"; onActivated: if (win.activePane) win.showMenu(win.activePane, win.activePane.currentRow, 300, 200) }

    function editLocation() {
        editingLocation = true;
        locationInput.text = activePane && activePane.mode === "folder" ? activePane.path.replace(home, "~") : "";
        locationInput.forceActiveFocus(); locationInput.selectAll();
    }

    IpcHandler {
        target: "files"
        function open(path: string): void { win.open(path) }
        function state(): string {
            const p = win.activePane;
            return JSON.stringify({ visible: win.visible, tabs: tabModel.count, current: win.current, split: !!(win.activeTab && win.activeTab.split),
                                    view: win.view, zoom: win.zoom, hidden: win.hidden, path: p ? p.path : "", mode: p ? p.mode : "",
                                    items: p ? p.rows.map(r => r.name) : [], selected: p ? p.selectedRows.map(r => r.name) : [],
                                    undo: win.undoStack.length, jobs: win.jobs.length, notice: win.notice })
        }
        // For tests and Nexus: go somewhere, choose items, and press keys' actions.
        function go(path: string): void {
            if (win.activePane) win.activePane.go(path === "trash:" || path === "recent:" ? path : F.fromInput(path, win.activePane.path, win.home))
        }
        function select(names: string): void {
            const p = win.activePane; if (!p) return;
            const want = names.split(/\n|\|/);   // one name a line, or a | b
            p.selectIndexes(p.rows.map((r, i) => want.includes(r.name) ? i : -1).filter(i => i >= 0));
        }
        function act(name: string): void {
            const actions = { newTab: () => win.newTab(), closeTab: () => win.closeTab(), split: () => win.toggleSplit(), trash: () => win.trash(),
                              undo: () => win.undo(), copy: () => win.copy(false), cut: () => win.copy(true), paste: () => win.paste(),
                              duplicate: () => win.duplicate(), hidden: () => { win.hidden = !win.hidden }, icons: () => { win.view = "icons" },
                              compact: () => { win.view = "compact" }, details: () => { win.view = "details" }, info: () => { win.infoOn = !win.infoOn },
                              sidebar: () => { win.sidebarOn = !win.sidebarOn }, reload: () => win.activePane.reload(), up: () => win.activePane.goUp(),
                              back: () => win.activePane.goBack(), menu: () => win.showMenu(win.activePane, win.activePane.selectedRows[0] || null, 420, 260),
                              rename: () => win.rename(), newFolder: () => win.newItem("mkdir") };
            if (actions[name]) actions[name]();
        }
        function search(text: string): void { if (win.activePane) win.activePane.search(text) }
        function filter(text: string): void { if (win.activePane) win.activePane.filterText = text }
    }

    // ================= The window =================
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#0B0F24" }
            GradientStop { position: 1; color: "#020309" }
        }
    }

    // The sidebar.
    Item {
        id: sideColumn
        visible: win.sidebarOn
        width: visible ? 220 : 0
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        Row {
            x: 20; y: 20; spacing: 10
            Rectangle {
                width: 22; height: 22; radius: 11
                gradient: Gradient {
                    GradientStop { position: 0; color: "#b9adff" }
                    GradientStop { position: 0.6; color: "#7C6BFF" }
                    GradientStop { position: 1; color: "#2a1f80" }
                }
            }
            Text { text: I18n.t("Files"); color: win.theme.ink; font.pixelSize: 15; font.weight: 600; anchors.verticalCenter: parent.verticalCenter }
        }
        Sidebar {
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 56 }
            theme: win.theme; home: win.home
            location: win.activePane ? (win.activePane.mode === "folder" ? win.activePane.path : win.activePane.path) : ""
            added: win.places; drives: win.drives
            onChosen: (path, middle) => middle ? win.newTab(path) : win.activePane.go(path)
            onDriveChosen: d => win.openDrive(d, false)
            onEject: d => win.ejectDrive(d)
            onRemovePlace: p => win.removePlace(p)
            onDropped: (paths, dest) => win.dropInto(paths, dest, "auto")
        }
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(0.16, 0.23, 0.4, 0.53) }
    }

    // The info panel.
    Item {
        id: infoColumn
        visible: win.infoOn && win.width > 980
        width: visible ? 300 : 0
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        Rectangle { width: 1; height: parent.height; color: Qt.rgba(0.16, 0.23, 0.4, 0.53) }
        InfoPanel {
            id: info
            anchors.fill: parent
            theme: win.theme; pane: win.activePane; helper: win.helper
            onAskNexus: text => win.askNexus(text)
            onAction: (name, paths) => {
                if (name === "open") win.openSelection();
                else if (name === "openWith") win.openWith(paths[0], win.width - 320, 400);
                else if (name === "wallpaper") win.useAsWallpaper(paths[0]);
                else if (name === "copyPath") win.copyPaths(paths);
                else if (name === "terminal") win.terminalHere(paths[0]);
                else if (name === "restore") win.restore(paths);
            }
        }
    }

    // The middle: toolbar, tabs, panes, filter, jobs, status.
    Item {
        id: middle
        anchors { left: sideColumn.right; right: infoColumn.left; top: parent.top; bottom: parent.bottom }

        component ToolButton: Rectangle {
            id: tb
            property string icon
            property string tip
            property bool on: false
            signal clicked()
            width: 30; height: 30; radius: 9
            opacity: enabled ? 1 : 0.4
            color: on ? Qt.rgba(0.49, 0.42, 1, 0.3) : tbHover.hovered ? Qt.rgba(0.49, 0.42, 1, 0.2) : win.theme.chip
            Image { anchors.centerIn: parent; width: 16; height: 16; sourceSize: Qt.size(32, 32); source: "icons/files/" + tb.icon + ".svg" }
            HoverHandler { id: tbHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: tb.clicked() }
            Accessible.role: Accessible.Button
            Accessible.name: I18n.t(tb.tip)
        }

        // Toolbar: back, forward, up, the breadcrumb, views, split, find.
        Item {
            id: toolbar
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 62
            Row {
                id: navButtons
                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                ToolButton { icon: "back"; tip: "Back (Alt+Left)"; enabled: !!win.activePane && (win.activePane.back.length > 0 || win.activePane.searchQuery !== ""); onClicked: win.activePane.goBack() }
                ToolButton { icon: "forward"; tip: "Forward (Alt+Right)"; enabled: !!win.activePane && win.activePane.forward.length > 0; onClicked: win.activePane.goForward() }
                ToolButton { icon: "up"; tip: "Up (Alt+Up)"; enabled: !!win.activePane && !(win.activePane.mode === "folder" && win.activePane.path === "/"); onClicked: win.activePane.goUp() }
            }
            // The breadcrumb, or the location as text (Ctrl+L, or a click beside the crumbs).
            Rectangle {
                id: crumbBar
                anchors { left: navButtons.right; leftMargin: 12; right: viewButtons.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                height: 34; radius: 10
                color: win.editingLocation ? win.theme.chip : "transparent"
                border.color: win.editingLocation ? win.theme.focus : "transparent"
                TapHandler { enabled: !win.editingLocation; onTapped: win.editLocation() }
                Flickable {
                    visible: !win.editingLocation
                    anchors.fill: parent; anchors.leftMargin: 6
                    contentWidth: crumbs.width; clip: true
                    interactive: contentWidth > width
                    contentX: Math.max(0, contentWidth - width)
                    Row {
                        id: crumbs
                        height: parent.height; spacing: 2
                        Repeater {
                            model: !win.activePane ? [] : win.activePane.mode === "folder" || win.activePane.mode === "search" ? F.crumbs(win.activePane.path, win.home)
                                   : [{ label: win.activePane.title, path: win.activePane.path }]
                            delegate: Row {
                                required property var modelData
                                required property int index
                                height: crumbs.height; spacing: 2
                                Text { visible: index > 0; text: "›"; color: win.theme.muted; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Rectangle {
                                    height: 26; width: crumbLabel.implicitWidth + 14; radius: 8; anchors.verticalCenter: parent.verticalCenter
                                    color: crumbDrop.containsDrag ? Qt.rgba(0.53, 0.66, 1, 0.25) : crumbHover.hovered ? Qt.rgba(0.49, 0.42, 1, 0.18) : "transparent"
                                    readonly property bool last: index === crumbs.children.length - 2
                                    Text { id: crumbLabel; anchors.centerIn: parent; text: modelData.label === "Home" ? I18n.t("Home") : modelData.label
                                           textFormat: Text.PlainText; color: win.theme.ink; font.pixelSize: 13
                                           font.weight: modelData.path === (win.activePane ? win.activePane.path : "") ? 600 : 400
                                           opacity: font.weight === 600 ? 1 : 0.75 }
                                    HoverHandler { id: crumbHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                                 onTapped: (p, b) => b === Qt.MiddleButton ? win.newTab(modelData.path) : win.activePane.go(modelData.path) }
                                    DropArea { id: crumbDrop; anchors.fill: parent; enabled: modelData.path.startsWith("/")
                                               onDropped: d => { const ps = d.hasUrls ? d.urls.map(u => F.parseUriList(String(u))[0]).filter(Boolean) : []
                                                                 if (ps.length) { win.dropInto(ps, modelData.path, d.proposedAction === Qt.MoveAction ? "auto" : "copy"); d.accept(d.proposedAction) } } }
                                }
                            }
                        }
                    }
                }
                TextInput {
                    id: locationInput
                    visible: win.editingLocation
                    x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                    color: win.theme.ink; font.pixelSize: 14; clip: true; selectByMouse: true
                    selectionColor: Qt.rgba(0.49, 0.42, 1, 0.6)
                    onAccepted: {
                        const p = F.fromInput(text, win.activePane.mode === "folder" ? win.activePane.path : win.home, win.home);
                        win.editingLocation = false;
                        if (p) win.activePane.go(p);
                        win.activePane.forceActiveFocus();
                    }
                    Keys.onEscapePressed: { win.editingLocation = false; win.activePane.forceActiveFocus() }
                    onActiveFocusChanged: if (!activeFocus) win.editingLocation = false
                    Accessible.role: Accessible.EditableText
                    Accessible.name: I18n.t("Location")
                }
            }
            Row {
                id: viewButtons
                anchors { right: find.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 4
                ToolButton { icon: "grid"; tip: "Icons (Ctrl+1)"; on: win.view === "icons"; onClicked: win.view = "icons" }
                ToolButton { icon: "compact"; tip: "Compact (Ctrl+2)"; on: win.view === "compact"; onClicked: win.view = "compact" }
                ToolButton { icon: "details"; tip: "Details (Ctrl+3)"; on: win.view === "details"; onClicked: win.view = "details" }
                Item { width: 6; height: 1 }
                ToolButton { icon: "split"; tip: "Split view (F3)"; on: !!win.activeTab && win.activeTab.split; onClicked: win.toggleSplit() }
                ToolButton { icon: "panel"; tip: "Information panel (F11)"; on: win.infoOn; onClicked: win.infoOn = !win.infoOn }
            }
            // "Find or ask…": names under this folder, or a question for Nexus.
            Rectangle {
                id: find
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                width: Math.min(320, Math.max(180, middle.width * 0.3)); height: 34; radius: 17
                color: win.theme.chip; border.color: findInput.activeFocus ? win.theme.focus : win.theme.glassBorder
                Rectangle {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7
                    gradient: Gradient { GradientStop { position: 0; color: "#b9adff" } GradientStop { position: 1; color: "#7C6BFF" } }
                }
                TextInput {
                    id: findInput
                    x: 34; width: parent.width - 46; anchors.verticalCenter: parent.verticalCenter
                    color: win.theme.ink; font.pixelSize: 13; clip: true; selectByMouse: true
                    Text { visible: !findInput.text; text: I18n.t("Find or ask…  “invoices from March”"); color: win.theme.muted; font.pixelSize: 13
                           width: parent.width; elide: Text.ElideRight }
                    onAccepted: {
                        const t = text.trim();
                        if (!t) return;
                        if (F.isQuestion(t)) { win.askNexus(t); text = "" }
                        else { win.activePane.search(t); win.activePane.forceActiveFocus() }
                    }
                    Keys.onEscapePressed: { text = ""; win.activePane.forceActiveFocus() }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: I18n.t("Find or ask")
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(0.16, 0.23, 0.4, 0.53) }
        }

        // Tabs, when there is more than one.
        Row {
            id: tabBar
            visible: tabModel.count > 1
            anchors { left: parent.left; right: parent.right; top: toolbar.bottom; leftMargin: 14; topMargin: visible ? 8 : 0 }
            height: visible ? 32 : 0
            spacing: 6
            Repeater {
                model: tabModel
                delegate: Rectangle {
                    id: tabChip
                    required property int index
                    required property string title
                    readonly property bool on: index === win.current
                    width: Math.min(200, (tabBar.width - 40) / Math.max(1, tabModel.count) - 6); height: 30; radius: 10
                    color: on ? Qt.rgba(0.49, 0.42, 1, 0.18) : tabHover.hovered ? Qt.rgba(0.07, 0.11, 0.2, 0.8) : Qt.rgba(0.07, 0.11, 0.2, 0.45)
                    border.color: on ? Qt.rgba(0.49, 0.42, 1, 0.45) : "transparent"
                    Text { x: 12; width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter; text: tabChip.title; elide: Text.ElideRight
                           textFormat: Text.PlainText; color: tabChip.on ? win.theme.ink : win.theme.inkSecondary; font.pixelSize: 12 }
                    Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; text: "×"
                           color: win.theme.muted; font.pixelSize: 15
                           TapHandler { onTapped: win.closeTab(tabChip.index) } }
                    HoverHandler { id: tabHover }
                    TapHandler { acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                 onTapped: (p, b) => b === Qt.MiddleButton ? win.closeTab(tabChip.index) : win.current = tabChip.index }
                    // Hovering a dragged file over a tab switches to it, as in Dolphin.
                    DropArea { anchors.fill: parent; onEntered: tabSwitch.restartFor(tabChip.index) }
                }
            }
            Rectangle {
                width: 30; height: 30; radius: 10; color: plusHover.hovered ? Qt.rgba(0.49, 0.42, 1, 0.2) : "transparent"
                Image { anchors.centerIn: parent; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: "icons/files/plus.svg" }
                HoverHandler { id: plusHover }
                TapHandler { onTapped: win.newTab() }
                Accessible.role: Accessible.Button
                Accessible.name: I18n.t("New tab (Ctrl+T)")
            }
        }
        Timer { id: tabSwitch; property int target: -1; interval: 600; function restartFor(i) { target = i; restart() } onTriggered: win.current = target }

        // The panes of every tab; only the current tab shows.
        Item {
            id: panesArea
            anchors { left: parent.left; right: parent.right; top: tabBar.bottom; bottom: filterBar.top; margins: 8 }
            Repeater {
                id: tabsRepeater
                model: tabModel
                delegate: Item {
                    id: tab
                    required property int index
                    required property string leftPath
                    required property string rightPath
                    required property bool splitOn
                    property bool split: splitOn
                    property int side: 0
                    readonly property bool isCurrent: index === win.current
                    readonly property var activePane: split && side === 1 ? rightPane : leftPane
                    readonly property string title: activePane.title + (split ? " | " + (side === 1 ? leftPane.title : rightPane.title) : "")
                    property alias leftPane: leftPane
                    property alias rightPane: rightPane
                    width: panesArea.width; height: panesArea.height
                    visible: isCurrent
                    onIsCurrentChanged: if (isCurrent) win.activeTab = tab
                    onTitleChanged: tabModel.setProperty(index, "title", title)
                    Component.onCompleted: { tabModel.setProperty(index, "title", title); if (isCurrent) win.activeTab = tab }
                    onSplitChanged: win.save()

                    component Pane: FilePane {
                        id: thisPane
                        theme: win.theme; helper: win.helper; home: win.home
                        view: win.view; zoom: win.zoom; sort: win.sort; descending: win.descending; hidden: win.hidden
                        cutMap: win.cutMap
                        height: tab.height
                        onActivated: (row, newTab) => newTab ? win.newTab(row.path) : win.openFiles([row.path])
                        onMenuRequested: (row, x, y) => win.showMenu(thisPane, row, x, y)
                        onDropped: (paths, dest, action) => win.dropInto(paths, dest, action)
                        onZoomBy: d => win.setZoom(win.zoom + d)
                        onSortRequested: (by, desc) => { win.sort = by; win.descending = desc; win.save() }
                        onPathChanged: win.save()
                    }
                    Pane {
                        id: leftPane
                        path: tab.leftPath
                        width: tab.split ? (tab.width - 8) / 2 : tab.width
                        active: tab.side === 0 || !tab.split
                        onFocusedPane: tab.side = 0
                    }
                    Pane {
                        id: rightPane
                        visible: tab.split
                        path: tab.rightPath
                        x: (tab.width + 8) / 2; width: (tab.width - 8) / 2
                        active: tab.side === 1 && tab.split
                        onFocusedPane: tab.side = 1
                    }
                    Rectangle { visible: tab.split; x: tab.width / 2 - 0.5; width: 1; height: tab.height; color: Qt.rgba(0.16, 0.23, 0.4, 0.53) }
                }
            }
        }

        // The filter (Ctrl+I): only names containing the text.
        Rectangle {
            id: filterBar
            property bool shown: false
            visible: shown
            anchors { left: parent.left; right: parent.right; bottom: jobsStrip.top; leftMargin: 16; rightMargin: 16; bottomMargin: visible ? 6 : 0 }
            height: visible ? 34 : 0; radius: 10
            color: win.theme.chip; border.color: filterInput.activeFocus ? win.theme.focus : win.theme.glassBorder
            Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: "icons/files/filter.svg" }
            TextInput {
                id: filterInput
                x: 32; width: parent.width - 70; anchors.verticalCenter: parent.verticalCenter
                color: win.theme.ink; font.pixelSize: 13; clip: true
                text: win.activePane ? win.activePane.filterText : ""
                onTextEdited: if (win.activePane) win.activePane.filterText = text
                Text { visible: !filterInput.text; text: I18n.t("Filter names in this folder"); color: win.theme.muted; font.pixelSize: 13 }
                Keys.onEscapePressed: { win.activePane.filterText = ""; filterBar.shown = false; win.activePane.forceActiveFocus() }
                Keys.onReturnPressed: win.activePane.forceActiveFocus()
                Keys.onDownPressed: win.activePane.forceActiveFocus()
                Accessible.role: Accessible.EditableText
                Accessible.name: I18n.t("Filter")
            }
            Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "×"; color: win.theme.muted; font.pixelSize: 16
                   TapHandler { onTapped: { win.activePane.filterText = ""; filterBar.shown = false } } }
        }

        // Copying, moving and the like, with progress; each can be stopped.
        Column {
            id: jobsStrip
            anchors { left: parent.left; right: parent.right; bottom: statusBar.top; leftMargin: 16; rightMargin: 16 }
            spacing: 4
            readonly property var shown: win.jobs.filter(j => j.long)
            Repeater {
                model: jobsStrip.shown
                delegate: Rectangle {
                    required property var modelData
                    width: jobsStrip.width; height: 40; radius: 10
                    color: Qt.rgba(0.07, 0.11, 0.2, 0.85); border.color: win.theme.glassBorder
                    Text { x: 12; y: 6; width: parent.width - 60; elide: Text.ElideMiddle; textFormat: Text.PlainText; color: win.theme.ink; font.pixelSize: 12
                           text: modelData.label + (modelData.file ? " — " + modelData.file : "…") }
                    Rectangle { x: 12; y: 26; width: parent.width - 60; height: 4; radius: 2; color: "#1B2647"
                                Rectangle { width: parent.width * modelData.fraction; height: 4; radius: 2; color: win.theme.focus } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "×"; color: win.theme.muted; font.pixelSize: 16
                           TapHandler { onTapped: modelData.signal(15) }
                           Accessible.role: Accessible.Button; Accessible.name: I18n.t("Stop") }
                }
            }
        }

        // The status bar.
        Item {
            id: statusBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 36
            Rectangle { width: parent.width; height: 1; color: Qt.rgba(0.16, 0.23, 0.4, 0.53) }
            Text {
                x: 18; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.45; elide: Text.ElideRight
                text: win.activePane ? win.activePane.status + (win.activePane.message ? " · " + win.activePane.message : "") : ""
                color: win.theme.muted; font.pixelSize: 12
            }
            Text {
                anchors.right: zoomRow.left; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                width: parent.width * 0.4; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                text: win.notice; color: win.theme.inkSecondary; font.pixelSize: 12
                TapHandler { onTapped: win.notice = "" }
            }
            Row {
                id: zoomRow
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text { text: "−"; color: win.theme.inkSecondary; font.pixelSize: 14; TapHandler { onTapped: win.setZoom(win.zoom - 0.1) } }
                Text { text: Math.round(win.zoom * 100) + "%"; color: win.theme.muted; font.pixelSize: 12; TapHandler { onTapped: win.setZoom(1) } }
                Text { text: "+"; color: win.theme.inkSecondary; font.pixelSize: 14; TapHandler { onTapped: win.setZoom(win.zoom + 0.1) } }
            }
        }
    }
    Timer { interval: 6000; running: win.notice !== "" && win.jobs.length === 0; onTriggered: win.notice = "" }

    Menu { id: menu; theme: win.theme; onClosed: if (win.activePane) win.activePane.forceActiveFocus() }
    Dialog { id: dialog; theme: win.theme; onVisibleChanged: if (!visible && win.activePane) win.activePane.forceActiveFocus() }
}
