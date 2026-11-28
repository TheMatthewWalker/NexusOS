import QtQuick
import Quickshell
import Quickshell.Io
import "../lib/weather.mjs" as Weather
import "../lib/shortcuts.mjs" as Shortcuts

// Settings, Desktop: how windows behave, and the desktop's effects.
Column {
    id: page
    property var theme
    property var host
    readonly property var desktop: host.desktop
    width: parent ? parent.width : 600
    spacing: 10

    PageHeader { theme: page.theme; title: "Desktop"; summary: "How windows open and move, and the desktop's effects." }

    SettingRow {
        theme: page.theme; label: "Windows"; highlighted: page.host.highlight === "windows"
        detail: page.desktop.windows === "floating"
            ? "Windows float and overlap, as on Windows or macOS. Drag the title bar to move one; Super+T tiles a single window."
            : "Windows tile side by side and fill the screen. Super+T floats a single window."
        Choice { theme: page.theme; name: "Windows"; current: page.desktop.windows
                 options: [{ value: "floating", label: "Floating" }, { value: "tiling", label: "Tiled" }]
                 onChose: v => page.desktop.set("windows", v) }
    }
    SettingRow {
        theme: page.theme; label: "Apps light or dark"; highlighted: page.host.highlight === "apptheme"
        detail: "The look of other apps' windows, such as Files, Text Editor and VLC. Apps already open change when they next start."
        Choice { theme: page.theme; name: "Apps"; current: page.desktop.appTheme
                 options: [{ value: "dark", label: "Dark" }, { value: "light", label: "Light" }]
                 onChose: v => page.desktop.set("appTheme", v) }
    }
    SettingRow {
        theme: page.theme; label: "Blur"; highlighted: page.host.highlight === "blur"
        detail: "Frosted glass behind windows and panels. Off saves a little graphics power."
        Switch { theme: page.theme; name: "Blur"; checked: page.desktop.blur; onToggled: page.desktop.set("blur", !page.desktop.blur) }
    }
    SettingRow {
        theme: page.theme; label: "Animations"; highlighted: page.host.highlight === "animations"
        detail: "Windows slide and fade as they open and close."
        Switch { theme: page.theme; name: "Animations"; checked: page.desktop.animations
                 onToggled: page.desktop.set("animations", !page.desktop.animations) }
    }
    SettingRow {
        theme: page.theme; label: "Do not disturb"; highlighted: page.host.highlight === "donotdisturb"
        detail: page.desktop.doNotDisturb
            ? "Notifications wait quietly behind the bell in the top bar; only urgent ones pop up."
            : "Notifications from apps pop up in the top right, and wait behind the bell in the top bar."
        Switch { theme: page.theme; name: "Do not disturb"; checked: page.desktop.doNotDisturb
                 onToggled: page.desktop.set("doNotDisturb", !page.desktop.doNotDisturb) }
    }
    // Weather in the calendar (the clock in the top bar): off until a place is chosen.
    readonly property var weatherPlace: { try { return JSON.parse(page.desktop.weatherPlace || "null") } catch (e) { return null } }
    property string weatherNote: ""
    Process {
        id: placeFind
        stdout: StdioCollector {
            onStreamFinished: {
                const p = Weather.parseGeocode(text);
                if (!p) { page.weatherNote = "That place was not found. Try a town or city name."; return }
                page.weatherNote = "";
                page.desktop.set("weatherPlace", JSON.stringify(p));
                placeName.clear();
            }
        }
        onExited: (code) => { if (code !== 0) page.weatherNote = "The weather service could not be reached: is this computer online?" }
    }
    SettingRow {
        theme: page.theme; label: "Weather in the calendar"; highlighted: page.host.highlight === "weather"
        detail: page.weatherNote || (page.weatherPlace
            ? "For " + page.weatherPlace.name + ", from Open-Meteo, which is told only the place's rough position."
            : "Off. Choose a place to see its weather under the calendar, from Open-Meteo (no account; only the place's rough position is sent).")
        Button { visible: !!page.weatherPlace; theme: page.theme; label: "Turn off"; onClicked: page.desktop.set("weatherPlace", "") }
    }
    Row {
        spacing: 8; leftPadding: 4
        TextField { id: placeName; theme: page.theme; width: 300; label: page.weatherPlace ? "Another place" : "Town or city"
                    onAccepted: findButton.clicked() }
        Button { id: findButton; anchors.bottom: parent.bottom; theme: page.theme; label: "Find"
                 enabled: placeName.text.trim() !== "" && !placeFind.running
                 onClicked: { placeFind.command = [Quickshell.env("NEXUS_CURL") || "curl", "-fsS", "--max-time", "10", Weather.geocodeUrl(placeName.text)];
                              placeFind.running = true } }
    }
    SettingRow {
        theme: page.theme; label: "Keyboard shortcuts"; highlighted: page.host.highlight === "shortcuts"
        detail: "Super+Return terminal · Super+E files · Super+Q close · Super+M maximise · Super+F fullscreen · " +
                "Super+1–5 workspaces · Super+L lock. The ones below can be changed: choose Change, then press the new keys."
    }
    // Changing one: the next key press with Super, Ctrl or Alt becomes it; Esc cancels.
    readonly property var keyActions: Shortcuts.current(page.desktop.shortcuts)
    property string capturing: ""
    property string keyNote: ""
    Repeater {
        model: page.keyActions
        delegate: SettingRow {
            required property var modelData
            theme: page.theme; label: modelData.label
            detail: page.capturing === modelData.name ? (page.keyNote || "Press the new keys now (Esc to cancel)…")
                                                      : Shortcuts.label(modelData) + (modelData.changed ? " (changed)" : "")
            Row {
                spacing: 8
                Button { visible: modelData.changed && page.capturing === ""; theme: page.theme; label: "Reset"
                         onClicked: page.desktop.setShortcut(modelData.name, null) }
                Button { theme: page.theme; label: page.capturing === modelData.name ? "Cancel" : "Change"
                         enabled: page.capturing === "" || page.capturing === modelData.name
                         onClicked: { page.keyNote = ""; page.capturing = page.capturing === modelData.name ? "" : modelData.name;
                                      if (page.capturing) keyCatcher.forceActiveFocus() } }
            }
        }
    }
    Item {
        id: keyCatcher
        width: 1; height: 1
        focus: page.capturing !== ""
        Keys.onPressed: event => {
            if (!page.capturing) return;
            event.accepted = true;
            if (event.key === Qt.Key_Escape) { page.capturing = ""; page.keyNote = ""; return }
            const c = Shortcuts.fromEvent(event.key, event.modifiers);
            if (!c) return;   // a modifier on its own, or no Super/Ctrl/Alt yet
            const problem = Shortcuts.clash(page.capturing, c, page.keyActions);
            if (problem) { page.keyNote = problem + " Try other keys, or Esc."; return }
            page.desktop.setShortcut(page.capturing, c);
            page.capturing = ""; page.keyNote = "";
        }
    }
}
