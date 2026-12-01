import QtQuick
import ".."
import Quickshell
import Quickshell.Io
import "../lib/logs.mjs" as Logs
import "../lib/hardware.mjs" as Hw

// Settings, Health (feature 14, Health report card): how the system is, from
// Core's read-only probes, with the real figures; each problem links to Fix it.
Column {
    id: page
    property var theme
    property var host
    readonly property var bridge: host.bridge
    width: parent ? parent.width : 600
    spacing: 10

    property var report: null
    property string message: ""
    property bool loading: false
    property int reportId: -1
    function refresh() {
        if (!bridge.online) { message = "Nexus Core is not running."; return }
        loading = true; message = "";
        reportId = bridge.api("GET", "/health/report");
    }
    Component.onCompleted: refresh()
    Connections {
        target: page.bridge
        function onResult(id, type, data) { if (id === page.reportId) { page.loading = false; page.report = data } }
        function onFailed(id, message) { if (id === page.reportId) { page.loading = false; page.message = message } }
    }
    readonly property var dots: ({ ok: "#7FE0B0", failed: "#FF8FA3", timeout: "#FFA65C", unavailable: "#9AA9C9" })

    PageHeader { theme: page.theme; title: "Health"
                 summary: "How this computer is doing, from read-only checks. Problems link to Fix it." }
    Row {
        spacing: 8
        Button { theme: page.theme; label: page.loading ? "Checking…" : "Check again"; enabled: !page.loading; onClicked: page.refresh() }
        Button { theme: page.theme; primary: true; label: "Fix a problem…"; onClicked: page.host.fixIt("") }
    }
    Text { visible: page.message !== ""; text: I18n.t(page.message); color: page.theme.inkSecondary; font.pixelSize: 13 }
    Text { visible: !!page.report; color: page.theme.inkSecondary; font.pixelSize: 12
           text: page.report ? "Checked " + Qt.formatDateTime(new Date(page.report.generatedAt), "ddd d MMM, HH:mm") : "" }

    Repeater {
        model: page.report ? page.report.problems : []
        delegate: SettingRow {
            required property var modelData
            theme: page.theme; highlighted: true
            label: I18n.t("Problem · {0}", [modelData.area]); detail: modelData.cause
            Button { theme: page.theme; primary: true; label: "Fix it"; onClicked: page.host.fixIt(modelData.area + ": " + modelData.cause) }
        }
    }
    Repeater {
        model: page.report ? page.report.facts : []
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: factText.implicitHeight + 24; radius: 10; color: page.theme.chip
            Rectangle { x: 14; y: 18; width: 8; height: 8; radius: 4; color: page.dots[modelData.status] || "#9AA9C9" }
            Column {
                id: factText
                x: 32; y: 12; width: parent.width - 48; spacing: 2
                Text { text: modelData.area.charAt(0).toUpperCase() + modelData.area.slice(1); color: page.theme.ink; font.pixelSize: 13; font.weight: 500 }
                Text { width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: modelData.text
                       color: page.theme.inkSecondary; font.pixelSize: 12 }
            }
        }
    }

    // Devices with no driver: PCI from lspci, USB from sysfs (lib/hardware.mjs).
    property string pciText: ""
    property var devices: []
    property bool devicesRead: false
    function readDevices() { devicesRead = false; if (!pciRead.running) pciRead.running = true }
    Process {
        id: pciRead
        running: true
        command: ["sh", "-c", "lspci -vmmnnk 2>/dev/null; true"]       // no lspci: USB alone
        stdout: StdioCollector { onStreamFinished: { page.pciText = text; usbRead.running = true } }
    }
    Process {
        id: usbRead
        command: Hw.USB_COMMAND
        stdout: StdioCollector { onStreamFinished: { page.devices = Hw.missing(page.pciText, text); page.devicesRead = true } }
    }
    SettingRow {
        theme: page.theme; label: "Devices without a driver"; highlighted: page.host.highlight === "drivers"
        detail: !page.devicesRead ? "Looking at the devices in and plugged into this computer…"
              : page.devices.length === 0 ? "None: every device that needs a driver has one."
              : "Linux has no driver loaded for these, so they may not work. Each says what to do."
        Button { theme: page.theme; label: "Look again"; onClicked: page.readDevices() }
    }
    Repeater {
        model: page.devices
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: devText.implicitHeight + 20; radius: 10; color: page.theme.chip
            Column {
                id: devText
                x: 16; y: 10; width: parent.width - devButtons.width - 44; spacing: 2
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: page.theme.ink; font.pixelSize: 13; font.weight: 500
                       text: (modelData.vendor ? modelData.vendor + " " : "") + modelData.name }
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: page.theme.muted; font.pixelSize: 11
                       text: I18n.t(modelData.kind) + " · " + modelData.bus.toUpperCase() + " " + modelData.id }
                Text { width: parent.width; wrapMode: Text.Wrap; textFormat: Text.PlainText
                       text: I18n.t(modelData.advice); color: page.theme.inkSecondary; font.pixelSize: 12 }
            }
            Row {
                id: devButtons
                spacing: 8
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                // A driver NexusOS can add, through Guardian (the same plan as Network and Bluetooth).
                Button { visible: !!modelData.offer; theme: page.theme; primary: true
                         label: modelData.offer ? modelData.offer.label : ""
                         onClicked: page.host.proposeSystem(modelData.offer.plan) }
                Button { theme: page.theme; label: "Ask Nexus"
                     onClicked: page.host.askNexus("This device has no driver on my computer. How can I make it work? "
                                                   + modelData.bus.toUpperCase() + " " + modelData.id + ": "
                                                   + (modelData.vendor ? modelData.vendor + " " : "") + modelData.name) }
            }
        }
    }

    // Recent errors from the journal since the computer started (journalctl -p err), grouped.
    property var errors: []
    property bool errorsRead: false
    Process {
        id: journal
        running: true
        command: ["journalctl", "-b", "-p", "err", "-o", "json", "--no-pager", "-n", "500"]
        stdout: StdioCollector { onStreamFinished: { page.errors = Logs.parse(text, 20); page.errorsRead = true } }
    }
    SettingRow {
        theme: page.theme; label: "Errors since the computer started"; highlighted: page.host.highlight === "logs"
        detail: !page.errorsRead ? "Reading the system log…"
              : page.errors.length === 0 ? "None: nothing has reported an error since the computer started."
              : "What apps and the system reported, newest first. Many are harmless; ask Nexus if one worries you."
        Row {
            spacing: 8
            Button { theme: page.theme; label: "Read again"; onClicked: { page.errorsRead = false; journal.running = true } }
            Button { theme: page.theme; visible: page.errors.length > 0; label: "Copy"
                     onClicked: Quickshell.execDetached(["wl-copy", "--", Logs.summary(page.errors)]) }
        }
    }
    Repeater {
        model: page.errors
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: errText.implicitHeight + 20; radius: 10; color: page.theme.chip
            Column {
                id: errText
                x: 16; y: 10; width: parent.width - askErr.width - 44; spacing: 2
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: page.theme.ink; font.pixelSize: 13; font.weight: 500
                       text: modelData.who + (modelData.count > 1 ? " · " + modelData.count + "×" : "") +
                             (modelData.at ? " · " + Qt.formatDateTime(new Date(modelData.at), "HH:mm") : "") }
                Text { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText
                       text: modelData.message; color: page.theme.inkSecondary; font.pixelSize: 12 }
            }
            Button { id: askErr; theme: page.theme; label: "Ask Nexus"
                     anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                     onClicked: page.host.askNexus("What does this error mean, and does it need fixing? " + modelData.who + ": " + modelData.message) }
        }
    }
}
