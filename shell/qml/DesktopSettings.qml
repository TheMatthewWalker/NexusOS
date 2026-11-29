import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "lib/region.mjs" as R
import "lib/displays.mjs" as Mon
import "lib/access.mjs" as Access
import "lib/shortcuts.mjs" as Shortcuts

// The person's desktop choices from Settings, kept in
// ~/.config/nexusos/desktop.json and applied to Hyprland at run time with
// hyprctl. None of them needs a system change: they are per person, take
// effect at once and are applied again at every login.
//   windows     "floating" (default, like Windows or macOS) or "tiling"
//   blur, animations   Hyprland decoration and animations
//   scale       the screen scale (1, 1.25, 1.5, 1.75 or 2)
//   nightLight, warmth   hyprsunset's colour temperature, in kelvin
//   appTheme    "dark" or "light": GTK, libadwaita and Qt apps (dconf color-scheme and gtk-theme)
//   zoom, colourFilter   the magnifier (cursor:zoom_factor) and a colour
//               filter (decoration:screen_shader, filters/*.frag)
// The NixOS options (services.nexus-desktop.*) give the starting values.
Item {
    id: desktop
    readonly property string hyprctl: Quickshell.env("NEXUS_HYPRCTL") || "hyprctl"
    readonly property string hyprsunset: Quickshell.env("NEXUS_HYPRSUNSET") || "hyprsunset"
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/nexusos"

    property alias windows: store.windows
    property alias blur: store.blur
    property alias animations: store.animations
    property alias scale: store.scale
    property alias nightLight: store.nightLight
    property alias warmth: store.warmth
    property alias highContrast: store.highContrast
    property alias cursorSize: store.cursorSize
    property alias doNotDisturb: store.doNotDisturb
    property alias screenOffMinutes: store.screenOffMinutes
    property alias sleepBatteryMinutes: store.sleepBatteryMinutes
    property alias sleepPluggedMinutes: store.sleepPluggedMinutes
    property alias lidAction: store.lidAction
    property alias keyboardLayouts: store.keyboardLayouts
    property alias monitorLayout: store.monitorLayout
    property alias crashNotices: store.crashNotices
    property alias tapToClick: store.tapToClick
    property alias naturalScroll: store.naturalScroll
    property alias scrollSpeed: store.scrollSpeed
    property alias pointerSpeed: store.pointerSpeed
    property alias pointerAcceleration: store.pointerAcceleration
    property alias leftHanded: store.leftHanded
    property alias mouseNaturalScroll: store.mouseNaturalScroll
    property alias zoom: store.zoom
    property alias appTheme: store.appTheme
    property alias colourFilter: store.colourFilter
    property alias vrr: store.vrr
    property alias tabletScreen: store.tabletScreen
    property alias weatherPlace: store.weatherPlace
    property alias shortcuts: store.shortcuts
    property alias repeatDelay: store.repeatDelay
    property alias repeatRate: store.repeatRate
    property alias wallpaper: store.wallpaper
    property alias olderApps: store.olderApps
    property alias wallpaperFit: store.wallpaperFit
    // Changeable keyboard shortcuts (lib/shortcuts.mjs): to = { mods, key }, or null for the default.
    function setShortcut(name, to) {
        const now = Shortcuts.current(store.shortcuts).find(a => a.name === name);
        const def = Shortcuts.ACTIONS.find(a => a.name === name);
        if (!now || !def) return;
        const target = to || def;
        let saved = {};
        try { saved = JSON.parse(store.shortcuts || "{}") || {} } catch (e) {}
        if (to) saved[name] = { mods: to.mods, key: to.key }; else delete saved[name];
        store.shortcuts = JSON.stringify(saved);
        file.writeAdapter();
        run(["--batch", Shortcuts.rebind(name, now, target).join(" ; ")]);
    }
    // Super+Plus / Super+Minus: the next magnifier level.
    function zoomBy(direction) { set("zoom", Access.zoomStep(store.zoom, direction)) }
    property var monitors: []            // the screens connected now (hyprctl monitors all -j), for Settings, Display
    readonly property string baseLayout: Quickshell.env("NEXUS_KEYBOARD_LAYOUT") || "us"
    // False while game mode has blur and animations off, so applying settings does not undo it.
    property bool gameMode: false
    // Each change goes in the activity journal with its old value, so the Timeline can undo it.
    property var bridge: null
    function describe(key, value) {
        switch (key) {
        case "windows": return "Windows: " + (value === "tiling" ? "tiled" : "floating");
        case "blur": return "Blur " + (value ? "on" : "off");
        case "animations": return "Animations " + (value ? "on" : "off");
        case "scale": return "Screen scale " + Math.round(value * 100) + "%";
        case "nightLight": return "Night light " + (value ? "on" : "off");
        case "warmth": return "Night light warmth " + value + " K";
        case "highContrast": return "High contrast " + (value ? "on" : "off");
        case "cursorSize": return "Pointer size " + value;
        case "doNotDisturb": return "Do not disturb " + (value ? "on" : "off");
        case "screenOffMinutes": return "Screen off after " + (value ? value + " minutes" : "never");
        case "sleepBatteryMinutes": return "Sleep on battery after " + (value ? value + " minutes" : "never");
        case "sleepPluggedMinutes": return "Sleep plugged in after " + (value ? value + " minutes" : "never");
        case "keyboardLayouts": return "Keyboard layouts: " + [baseLayout].concat(value ? value.split(",") : []).join(", ");
        case "monitorLayout": return "Screen arrangement";
        case "crashNotices": return "Crash notices " + (value ? "on" : "off");
        case "tapToClick": return "Tap to click " + (value ? "on" : "off");
        case "naturalScroll": return "Touchpad natural scrolling " + (value ? "on" : "off");
        case "mouseNaturalScroll": return "Mouse natural scrolling " + (value ? "on" : "off");
        case "scrollSpeed": return "Touchpad scrolling speed " + Math.round(value * 100) + "%";
        case "pointerSpeed": return "Pointer speed " + (value > 0 ? "+" : "") + Math.round(value * 100);
        case "pointerAcceleration": return "Pointer acceleration " + (value ? "on" : "off");
        case "appTheme": return "Apps " + (value === "light" ? "light" : "dark");
        case "zoom": return value > 1 ? "Magnifier " + Math.round(value * 100) + "%" : "Magnifier off";
        case "colourFilter": return "Colour filter: " + Access.filterLabel(value);
        case "weatherPlace": { let p = null; try { p = JSON.parse(value || "null") } catch (e) {} return p ? "Weather for " + p.name : "Weather off" }
        case "repeatDelay": return "Key repeat starts after " + value + " ms";
        case "repeatRate": return value > 0 ? "Keys repeat " + value + " times a second" : "Keys do not repeat";
        case "olderApps": return "Older apps " + (value === "sharp" ? "sharp" : "scaled");
        case "wallpaper": return "Wallpaper: " + (value === "auto" ? "your picture" : value);
        case "wallpaperFit": return "Wallpaper " + ({ crop: "fills the screen", fit: "fits the screen", centre: "centred" })[value];
        case "tabletScreen": return "Pen tablet: " + (value ? value : "all screens");
        case "vrr": return "Variable refresh rate: " + ({ off: "off", fullscreen: "in full-screen games and videos", always: "always" })[value];
        case "leftHanded": return "Left-handed mouse " + (value ? "on" : "off");
        case "lidAction": return "Closing the lid: " + ({ sleep: "sleep", lock: "lock the screen", nothing: "do nothing" })[value];
        default: return key;
        }
    }

    // Settings an organisation fixed for this computer (nexusos.managed.settings,
    // /etc/nexus/managed.json): applied at login and never changed from here.
    property var managed: ({})
    property string managedNote: ""
    // The organisation's values over the person's own (same type only); true when any changed.
    function applyManaged() {
        let changed = false;
        for (const k of Object.keys(managed))
            if ((k in store) && typeof store[k] === typeof managed[k] && store[k] !== managed[k]) { store[k] = managed[k]; changed = true }
        return changed;
    }
    function isManaged(key) { return Object.prototype.hasOwnProperty.call(managed, key) }
    FileView {
        path: Quickshell.env("NEXUS_MANAGED_SETTINGS") || "/etc/nexus/managed.json"
        blockLoading: true
        onLoaded: {
            try { const m = JSON.parse(text()); desktop.managed = (m && typeof m === "object" && !Array.isArray(m)) ? m : ({}) } catch (e) { desktop.managed = ({}) }
            // Read after the person's own settings were applied: apply these on top.
            if (desktop.applied && desktop.applyManaged()) { desktop.apply(); desktop.applyTheme() }
        }
    }
    Timer { id: managedNoteClear; interval: 6000; onTriggered: desktop.managedNote = "" }
    function set(key, value, fromUndo) {
        if (isManaged(key)) { managedNote = "This setting is set by your organisation."; managedNoteClear.restart(); return }
        if (store[key] === value) return;
        const wasTiling = store.windows === "tiling";
        const before = store[key];
        if (bridge && bridge.online && !fromUndo && key !== "warmth" && key !== "zoom")
            bridge.api("POST", "/journal", { kind: "setting", summary: describe(key, value), before: { value: before },
                                             after: { value: value }, reversible: true, ref: "desktop:" + key });
        store[key] = value;
        file.writeAdapter();
        if (key === "windows") applyWindows(wasTiling);
        else if (key === "keyboardLayouts" && !value) run(["keyword", "input:kb_layout", baseLayout]);
        else if (key === "monitorLayout") readMonitors();
        else if (key === "wallpaper" || key === "wallpaperFit") {}       // Wallpaper.qml follows the store
        else if (key === "olderApps") { apply(); applyXft() }
        else if (key === "appTheme" || key === "cursorSize") { applyTheme(); if (key === "cursorSize") apply() }
        else { apply(); if (key === "scale") { readMonitors(); if (store.olderApps === "sharp") applyXft() } }
    }

    FileView {
        id: file
        path: desktop.configDir + "/desktop.json"
        blockLoading: true
        // Applied once the file is read; a missing file means first login:
        // write the defaults, which also creates the folder.
        onLoaded: desktop.applyAll()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); desktop.applyAll() }
        adapter: JsonAdapter {
            id: store
            property string windows: Quickshell.env("NEXUS_WINDOWS") === "tiling" ? "tiling" : "floating"
            property bool blur: Quickshell.env("NEXUS_BLUR") !== "0"
            property bool animations: Quickshell.env("NEXUS_REDUCED_MOTION") !== "1"
            property real scale: 1
            property bool nightLight: false
            property int warmth: 4500
            property bool highContrast: false
            property int cursorSize: 24
            property bool doNotDisturb: false
            property int screenOffMinutes: 5
            property int sleepBatteryMinutes: 15
            property int sleepPluggedMinutes: 30
            property string lidAction: "sleep"
            property string keyboardLayouts: ""    // extra XKB layouts, "fr,de"; Alt+Shift switches
            property string monitorLayout: "{}"    // lib/displays.mjs: where each screen goes, its mode and scale
            property bool crashNotices: false      // say when an app crashes (CrashWatcher.qml); off until chosen
            // Settings, Mouse and touchpad (Hyprland input:)
            property bool tapToClick: true
            property bool naturalScroll: true
            property real scrollSpeed: 1           // touchpad scroll_factor, 0.5 to 2
            property real pointerSpeed: 0          // input:sensitivity, -1 to 1
            property bool pointerAcceleration: true
            property bool leftHanded: false
            property bool mouseNaturalScroll: false
            property string appTheme: "dark"       // "dark" or "light"
            property real zoom: 1                  // the magnifier: 1 (off), 1.5, 2, 3 or 4
            property string colourFilter: "none"   // lib/access.mjs filters
            // Variable refresh rate (FreeSync, G-Sync compatible): misc:vrr off 0, always 1, full screen 2.
            property string vrr: "fullscreen"
            // A pen tablet's whole area maps to this screen (a Hyprland monitor name), or "" for all of them.
            property string tabletScreen: ""
            // Weather in the calendar: "" (off) or JSON { name, latitude, longitude } (lib/weather.mjs).
            property string weatherPlace: ""
            // Changed keyboard shortcuts: JSON { name: { mods, key } } (lib/shortcuts.mjs); "{}" for the defaults.
            property string shortcuts: "{}"
            // Holding a key: how long before it repeats (ms), and how fast (per second; 0 never repeats).
            property int repeatDelay: 600
            property int repeatRate: 25
            // The background: "auto" (a chosen picture, else the stars) or a built-in (lib/wallpaper.mjs).
            property string wallpaper: "auto"
            property string wallpaperFit: "crop"     // "crop", "fit" or "centre"
            // X11 apps on a scaled screen: "scaled" (Hyprland stretches them: right size, a little blurry)
            // or "sharp" (their own pixels; Xft.dpi tells those that can to draw larger).
            property string olderApps: "scaled"
        }
    }

    Process { id: hypr }
    function run(args) {
        // Each change is a separate short hyprctl call; queue them so none is lost.
        queue.push(args);
        if (!hypr.running) next();
    }
    property var queue: []
    function next() {
        if (queue.length === 0) return;
        hypr.command = [hyprctl].concat(queue.shift());
        hypr.running = true;
    }
    Connections { target: hypr; function onExited() { desktop.next() } }

    readonly property string floatRules: "keyword windowrule float on, match:class .* ; keyword windowrule center on, match:class .*"
    function keywords() {
        const k = [];
        if (!gameMode) {
            k.push("keyword decoration:blur:enabled " + store.blur);
            k.push("keyword animations:enabled " + store.animations);
        }
        if (store.scale !== 1) k.push("keyword monitor ,preferred,auto," + store.scale);
        k.push("keyword input:touchpad:tap-to-click " + store.tapToClick,
               "keyword input:touchpad:natural_scroll " + store.naturalScroll,
               "keyword input:touchpad:scroll_factor " + Math.min(2, Math.max(0.5, store.scrollSpeed)),
               "keyword input:sensitivity " + Math.min(1, Math.max(-1, store.pointerSpeed)),
               "keyword input:accel_profile " + (store.pointerAcceleration ? "adaptive" : "flat"),
               "keyword input:left_handed " + store.leftHanded,
               "keyword input:natural_scroll " + store.mouseNaturalScroll,
               "keyword cursor:zoom_factor " + Math.min(4, Math.max(1, store.zoom)),
               "keyword input:tablet:output " + (/^[A-Za-z0-9-]+$/.test(store.tabletScreen) ? store.tabletScreen : "[[EMPTY]]"),
               "keyword input:repeat_delay " + Math.min(2000, Math.max(150, store.repeatDelay)),
               "keyword input:repeat_rate " + Math.min(60, Math.max(0, store.repeatRate)),
               "keyword misc:vrr " + (store.vrr === "off" ? 0 : store.vrr === "always" ? 1 : 2),
               // Older (X11) apps on a scaled screen: drawn at the screen's own pixels (sharp), or stretched (blurry).
               "keyword xwayland:force_zero_scaling " + (store.olderApps === "sharp" ? "true" : "false"),
               "keyword decoration:screen_shader " + Access.shader(store.colourFilter, Quickshell.shellDir));
        const kb = R.keyboard(baseLayout, store.keyboardLayouts);
        if (kb) k.push("keyword input:kb_layout " + kb.layout, "keyword input:kb_options " + kb.options);
        return k;
    }
    function apply() { run(["--batch", keywords().join(" ; ")]) }
    // Floating is a window rule added at run time. Going back to tiling needs
    // the rule gone: reload Hyprland's own configuration, then apply the rest
    // again. Windows that are already open follow the new mode too.
    function applyWindows(wasTiling) {
        const floating = store.windows === "floating";
        if (!floating && !wasTiling) run(["reload"]);
        run(["--batch", (floating ? [floatRules] : []).concat(keywords()).join(" ; ")]);
        for (const t of Hyprland.toplevels.values) {
            if (!t.address) continue;
            const address = t.address.startsWith("0x") ? t.address : "0x" + t.address;
            run(["dispatch", (floating ? "setfloating" : "settiled") + " address:" + address]);
        }
    }
    // Screens: read what is connected, then apply the arrangement. Again
    // whenever a screen is plugged in or out.
    Process {
        id: monitorReader
        command: [desktop.hyprctl, "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                desktop.monitors = Mon.parse(text);
                let layout = {};
                try { layout = JSON.parse(store.monitorLayout || "{}") } catch (e) {}
                if (desktop.monitors.length < 2 && Object.keys(layout).length === 0) return;
                const r = Mon.rules(desktop.monitors, layout, store.scale);
                if (r.length) desktop.run(["--batch", r.map(x => "keyword " + x).join(" ; ")]);
            }
        }
    }
    function readMonitors() { if (!monitorReader.running) monitorReader.running = true; else monitorAgain.restart() }
    Timer { id: monitorAgain; interval: 600; onTriggered: desktop.readMonitors() }
    Connections { target: Quickshell; function onScreensChanged() { monitorAgain.restart() } }

    // Xft.dpi for X11 apps that read it (Qt, GTK, Java, many games): larger text when drawn sharp.
    Process { id: xft; stdinEnabled: true; property string dpi: "96"
              onStarted: { write("Xft.dpi: " + dpi + "\n"); stdinEnabled = false } onExited: stdinEnabled = true }
    function applyXft() {
        if (xft.running) return;
        xft.dpi = String(store.olderApps === "sharp" ? Math.round(96 * Math.max(1, store.scale)) : 96);
        xft.command = ["xrdb", "-merge"];
        xft.running = true;
    }
    property bool applied: false
    function applyAll() {
        if (applied) return;
        applied = true;
        applyManaged();
        run(["--batch", (store.windows === "floating" ? [floatRules] : []).concat(keywords()).join(" ; ")]);
        if (store.olderApps === "sharp") applyXft();
        if (store.cursorSize !== 24) run(["setcursor", "Adwaita", String(store.cursorSize)]);
        const keys = Shortcuts.allRebinds(Shortcuts.current(store.shortcuts));
        if (keys.length) run(["--batch", keys.join(" ; ")]);
        applyTheme();
        readMonitors();
    }

    // Light or dark apps: GTK 3 (adw-gtk3), GTK 4 and libadwaita read these
    // (everyday.nix sets dark as the default for everyone).
    Process { id: themer }
    function applyTheme() {
        const light = store.appTheme === "light";
        // The pointer's size too, so GTK and Qt apps match the desktop's (Settings, Accessibility).
        themer.command = ["sh", "-c", "dconf write /org/gnome/desktop/interface/color-scheme \"$1\" && " +
                          "dconf write /org/gnome/desktop/interface/gtk-theme \"$2\" && " +
                          "dconf write /org/gnome/desktop/interface/cursor-size \"$3\"", "sh",
                          light ? "'prefer-light'" : "'prefer-dark'", light ? "'adw-gtk3'" : "'adw-gtk3-dark'",
                          String(Math.max(16, Math.min(96, Math.round(store.cursorSize))))];
        themer.running = true;
    }

    // Night light: hyprsunset runs while it is on; changing the warmth restarts it.
    Process {
        id: sunset
        running: store.nightLight
        command: [desktop.hyprsunset, "-t", String(store.warmth)]
    }
    onWarmthChanged: if (sunset.running) { sunset.running = false; restartSunset.start() }
    Timer { id: restartSunset; interval: 150; onTriggered: sunset.running = store.nightLight }
}
