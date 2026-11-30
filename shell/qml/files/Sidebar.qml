import QtQuick
import ".."
import "../lib/files.mjs" as F

// Files' sidebar (F9): the places, the folders the person added (Ctrl+D or
// "Add to Places"), and drives, mounted with a click and ejected from here.
// Files can be dropped on any folder or drive in it.
Item {
    id: side
    property var theme
    property string home
    property string location: ""          // the active pane's place, to highlight
    property var added: []                 // paths
    property var drives: []                // the helper's drives
    signal chosen(string path, bool newTab)
    signal driveChosen(var drive)
    signal eject(var drive)
    signal removePlace(string path)
    signal dropped(var paths, string dest)

    readonly property var places: F.places(home)

    component Entry: Rectangle {
        id: entry
        property string label
        property string icon
        property string path
        property bool on: path !== "" && side.location === path
        property bool canDrop: path !== "" && path !== "recent:"
        property alias trailing: trailingSlot.data
        signal clicked(bool middle)
        signal rightClicked()
        width: side.width - 20; x: 10; height: 34; radius: 10
        color: on ? Qt.rgba(0.49, 0.42, 1, 0.14) : dropHere.containsDrag ? Qt.rgba(0.53, 0.66, 1, 0.22) : hover.hovered ? Qt.rgba(0.07, 0.11, 0.2, 0.7) : "transparent"
        border.color: on || dropHere.containsDrag ? Qt.rgba(0.49, 0.42, 1, 0.38) : "transparent"
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 17; height: 17; sourceSize: Qt.size(34, 34)
                source: "../icons/files/" + entry.icon + ".svg"; opacity: entry.on ? 1 : 0.8 }
        Text {
            x: 36; width: parent.width - x - trailingSlot.width - 8; anchors.verticalCenter: parent.verticalCenter
            text: entry.label; textFormat: Text.PlainText; elide: Text.ElideRight
            color: entry.on ? side.theme.ink : side.theme.inkSecondary; font.pixelSize: 13
        }
        Item { id: trailingSlot; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
               width: childrenRect.width; height: childrenRect.height }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { acceptedButtons: Qt.LeftButton | Qt.MiddleButton; onTapped: (p, button) => entry.clicked(button === Qt.MiddleButton) }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: entry.rightClicked() }
        DropArea {
            id: dropHere
            anchors.fill: parent
            enabled: entry.canDrop
            onDropped: d => {
                const paths = d.hasUrls ? d.urls.map(u => F.parseUriList(String(u))[0]).filter(Boolean) : F.parseUriList(d.text);
                if (paths.length) { side.dropped(paths, entry.path); d.accept(d.proposedAction) }
            }
        }
        Accessible.role: Accessible.Button
        Accessible.name: entry.label
    }
    component Heading: Text {
        x: 18; topPadding: 14; bottomPadding: 4
        color: side.theme.muted; font.pixelSize: 11; font.letterSpacing: 0.9; font.capitalization: Font.AllUppercase
    }

    Flickable {
        anchors.fill: parent
        contentHeight: column.height + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: column
            width: side.width
            spacing: 2
            Repeater {
                model: side.places.filter(p => p.icon === "home" || p.icon === "recent")
                delegate: Entry {
                    required property var modelData
                    label: I18n.t(modelData.label); icon: modelData.icon; path: modelData.path
                    onClicked: middle => side.chosen(modelData.path, middle)
                }
            }
            Heading { text: I18n.t("Folders") }
            Repeater {
                model: side.places.filter(p => p.icon !== "home" && p.icon !== "recent" && p.icon !== "trash")
                delegate: Entry {
                    required property var modelData
                    label: I18n.t(modelData.label); icon: modelData.icon; path: modelData.path
                    onClicked: middle => side.chosen(modelData.path, middle)
                }
            }
            Heading { text: I18n.t("Places"); visible: side.added.length > 0 }
            Repeater {
                model: side.added
                delegate: Entry {
                    required property var modelData
                    label: F.baseName(modelData); icon: "place"; path: modelData
                    onClicked: middle => side.chosen(modelData, middle)
                    onRightClicked: side.removePlace(modelData)
                    trailing: Text {
                        text: "×"; color: side.theme.muted; font.pixelSize: 15
                        TapHandler { onTapped: side.removePlace(modelData) }
                    }
                }
            }
            Heading { text: I18n.t("Drives") }
            Repeater {
                model: side.drives
                delegate: Entry {
                    required property var modelData
                    label: modelData.label; icon: modelData.removable ? "usb" : "drive"; path: modelData.mount || ""
                    onClicked: middle => side.driveChosen(modelData)
                    trailing: Rectangle {
                        visible: modelData.removable && modelData.mount !== ""
                        width: 24; height: 24; radius: 8
                        color: ejectHover.hovered ? Qt.rgba(0.49, 0.42, 1, 0.25) : "transparent"
                        Image { anchors.centerIn: parent; width: 14; height: 14; sourceSize: Qt.size(28, 28); source: "../icons/files/eject.svg" }
                        HoverHandler { id: ejectHover }
                        TapHandler { onTapped: side.eject(modelData) }
                        Accessible.role: Accessible.Button
                        Accessible.name: I18n.t("Eject") + " " + modelData.label
                    }
                }
            }
            Text { x: 18; visible: side.drives.length === 0; text: I18n.t("No other drives"); color: side.theme.muted; font.pixelSize: 12; topPadding: 4 }
            Item { width: 1; height: 8 }
            Entry {
                label: I18n.t("Trash"); icon: "trash"; path: "trash:"
                canDrop: true
                onClicked: middle => side.chosen("trash:", middle)
            }
        }
    }
}
