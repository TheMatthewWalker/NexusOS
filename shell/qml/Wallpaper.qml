import QtQuick
import Quickshell
import Quickshell.Wayland
import "lib/wallpaper.mjs" as W

// The desktop background (approved dark theme, 22 Oct). It is drawn once per
// output and then never repaints, so it costs nothing while idle.
// A picture chosen with "Use as wallpaper" (Images, or Settings, Desktop) is kept
// as ~/.config/nexusos/wallpaper; desktop.wallpaper picks it ("auto") or one of
// the built-in backgrounds (lib/wallpaper.mjs), and desktop.wallpaperFit how a
// picture fills the screen.
Variants {
    id: wallpapers
    property var desktop: null
    readonly property string choice: desktop ? desktop.wallpaper : "auto"
    readonly property string fit: desktop ? desktop.wallpaperFit : "crop"
    property string picture: "file://" + (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/nexusos/wallpaper"
    property int version: 0
    function set(path) {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && ln -sf \"$1\" \"$2\"", "sh", path, picture.slice(7)]);
        if (desktop && desktop.wallpaper !== "auto") desktop.set("wallpaper", "auto");
        reload.restart();
    }
    function choose(name) { if (desktop) desktop.set("wallpaper", name) }
    property Timer reload: Timer { interval: 400; onTriggered: wallpapers.version++ }
    model: Quickshell.screens
    PanelWindow {
        id: out
        required property var modelData
        screen: modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "nexus-wallpaper"
        color: "#04050C"
        readonly property string shown: W.shown(wallpapers.choice, picture.status === Image.Ready)

        Image {
            id: picture
            anchors.fill: parent; z: 1
            source: wallpapers.choice === "auto" || wallpapers.choice === "picture" ? wallpapers.picture + "?v=" + wallpapers.version : ""
            cache: false; asynchronous: true
            fillMode: W.fillMode(wallpapers.fit)
            visible: out.shown === "picture"
        }
        Canvas {
            id: sky
            anchors.fill: parent
            renderStrategy: Canvas.Immediate
            visible: out.shown !== "picture"
            property string drawn: out.shown
            onDrawnChanged: requestPaint()
            onPaint: W.paint(getContext("2d"), width, height, out.shown)
        }
    }
}
