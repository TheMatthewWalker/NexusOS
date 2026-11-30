import QtQuick
import ".."

// Files' right-click menu: a list of { label, shortcut, run, danger, enabled }
// or { separator: true }, shown where the click was. The keyboard works too
// (arrows, Enter, Escape). A run() may return a new list to show in its place
// (Open with…).
Item {
    id: menu
    property var theme
    property var items: []
    property int hovered: -1
    visible: false
    anchors.fill: parent
    z: 50
    signal closed()

    function show(x, y, list) {
        items = list; hovered = -1;
        visible = true;
        box.x = Math.max(8, Math.min(x, width - box.width - 8));
        box.y = Math.max(8, Math.min(y, height - box.height - 8));
        box.forceActiveFocus();
    }
    function close() { if (!visible) return; visible = false; closed() }
    function choose(i) {
        const item = items[i];
        if (!item || item.separator || item.enabled === false) return;
        const next = item.run ? item.run() : null;
        if (Array.isArray(next) && next.length) { items = next; hovered = -1; box.y = Math.max(8, Math.min(box.y, height - box.height - 8)) }
        else close();
    }

    // Anywhere outside closes it.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: menu.close(); onWheel: menu.close() }

    Rectangle {
        id: box
        width: 250; height: list.height + 12; radius: 12
        color: Qt.rgba(0.05, 0.08, 0.17, 0.97); border.color: menu.theme.glassBorder
        Keys.onEscapePressed: menu.close()
        Keys.onUpPressed: { let i = menu.hovered; do { i = (i - 1 + menu.items.length) % menu.items.length } while (menu.items[i].separator || menu.items[i].enabled === false); menu.hovered = i }
        Keys.onDownPressed: { let i = menu.hovered; do { i = (i + 1) % menu.items.length } while (menu.items[i].separator || menu.items[i].enabled === false); menu.hovered = i }
        Keys.onReturnPressed: menu.choose(menu.hovered)
        Keys.onEnterPressed: menu.choose(menu.hovered)
        Column {
            id: list
            x: 6; y: 6; width: parent.width - 12
            Repeater {
                model: menu.items
                delegate: Item {
                    id: entry
                    required property var modelData
                    required property int index
                    width: list.width; height: modelData.separator ? 9 : 30
                    Rectangle { visible: entry.modelData.separator === true; anchors.centerIn: parent; width: parent.width - 12; height: 1; color: Qt.rgba(0.16, 0.23, 0.4, 0.8) }
                    Rectangle {
                        visible: !entry.modelData.separator
                        anchors.fill: parent; radius: 8
                        color: menu.hovered === entry.index && entry.modelData.enabled !== false ? Qt.rgba(0.49, 0.42, 1, 0.25) : "transparent"
                        Text {
                            x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20 - keyText.width
                            text: entry.modelData.label || ""; textFormat: Text.PlainText; elide: Text.ElideRight
                            color: entry.modelData.enabled === false ? Qt.rgba(0.6, 0.66, 0.79, 0.45) : entry.modelData.danger ? menu.theme.error : menu.theme.ink
                            font.pixelSize: 13
                        }
                        Text { id: keyText; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                               text: entry.modelData.shortcut || ""; color: menu.theme.muted; font.pixelSize: 11 }
                        HoverHandler { onHoveredChanged: if (hovered) menu.hovered = entry.index }
                        TapHandler { onTapped: menu.choose(entry.index) }
                    }
                }
            }
        }
    }
}
