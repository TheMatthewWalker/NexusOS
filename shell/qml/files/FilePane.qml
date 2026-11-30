import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import ".."
import "../lib/files.mjs" as F

// One folder in Files: a tab has one, or two side by side (split view, F3).
// It keeps its own history and selection; Files.qml does the work on files.
// Shows a folder (FolderListModel, which follows changes on disk), the Trash,
// Recent files, or the results of a search under the folder.
FocusScope {
    id: pane
    property var theme
    property var helper: ["nexus-files-helper"]
    property string home: Quickshell.env("HOME") || "/"
    property string path: home            // a folder, "trash:" or "recent:"
    property string mode: path === "trash:" ? "trash" : path === "recent:" ? "recent" : searchQuery ? "search" : "folder"
    property string searchQuery: ""
    property bool active: false           // the pane the keyboard and toolbar act on
    property string view: "icons"         // icons | compact | details
    property real zoom: 1
    property string sort: "name"
    property bool descending: false
    property bool hidden: false
    property bool thumbnails: true
    property string filterText: ""
    property var back: []
    property var forward: []

    property var allRows: []
    readonly property var rows: F.sortRows(F.filterRows(allRows, filterText), mode === "folder" || mode === "search" ? sort : "modified",
                                           mode === "folder" || mode === "search" ? descending : true)
    property var selectedMap: ({})        // path -> true
    property int current: -1
    property int anchorIndex: -1
    property real free: 0
    property string mount: ""
    property bool loading: false
    property string message: ""
    property bool reloading: false
    readonly property var selectedRows: rows.filter(r => selectedMap[r.path])
    readonly property var currentRow: current >= 0 && current < rows.length ? rows[current] : null
    readonly property string title: mode === "trash" ? I18n.t("Trash") : mode === "recent" ? I18n.t("Recent")
                                  : mode === "search" ? I18n.t("Search") + ": " + searchQuery
                                  : path === home ? I18n.t("Home") : F.baseName(path)
    readonly property string status: F.statusText(rows.length, selectedRows.length,
                                                  selectedRows.reduce((s, r) => s + (r.isDir ? 0 : r.size || 0), 0), free)

    signal activated(var row, bool newTab)            // open a file, or a folder in a new tab (middle click)
    signal menuRequested(var row, real x, real y)      // a right click; row null on empty space
    signal dropped(var paths, string dest, string action)
    signal focusedPane()
    signal zoomBy(real delta)                          // Ctrl+wheel
    signal sortRequested(string by, bool descending)   // a column title clicked in Details

    function go(target, keepForward) {
        const next = target === "trash:" || target === "recent:" ? target : F.clean(target);
        if (next === path && !searchQuery) return;
        if (path) back = back.concat([path]).slice(-50);
        if (!keepForward) forward = [];
        searchQuery = "";
        filterText = "";
        path = next;
        clearSelection();
        current = -1;
    }
    function goBack() { if (searchQuery) { searchQuery = ""; reload(); return } if (!back.length) return
                        const to = back[back.length - 1]; forward = [path].concat(forward); back = back.slice(0, -1); jump(to) }
    function goForward() { if (!forward.length) return; const to = forward[0]; back = back.concat([path]); forward = forward.slice(1); jump(to) }
    function jump(to) { searchQuery = ""; filterText = ""; path = to; clearSelection(); current = -1 }
    function goUp() { if (mode === "folder" && path !== "/") { const from = path; go(F.parent(path)); selectPath(from) } else if (mode !== "folder") go(home) }
    function search(query) { const q = String(query || "").trim(); if (!q || mode === "trash" || mode === "recent") return; searchQuery = q; reload() }
    // Worked out here, not read from `mode`: reload runs from onPathChanged, before that binding has caught up.
    function modeNow() { return path === "trash:" ? "trash" : path === "recent:" ? "recent" : searchQuery ? "search" : "folder" }
    function reload() {
        message = "";
        const m = modeNow();
        if (m === "folder") { reloading = true; Qt.callLater(() => { pane.reloading = false; rebuild.restart() }) }
        else if (m === "trash") runList(["trash-list"])
        else if (m === "recent") runList(["recent"])
        else runList(["search", path, searchQuery])
        if (m === "folder") freeProc.exec(pane.helper.concat(["free", path]));
    }
    onPathChanged: reload()
    Component.onCompleted: reload()

    function clearSelection() { selectedMap = ({}); anchorIndex = -1 }
    function selectIndexes(list) { const m = {}; for (const i of list) if (rows[i]) m[rows[i].path] = true; selectedMap = m }
    function selectedIndexes() { const out = []; rows.forEach((r, i) => { if (selectedMap[r.path]) out.push(i) }); return out }
    function selectAll() { selectIndexes(rows.map((_, i) => i)) }
    function invertSelection() { selectIndexes(rows.map((_, i) => i).filter(i => !selectedMap[rows[i].path])) }
    function selectPath(p) { pendingSelect = p }
    property string pendingSelect: ""
    function clickAt(index, modifiers) {
        if (index < 0) { if (!(modifiers & Qt.ControlModifier)) clearSelection(); return }
        const mode = modifiers & Qt.ShiftModifier ? "range" : modifiers & Qt.ControlModifier ? "toggle" : "only";
        selectIndexes(F.select(mode === "only" ? [] : selectedIndexes(), index, mode, anchorIndex));
        if (mode !== "range") anchorIndex = index;
        current = index;
    }
    function open(row, newTab) {
        if (!row) return;
        if (row.isDir && mode !== "trash") { if (newTab) activated(row, true); else go(row.path) }
        else if (mode !== "trash") activated(row, false);
    }
    // The paths the toolbar and keys act on: the selection, or the current item.
    function targets() { const s = selectedRows.map(r => r.path); return s.length ? s : currentRow ? [currentRow.path] : [] }

    // Folders: FolderListModel follows the disk; rows are rebuilt from it.
    FolderListModel {
        id: folderModel
        folder: pane.mode === "folder" && !pane.reloading ? F.fileUrl(pane.path) : ""
        showDirsFirst: true; showDotAndDotDot: false; showHidden: pane.hidden; showOnlyReadable: false
        sortField: FolderListModel.Unsorted; caseSensitive: false
        onCountChanged: rebuild.restart()
        onStatusChanged: { pane.loading = status === FolderListModel.Loading; rebuild.restart() }
    }
    onHiddenChanged: rebuild.restart()
    Timer {
        id: rebuild
        interval: 40
        onTriggered: {
            if (pane.modeNow() !== "folder") return;
            const out = [];
            for (let i = 0; i < folderModel.count; i++) {
                const name = folderModel.get(i, "fileName");
                if (!pane.hidden && name.startsWith(".")) continue;
                const mod = folderModel.get(i, "fileModified");
                out.push({ name: name, path: folderModel.get(i, "filePath"), isDir: folderModel.get(i, "fileIsDir"),
                           size: folderModel.get(i, "fileSize"), modified: mod ? mod.getTime() : 0 });
            }
            pane.allRows = out;
            pane.afterRows();
        }
    }
    function afterRows() {
        // Keep the selection on items still there; select what was asked (the folder we came up from, a new item).
        const keep = {};
        for (const r of allRows) if (selectedMap[r.path]) keep[r.path] = true;
        if (pendingSelect) {
            const i = rows.findIndex(r => r.path === pendingSelect);
            if (i >= 0) { keep[pendingSelect] = true; current = i; anchorIndex = i; pendingSelect = ""; Qt.callLater(() => pane.ensureVisible(i)) }
        }
        selectedMap = keep;
        if (current >= rows.length) current = rows.length - 1;
    }
    // The Trash, Recent and search: the helper's lists.
    function runList(args) {
        loading = true; allRows = [];
        lister.exec(pane.helper.concat(args));
    }
    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                pane.loading = false;
                const r = F.lastJson(text);
                if (r.error) { pane.message = r.error; return }
                const m = pane.modeNow();
                if (m === "folder") return;           // left for a folder while this was running
                pane.allRows = m === "trash" ? F.trashRows(r.items) : m === "recent" ? F.pathRows(r.items) : F.pathRows(r.results);
                pane.message = m === "search" && r.more ? I18n.t("Showing the first 500 matches.") : "";
                pane.afterRows();
            }
        }
    }
    Process {
        id: freeProc
        stdout: StdioCollector { onStreamFinished: { const r = F.lastJson(text); pane.free = r.free || 0; pane.mount = r.mount || "" } }
    }

    // Keys: arrows, Enter, Backspace (back), and typing a name's first letters.
    property string typed: ""
    Timer { id: typedReset; interval: 900; onTriggered: pane.typed = "" }
    readonly property int columns: view === "details" ? 1 : Math.max(1, Math.floor(grid.width / grid.cellWidth))
    function moveTo(key, modifiers) {
        const i = F.moveIndex(current, key, rows.length, columns);
        if (i < 0) return;
        if (modifiers & Qt.ShiftModifier) { selectIndexes(F.select([], i, "range", anchorIndex < 0 ? Math.max(0, current) : anchorIndex)); if (anchorIndex < 0) anchorIndex = Math.max(0, current) }
        else if (!(modifiers & Qt.ControlModifier)) { selectIndexes([i]); anchorIndex = i }
        current = i;
        ensureVisible(i);
    }
    function ensureVisible(i) { if (view === "details") list.positionViewAtIndex(i, ListView.Contain); else grid.positionViewAtIndex(i, GridView.Contain) }
    Keys.onPressed: event => {
        const keys = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Home]: "home", [Qt.Key_End]: "end" };
        let k = keys[event.key];
        if (k && view === "details" && (k === "left" || k === "right")) k = "";
        if (k) { moveTo(k, event.modifiers); event.accepted = true; return }
        if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
            const step = Math.max(1, Math.floor(pane.height / (view === "details" ? list.rowHeight : grid.cellHeight))) * columns;
            const i = Math.max(0, Math.min(rows.length - 1, Math.max(0, current) + (event.key === Qt.Key_PageDown ? step : -step)));
            selectIndexes([i]); current = i; anchorIndex = i; ensureVisible(i); event.accepted = true; return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const sel = selectedRows;
            if (sel.length > 1) sel.forEach(r => pane.open(r, r.isDir)); else pane.open(currentRow || sel[0], false);
            event.accepted = true; return;
        }
        if (event.key === Qt.Key_Backspace) { goBack(); event.accepted = true; return }
        if (event.key === Qt.Key_Escape) {
            if (filterText) filterText = ""; else if (searchQuery) { searchQuery = ""; reload() } else clearSelection();
            event.accepted = true; return;
        }
        if (event.key === Qt.Key_Space && currentRow) { selectIndexes(F.select(selectedIndexes(), current, "toggle", -1)); event.accepted = true; return }
        if (event.text && event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            typed += event.text.toLowerCase(); typedReset.restart();
            const start = typed.length === 1 ? current + 1 : Math.max(0, current);
            for (let n = 0; n < rows.length; n++) {
                const i = (start + n) % rows.length;
                if (rows[i].name.toLowerCase().startsWith(typed)) { selectIndexes([i]); current = i; anchorIndex = i; ensureVisible(i); break }
            }
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent; radius: 14
        color: "transparent"
        border.color: pane.active && pane.parent && pane.parent.split ? Qt.rgba(0.53, 0.66, 1, 0.45) : "transparent"
    }

    // The column titles in Details, which sort when clicked.
    readonly property var columnsSpec: mode === "trash" ? [["name", "Name", 0.46], ["from", "Original location", 0.34], ["modified", "Deleted", 0.2]]
                                     : mode === "recent" || mode === "search" ? [["name", "Name", 0.4], ["from", "Folder", 0.36], ["size", "Size", 0.1], ["modified", "Modified", 0.14]]
                                     : [["name", "Name", 0.5], ["size", "Size", 0.14], ["type", "Type", 0.16], ["modified", "Modified", 0.2]]
    Row {
        id: header
        visible: pane.view === "details"
        x: 14; y: 6; width: pane.width - 28; height: visible ? 28 : 0
        Repeater {
            model: pane.columnsSpec
            delegate: Item {
                required property var modelData
                width: header.width * modelData[2]; height: 28
                Text {
                    anchors.verticalCenter: parent.verticalCenter; x: modelData[0] === "name" ? 36 : 0
                    text: I18n.t(modelData[1]) + (pane.sort === modelData[0] && pane.mode === "folder" ? (pane.descending ? "  ↓" : "  ↑") : "")
                    color: pane.sort === modelData[0] ? pane.theme.ink : pane.theme.muted; font.pixelSize: 12; font.weight: 600
                }
                TapHandler {
                    enabled: pane.mode === "folder" && modelData[0] !== "from"
                    onTapped: pane.sortRequested(modelData[0], pane.sort === modelData[0] ? !pane.descending : modelData[0] === "modified" || modelData[0] === "size")
                }
            }
        }
    }

    function subtitle(r) {
        if (mode === "trash") return r.from ? I18n.t("From") + " " + F.parent(r.from).replace(home, "~") : "";
        if (mode === "recent" || mode === "search") return (r.from || "").replace(home, "~");
        return r.isDir ? F.dateLabel(r.modified) : F.humanSize(r.size);
    }
    function columnText(r, key) {
        if (key === "size") return r.isDir ? "" : F.humanSize(r.size);
        if (key === "type") return F.kindOf(r.name, r.isDir).label;
        if (key === "modified") return F.dateLabel(r.modified);
        if (key === "from") return (mode === "trash" ? F.parent(r.from || "/") : r.from || "").replace(home, "~");
        return r.name;
    }

    GridView {
        id: grid
        visible: pane.view !== "details"
        anchors.fill: parent; anchors.margins: 12; anchors.topMargin: 12
        clip: true
        model: pane.view !== "details" ? pane.rows : []
        readonly property bool compact: pane.view === "compact"
        cellWidth: compact ? Math.round(250 * pane.zoom) : Math.round(124 * pane.zoom)
        cellHeight: compact ? Math.round(46 * pane.zoom) : Math.round(132 * pane.zoom)
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: pane.current
        highlightFollowsCurrentItem: false
        reuseItems: true
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            readonly property bool chosen: !!pane.selectedMap[modelData.path]
            readonly property bool cut: !!(pane.cutMap && pane.cutMap[modelData.path])
            Rectangle {
                anchors.fill: parent; anchors.margins: 4; radius: grid.compact ? 10 : 16
                color: cell.chosen ? Qt.rgba(0.49, 0.42, 1, 0.16) : cellHover.hovered ? Qt.rgba(0.07, 0.11, 0.2, 0.75) : grid.compact ? "transparent" : Qt.rgba(0.07, 0.11, 0.2, 0.45)
                border.color: cell.chosen ? pane.theme.focus : index === pane.current && pane.active ? Qt.rgba(0.53, 0.66, 1, 0.5)
                            : grid.compact ? "transparent" : Qt.rgba(0.16, 0.23, 0.4, 0.33)
                border.width: 1
                HoverHandler { id: cellHover }
            }
            FileIcon {
                id: tileIcon
                x: grid.compact ? 12 : (parent.width - width) / 2; y: grid.compact ? (parent.height - height) / 2 : 14 * pane.zoom
                size: grid.compact ? 30 * pane.zoom : 58 * pane.zoom
                name: cell.modelData.name; path: cell.modelData.path; isDir: cell.modelData.isDir
                special: cell.modelData.isDir ? F.specialFolder(cell.modelData.path, pane.home) : ""
                thumbnails: pane.thumbnails
                opacity: cell.cut ? 0.45 : 1
            }
            Column {
                x: grid.compact ? tileIcon.x + tileIcon.width + 10 : 8
                y: grid.compact ? (parent.height - height) / 2 : tileIcon.y + tileIcon.height + 8
                width: grid.compact ? parent.width - x - 10 : parent.width - 16
                spacing: 1
                Text {
                    width: parent.width; text: cell.modelData.name; color: pane.theme.ink
                    font.pixelSize: 13; textFormat: Text.PlainText
                    horizontalAlignment: grid.compact ? Text.AlignLeft : Text.AlignHCenter
                    wrapMode: grid.compact ? Text.NoWrap : Text.WrapAnywhere; maximumLineCount: grid.compact ? 1 : 2; elide: Text.ElideMiddle
                }
                Text {
                    width: parent.width; text: pane.subtitle(cell.modelData); color: pane.theme.muted; font.pixelSize: 11
                    horizontalAlignment: grid.compact ? Text.AlignLeft : Text.AlignHCenter; elide: Text.ElideMiddle
                    visible: text !== ""
                }
            }
        }
        // The mouse: one area over the content, so empty space can start a rubber band.
        PaneMouse { z: 1; pane: pane; view: grid; width: grid.width; height: Math.max(grid.height, grid.contentHeight) }
    }

    ListView {
        id: list
        visible: pane.view === "details"
        anchors.fill: parent; anchors.margins: 12; anchors.topMargin: 38
        clip: true
        model: pane.view === "details" ? pane.rows : []
        readonly property real rowHeight: Math.round(34 * pane.zoom)
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true
        delegate: Item {
            id: line
            required property var modelData
            required property int index
            width: list.width; height: list.rowHeight
            readonly property bool chosen: !!pane.selectedMap[modelData.path]
            Rectangle {
                anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1; radius: 8
                color: line.chosen ? Qt.rgba(0.49, 0.42, 1, 0.18) : rowHover.hovered ? Qt.rgba(0.07, 0.11, 0.2, 0.75) : index % 2 ? Qt.rgba(0.07, 0.11, 0.2, 0.25) : "transparent"
                border.color: line.chosen ? Qt.rgba(0.53, 0.66, 1, 0.6) : index === pane.current && pane.active ? Qt.rgba(0.53, 0.66, 1, 0.35) : "transparent"
                HoverHandler { id: rowHover }
            }
            Row {
                x: 2; width: parent.width - 4; height: parent.height
                Repeater {
                    model: pane.columnsSpec
                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: (list.width - 4) * modelData[2]; height: line.height
                        FileIcon {
                            visible: modelData[0] === "name"
                            x: 6; anchors.verticalCenter: parent.verticalCenter; size: 22 * pane.zoom
                            name: line.modelData.name; path: line.modelData.path; isDir: line.modelData.isDir
                            special: line.modelData.isDir ? F.specialFolder(line.modelData.path, pane.home) : ""
                            thumbnails: pane.thumbnails && pane.zoom >= 1
                            opacity: pane.cutMap && pane.cutMap[line.modelData.path] ? 0.45 : 1
                        }
                        Text {
                            x: modelData[0] === "name" ? 36 * Math.max(1, pane.zoom) : 0; width: parent.width - x - 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: pane.columnText(line.modelData, modelData[0]); textFormat: Text.PlainText; elide: Text.ElideMiddle
                            color: modelData[0] === "name" ? pane.theme.ink : pane.theme.inkSecondary; font.pixelSize: 13
                        }
                    }
                }
            }
        }
        PaneMouse { z: 1; pane: pane; view: list; width: list.width; height: Math.max(list.height, list.contentHeight) }
    }
    property var cutMap: ({})

    // A thin scroll indicator for whichever view is showing.
    Rectangle {
        readonly property Flickable f: pane.view === "details" ? list : grid
        visible: f.contentHeight > f.height + 2
        x: pane.width - 8; width: 4; radius: 2; color: Qt.rgba(0.6, 0.67, 0.85, 0.35)
        y: f.y + f.height * f.visibleArea.yPosition; height: Math.max(24, f.height * f.visibleArea.heightRatio)
    }

    Column {
        anchors.centerIn: parent
        visible: !pane.loading && pane.rows.length === 0
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; color: pane.theme.inkSecondary; font.pixelSize: 14
            text: pane.filterText ? I18n.t("Nothing here matches “%1”.").replace("%1", pane.filterText)
                : pane.mode === "trash" ? I18n.t("The Trash is empty.") : pane.mode === "recent" ? I18n.t("No recent files yet.")
                : pane.mode === "search" ? I18n.t("Nothing found.") : I18n.t("This folder is empty.")
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; color: pane.theme.muted; font.pixelSize: 12; visible: pane.mode === "folder" && !pane.filterText
               text: I18n.t("Drop files here, or paste with Ctrl+V.") }
    }
    Text { anchors.centerIn: parent; visible: pane.loading && pane.mode !== "folder"; color: pane.theme.inkSecondary; font.pixelSize: 14
           text: pane.mode === "search" ? I18n.t("Searching…") : I18n.t("Loading…") }

    // Dropping files (from another pane, tab, or app): onto a folder, or into this one.
    DropArea {
        id: drop
        anchors.fill: parent
        enabled: pane.mode === "folder" || pane.mode === "search"
        property string target: ""
        function folderAt(x, y) {
            const v = pane.view === "details" ? list : grid;
            const p = mapToItem(v.contentItem, x, y);
            const i = v.indexAt(p.x, p.y);
            return i >= 0 && pane.rows[i] && pane.rows[i].isDir ? pane.rows[i].path : (pane.mode === "folder" ? pane.path : "");
        }
        onPositionChanged: d => target = folderAt(d.x, d.y)
        onExited: target = ""
        onDropped: d => {
            const dest = folderAt(d.x, d.y);
            target = "";
            const paths = d.hasUrls ? d.urls.map(u => F.parseUriList(String(u))[0]).filter(Boolean) : F.parseUriList(d.text);
            if (!dest || !paths.length || paths.every(p => p === dest || F.parent(p) === dest)) return;
            // Ctrl while dragging asks for a copy; otherwise Files moves within a disk and copies onto another.
            const action = d.proposedAction === Qt.MoveAction ? "auto" : "copy";
            pane.dropped(paths, dest, action);
            d.accept(d.proposedAction);
        }
    }
}
