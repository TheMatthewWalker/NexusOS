import QtQuick
import ".."
import "../settings"
import "../lib/files.mjs" as F

// Files' small questions, over the window: a name (rename, new folder, new
// file, bulk rename with a preview of the new names), or a yes/no (delete for
// good, empty the Trash).
Item {
    id: dialog
    property var theme
    property string title
    property string message
    property string confirmLabel: "OK"
    property bool danger: false
    property bool asksName: false
    property var bulkNames: []             // with a pattern: the names being renamed, for the preview
    property var accept: null              // function(text)
    readonly property var preview: bulkNames.length ? F.renamePreview(field.text, bulkNames) : []
    visible: false
    anchors.fill: parent
    z: 60

    function ask(opts) {
        title = opts.title || ""; message = opts.message || ""; confirmLabel = opts.confirm || "OK";
        danger = !!opts.danger; asksName = opts.text !== undefined; bulkNames = opts.bulkNames || [];
        accept = opts.accept || null;
        field.text = opts.text || "";
        visible = true;
        if (asksName) {
            field.forceActiveFocus();
            // Select the name without its extension, as Dolphin does.
            const stem = opts.selectStem ? F.splitExt(field.text)[0].length : field.text.length;
            field.select(0, stem);
        } else card.forceActiveFocus();
    }
    function close() { visible = false }
    function confirm() {
        if (asksName && !field.text.trim()) return;
        const fn = accept; close();
        if (fn) fn(field.text.trim());
    }

    Rectangle { anchors.fill: parent; color: Qt.rgba(0.01, 0.02, 0.06, 0.55)
                MouseArea { anchors.fill: parent; onPressed: dialog.close() } }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 420; height: content.height + 40; radius: 18
        color: Qt.rgba(0.05, 0.08, 0.17, 0.98); border.color: dialog.theme.glassBorder
        MouseArea { anchors.fill: parent }   // clicks on the card stay on it
        Keys.onEscapePressed: dialog.close()
        Keys.onReturnPressed: dialog.confirm()
        Keys.onEnterPressed: dialog.confirm()
        Column {
            id: content
            x: 20; y: 20; width: parent.width - 40; spacing: 12
            Text { text: I18n.t(dialog.title); color: dialog.theme.ink; font.pixelSize: 16; font.weight: 600; width: parent.width; wrapMode: Text.Wrap }
            Text { visible: dialog.message !== ""; text: dialog.message; color: dialog.theme.inkSecondary; font.pixelSize: 13; width: parent.width; wrapMode: Text.Wrap }
            Rectangle {
                visible: dialog.asksName
                width: parent.width; height: 38; radius: 10; color: dialog.theme.chip
                border.color: field.activeFocus ? dialog.theme.focus : dialog.theme.glassBorder
                TextInput {
                    id: field
                    x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                    color: dialog.theme.ink; font.pixelSize: 14; clip: true; selectByMouse: true
                    selectionColor: Qt.rgba(0.49, 0.42, 1, 0.6)
                    onAccepted: dialog.confirm()
                    Keys.onEscapePressed: dialog.close()
                    Accessible.role: Accessible.EditableText
                    Accessible.name: I18n.t(dialog.title)
                }
            }
            Text { visible: dialog.bulkNames.length > 0; width: parent.width; wrapMode: Text.Wrap; color: dialog.theme.muted; font.pixelSize: 12
                   text: I18n.t("# becomes the number; ## pads it to two digits. Extensions are kept.") }
            Column {
                visible: dialog.preview.length > 0
                width: parent.width; spacing: 2
                Repeater {
                    model: dialog.preview.slice(0, 5)
                    delegate: Text {
                        required property var modelData
                        required property int index
                        width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                        text: dialog.bulkNames[index] + "  →  " + modelData; color: dialog.theme.inkSecondary; font.pixelSize: 12
                    }
                }
                Text { visible: dialog.preview.length > 5; text: I18n.t("and %1 more").replace("%1", dialog.preview.length - 5); color: dialog.theme.muted; font.pixelSize: 12 }
            }
            Row {
                anchors.right: parent.right; spacing: 8
                Button { theme: dialog.theme; label: "Cancel"; onClicked: dialog.close() }
                Button { theme: dialog.theme; label: dialog.confirmLabel; primary: !dialog.danger; danger: dialog.danger
                         enabled: !dialog.asksName || field.text.trim() !== ""; onClicked: dialog.confirm() }
            }
        }
    }
}
