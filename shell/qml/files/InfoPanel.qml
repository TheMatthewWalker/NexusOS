import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../lib/files.mjs" as F

// The right-hand panel in Files (F11): a preview of the chosen item (the
// picture, the start of a text file, or its icon), its details, Nexus, and
// the usual actions. With several items chosen: how many and how big.
Item {
    id: panel
    property var theme
    property var pane                      // the active FilePane
    property var helper: ["nexus-files-helper"]
    signal action(string name, var paths)  // open, openWith, wallpaper, copyPath, terminal, restore
    signal askNexus(string text)

    readonly property var rows: pane ? (pane.selectedRows.length ? pane.selectedRows : pane.currentRow ? [pane.currentRow] : []) : []
    readonly property var row: rows.length === 1 ? rows[0] : null
    readonly property var lead: rows.length ? rows[0] : null     // what the preview shows when several are chosen
    readonly property var kind: row ? F.kindOf(row.name, row.isDir) : F.kindOf("", false)
    readonly property bool isText: !!row && !row.isDir && (["text", "code"].includes(F.kindOf(row.name, false).kind) || ["md", "csv"].includes(F.ext(row.name))) && row.size < 2000000
    property var info: null
    property var sizeInfo: null
    property string preview: ""
    property string key: rows.map(r => r.path).join("\n")

    onKeyChanged: refresh.restart()
    Timer {
        id: refresh
        interval: 120                     // not on every arrow key while moving fast
        onTriggered: {
            panel.info = null; panel.sizeInfo = null; panel.preview = "";
            if (!panel.rows.length || !panel.visible) return;
            if (panel.row && panel.pane.mode !== "trash") infoProc.exec(panel.helper.concat(["info", panel.row.path]));
            if (panel.isText) previewProc.exec(["head", "-c", "3000", "--", panel.row.path]);
        }
    }
    onVisibleChanged: if (visible) refresh.restart()
    function measure() { sizeProc.exec(panel.helper.concat(["size"]).concat(rows.map(r => r.path))) }
    Process { id: infoProc; stdout: StdioCollector { onStreamFinished: panel.info = F.lastJson(text) } }
    Process { id: previewProc; stdout: StdioCollector { onStreamFinished: panel.preview = text.replace(/\0/g, "") } }
    Process { id: sizeProc; stdout: StdioCollector { onStreamFinished: panel.sizeInfo = F.lastJson(text) } }

    component Chip: Rectangle {
        id: chip
        property string label
        signal clicked()
        width: chipText.implicitWidth + 22; height: 28; radius: 14
        color: chipHover.hovered ? Qt.rgba(0.49, 0.42, 1, 0.22) : panel.theme.chip
        border.color: panel.theme.glassBorder
        Text { id: chipText; anchors.centerIn: parent; text: I18n.t(chip.label); color: panel.theme.inkSecondary; font.pixelSize: 12 }
        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: chip.clicked() }
        activeFocusOnTab: true
        Keys.onReturnPressed: chip.clicked()
        Accessible.role: Accessible.Button
        Accessible.name: I18n.t(chip.label)
    }
    component Detail: Row {
        property string label
        property string value
        visible: value !== ""
        width: parent.width
        Text { width: 92; text: I18n.t(parent.label); color: panel.theme.muted; font.pixelSize: 12 }
        Text { width: parent.width - 92; text: parent.value; color: panel.theme.inkSecondary; font.pixelSize: 12; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText }
    }

    Flickable {
        anchors.fill: parent; anchors.margins: 20
        contentHeight: body.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            width: parent.width
            spacing: 14

            Text { visible: panel.rows.length === 0; width: parent.width; wrapMode: Text.Wrap; color: panel.theme.muted; font.pixelSize: 13
                   text: I18n.t("Choose something to see it here.") }

            // The preview.
            Rectangle {
                visible: panel.rows.length > 0
                width: parent.width; height: 160; radius: 14; clip: true
                color: "#0B1430"; border.color: Qt.rgba(0.16, 0.23, 0.4, 0.6)
                Image {
                    id: big
                    anchors.fill: parent
                    visible: !!panel.lead && !panel.lead.isDir && F.isImage(panel.lead.name) && status === Image.Ready
                    asynchronous: true; fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(640, 640)
                    source: panel.lead && !panel.lead.isDir && F.isImage(panel.lead.name) ? F.fileUrl(panel.lead.path) : ""
                }
                Text {
                    visible: panel.isText && panel.preview !== ""
                    anchors.fill: parent; anchors.margins: 10
                    text: panel.preview; textFormat: Text.PlainText; clip: true
                    color: panel.theme.inkSecondary; font.family: "monospace"; font.pixelSize: 10; wrapMode: Text.WrapAnywhere
                }
                FileIcon {
                    visible: !big.visible && !(panel.isText && panel.preview !== "")
                    anchors.centerIn: parent; size: 92
                    name: panel.lead ? panel.lead.name : ""; path: panel.lead ? panel.lead.path : ""
                    isDir: panel.lead ? panel.lead.isDir : false
                    special: panel.lead && panel.lead.isDir && panel.pane ? F.specialFolder(panel.lead.path, panel.pane.home) : ""
                    thumbnails: false
                }
                Text { visible: panel.rows.length > 1; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                       text: "×" + panel.rows.length; color: panel.theme.ink; font.pixelSize: 15; font.weight: 700 }
            }

            // The name and details.
            Column {
                visible: panel.rows.length > 0
                width: parent.width; spacing: 6
                Text {
                    width: parent.width; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText
                    text: panel.row ? panel.row.name : I18n.t("%1 items").replace("%1", panel.rows.length)
                    color: panel.theme.ink; font.pixelSize: 15; font.weight: 600
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; color: panel.theme.inkSecondary; font.pixelSize: 12
                    text: panel.row ? panel.kind.label + (panel.row.isDir ? "" : " · " + F.humanSize(panel.row.size))
                        : panel.rows.filter(r => r.isDir).length + " " + I18n.t("folders") + " · " + panel.rows.filter(r => !r.isDir).length + " " + I18n.t("files")
                }
                Item { width: 1; height: 4 }
                Detail { label: panel.pane && panel.pane.mode === "trash" ? "Deleted" : "Modified"
                         value: panel.row && panel.row.modified ? F.dateLabel(panel.row.modified) : "" }
                Detail { label: "From"; value: panel.row && panel.pane && panel.pane.mode === "trash" ? panel.row.from : "" }
                Detail { label: "Location"; value: panel.row && panel.pane && panel.pane.mode !== "trash" ? F.parent(panel.row.path).replace(panel.pane.home, "~") : "" }
                Detail { label: "Type"; value: panel.info && panel.info.mime ? panel.info.mime : "" }
                Detail { label: "Owner"; value: panel.info && panel.info.owner ? panel.info.owner : "" }
                Detail { label: "Permissions"; value: panel.info && panel.info.mode ? panel.info.mode : "" }
                Detail {
                    label: "Size"
                    value: panel.sizeInfo && !panel.sizeInfo.error
                           ? F.humanSize(panel.sizeInfo.bytes) + " · " + panel.sizeInfo.files + " " + I18n.t("files") + ", " + panel.sizeInfo.folders + " " + I18n.t("folders")
                           : ""
                }
                Text {
                    visible: !panel.sizeInfo && (panel.rows.length > 1 || (panel.row && panel.row.isDir)) && panel.pane && panel.pane.mode !== "trash"
                    text: I18n.t("Work out the size"); color: panel.theme.focus; font.pixelSize: 12
                    TapHandler { onTapped: panel.measure() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }

            // Nexus, about this item.
            Rectangle {
                visible: panel.rows.length > 0 && panel.pane && panel.pane.mode !== "trash"
                width: parent.width; height: nexusCol.height + 24; radius: 14
                color: Qt.rgba(0.49, 0.42, 1, 0.08); border.color: Qt.rgba(0.49, 0.42, 1, 0.27)
                Column {
                    id: nexusCol
                    x: 12; y: 12; width: parent.width - 24; spacing: 8
                    Text { text: "✦ Nexus"; color: "#b9adff"; font.pixelSize: 11; font.weight: 600 }
                    Text {
                        width: parent.width; wrapMode: Text.Wrap; color: panel.theme.ink; font.pixelSize: 12; lineHeight: 1.3
                        text: panel.row && panel.row.isDir ? I18n.t("Ask Nexus what is in this folder, or to tidy it.")
                            : panel.row ? I18n.t("Ask Nexus to summarise this, or find more like it.")
                            : I18n.t("Ask Nexus about these items.")
                    }
                    Flow {
                        width: parent.width; spacing: 6
                        Chip {
                            label: panel.row && panel.row.isDir ? "What's in here?" : "Summarise"
                            onClicked: panel.askNexus(panel.row && panel.row.isDir ? "What is in the folder " + panel.row.path + "?"
                                                     : "Summarise " + panel.rows.map(r => r.path).join(", "))
                        }
                        Chip {
                            visible: !!panel.row && !panel.row.isDir
                            label: "Find similar"
                            onClicked: panel.askNexus("Find files like " + panel.row.path)
                        }
                        Chip {
                            visible: !!panel.row && panel.row.isDir
                            label: "Tidy up"
                            onClicked: panel.askNexus("Suggest how to tidy the folder " + panel.row.path + ". Do not move anything yet.")
                        }
                    }
                }
            }

            // The usual actions.
            Flow {
                visible: panel.rows.length > 0
                width: parent.width; spacing: 6
                readonly property var paths: panel.rows.map(r => r.path)
                Chip { label: "Put back"; visible: !!panel.pane && panel.pane.mode === "trash"; onClicked: panel.action("restore", parent.paths) }
                Chip { label: "Open"; visible: !!panel.pane && panel.pane.mode !== "trash"; onClicked: panel.action("open", parent.paths) }
                Chip { label: "Open with…"; visible: !!panel.row && !panel.row.isDir && panel.pane.mode !== "trash"; onClicked: panel.action("openWith", parent.paths) }
                Chip { label: "Use as wallpaper"; visible: !!panel.row && F.isImage(panel.row.name) && panel.pane.mode !== "trash"; onClicked: panel.action("wallpaper", parent.paths) }
                Chip { label: "Copy path"; visible: !!panel.pane && panel.pane.mode !== "trash"; onClicked: panel.action("copyPath", parent.paths) }
                Chip { label: "Open terminal here"; visible: !!panel.row && panel.row.isDir && panel.pane.mode !== "trash"; onClicked: panel.action("terminal", parent.paths) }
            }
        }
    }
}
