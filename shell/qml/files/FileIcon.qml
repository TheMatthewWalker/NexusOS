import QtQuick
import "../lib/files.mjs" as F

// The picture for one item in Files: a drawn folder (tinted for the special
// folders), a page with its extension, or the picture itself for images.
Item {
    id: icon
    property string name
    property string path
    property bool isDir: false
    property string special: ""          // "documents", "downloads"... for folders under home
    property bool thumbnails: true
    property real size: 64
    readonly property var kind: F.kindOf(name, isDir)
    readonly property var colours: F.KIND_COLOURS[kind.kind]
    width: size; height: size

    // A folder: a tab and a body.
    Item {
        visible: icon.isDir
        anchors.centerIn: parent
        width: icon.size * 0.94; height: icon.size * 0.72
        Rectangle { x: 0; y: 0; width: parent.width * 0.42; height: parent.height * 0.3; radius: parent.height * 0.12
                    color: icon.special ? "#a296ff" : "#7f97f8" }
        Rectangle {
            y: parent.height * 0.13; width: parent.width; height: parent.height * 0.87; radius: parent.height * 0.14
            gradient: Gradient {
                GradientStop { position: 0; color: icon.special ? "#b3a9ff" : "#8fa6ff" }
                GradientStop { position: 1; color: icon.special ? "#7C6BFF" : "#5d74e6" }
            }
            Image {
                visible: icon.special !== ""
                anchors.centerIn: parent; anchors.verticalCenterOffset: parent.height * 0.06
                width: parent.height * 0.48; height: width; sourceSize: Qt.size(48, 48); opacity: 0.85
                source: icon.special && icon.special !== "code" && icon.special !== "public" && icon.special !== "templates"
                        ? "../icons/files/" + icon.special + ".svg" : ""
            }
        }
    }

    // A picture: the picture, small, loaded off the main thread.
    Rectangle {
        id: thumbFrame
        visible: !icon.isDir && icon.thumbnails && F.isImage(icon.name) && thumb.status !== Image.Error
        anchors.centerIn: parent
        width: icon.size * 0.98; height: icon.size * 0.76; radius: 8; clip: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#ff9a76" }
            GradientStop { position: 0.5; color: "#c86dd7" }
            GradientStop { position: 1; color: "#5a6cf0" }
        }
        Image {
            id: thumb
            anchors.fill: parent
            asynchronous: true; cache: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(256, 256)
            source: icon.thumbnails && !icon.isDir && F.isImage(icon.name) ? F.fileUrl(icon.path) : ""
        }
    }

    // Anything else: a page with a folded corner and its extension.
    Item {
        visible: !icon.isDir && !thumbFrame.visible
        anchors.centerIn: parent
        width: icon.size * 0.66; height: icon.size * 0.82
        Rectangle {
            anchors.fill: parent; radius: 7
            gradient: Gradient {
                GradientStop { position: 0; color: icon.colours[0] }
                GradientStop { position: 1; color: icon.colours[1] }
            }
        }
        Rectangle { anchors.right: parent.right; anchors.top: parent.top; width: parent.width * 0.3; height: width
                    color: Qt.rgba(1, 1, 1, 0.35); radius: 3 }
        Text {
            visible: icon.size >= 34
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: parent.height * 0.1
            width: parent.width - 4; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: icon.kind.ext.toUpperCase().slice(0, 4)
            font.pixelSize: Math.max(7, icon.size * 0.14); font.weight: 700
            color: icon.kind.kind === "other" || icon.kind.kind === "text" ? "#3a4a7a" : Qt.rgba(1, 1, 1, 0.92)
        }
    }
}
