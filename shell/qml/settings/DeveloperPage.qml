import QtQuick
import ".."
import Quickshell
import Quickshell.Io
import "../lib/developer.mjs" as D

// Settings, Developer (nix/modules/developer.nix): SSH keys, project tools,
// containers, serial boards and virtual machines. Everything here runs as
// you, except turning on virtual machines, which is a Guardian change.
Column {
    id: page
    property var theme
    property var host
    width: parent ? parent.width : 600
    spacing: 10

    readonly property string home: Quickshell.env("HOME") || ""
    property var keys: []
    property string message: ""
    property string lang: "python"
    function refresh() { lister.running = true }
    Component.onCompleted: refresh()

    Process { id: lister; command: ["sh", "-c", "for f in \"$HOME\"/.ssh/*.pub; do [ -f \"$f\" ] && { echo \"== $f\"; cat \"$f\"; }; done; true"]
              stdout: StdioCollector { onStreamFinished: page.keys = D.keys(text) } }
    // A new key for this computer: Ed25519, without a passphrase (the disk is
    // encrypted, and the keyring's agent keeps it for the session); never
    // replacing one that is there.
    Process {
        id: keygen
        command: ["sh", "-c", "mkdir -p \"$HOME/.ssh\" && chmod 700 \"$HOME/.ssh\" && [ ! -e \"$HOME/.ssh/id_ed25519\" ] && " +
                              "ssh-keygen -q -t ed25519 -N '' -C \"$(id -un)@$(cat /proc/sys/kernel/hostname)\" -f \"$HOME/.ssh/id_ed25519\""]
        onExited: code => { page.message = code === 0 ? "Key created. Copy it, then add it to GitHub, GitLab or the server." : "You already have a key (id_ed25519)."; page.refresh() }
    }
    Process { id: copier }
    function copy(text) { copier.command = ["wl-copy", "--", text]; copier.running = true; message = "Copied." }

    // Virtual machines are on when Guardian has added them (the guide is then installed).
    property bool vmsOn: false
    Process { running: true; command: ["sh", "-c", "command -v nexus-windows-vm"]; onExited: (code) => page.vmsOn = code === 0 }

    PageHeader { theme: page.theme; title: "Developer"; summary: "Tools for writing software: keys, projects, containers, boards and virtual machines." }
    Text { visible: page.message !== ""; text: I18n.t(page.message); color: page.theme.inkSecondary; font.pixelSize: 13; width: page.width; wrapMode: Text.Wrap }

    // Your name and email in commits: git config --global, as you.
    property string gitName: ""
    property string gitEmail: ""
    Process { id: gitRead; running: true; command: ["sh", "-c", "git config --global user.name; echo '\u0001'; git config --global user.email; true"]
              stdout: StdioCollector { onStreamFinished: { const parts = text.split("\u0001"); page.gitName = (parts[0] || "").trim()
                                                            page.gitEmail = (parts[1] || "").trim(); gitNameField.text = page.gitName; gitEmailField.text = page.gitEmail } } }
    Process { id: gitWrite; onExited: code => { page.message = code === 0 ? "Saved: your commits are signed with this name and email." : "git could not save them."; gitRead.running = true } }
    SettingRow {
        theme: page.theme; label: "Your name in commits"; highlighted: page.host.highlight === "git"
        detail: page.gitName ? page.gitName + " <" + page.gitEmail + ">" : "Git asks for a name and email before the first commit. Set them once here."
    }
    Column {
        spacing: 8; leftPadding: 4
        TextField { id: gitNameField; theme: page.theme; label: "Name, such as Ada Lovelace" }
        TextField { id: gitEmailField; theme: page.theme; label: "Email, such as the one you use on GitHub" }
        Text { readonly property string problem: D.identityProblem(gitNameField.text, gitEmailField.text)
               visible: problem !== "" && (gitNameField.text !== "" || gitEmailField.text !== "")
               text: problem; color: page.theme.error; font.pixelSize: 12 }
        Button { theme: page.theme; label: "Save"
                 enabled: !gitWrite.running && D.identityProblem(gitNameField.text, gitEmailField.text) === ""
                          && (gitNameField.text.trim() !== page.gitName || gitEmailField.text.trim() !== page.gitEmail)
                 onClicked: { gitWrite.command = ["sh", "-c", "git config --global user.name \"$1\" && git config --global user.email \"$2\"",
                                                  "sh", gitNameField.text.trim(), gitEmailField.text.trim()]
                              gitWrite.running = true } }
    }

    SettingRow {
        theme: page.theme; label: "SSH keys"; highlighted: page.host.highlight === "ssh"
        detail: page.keys.length === 0 ? "None yet. A key lets you sign in to servers and push to GitHub or GitLab without a password."
              : "Your public keys: give these to services and servers. The private keys never leave this computer."
        Button { visible: !page.keys.some(k => k.file.endsWith("/id_ed25519.pub")); theme: page.theme; label: "Create a key"
                 onClicked: if (!keygen.running) keygen.running = true }
    }
    Repeater {
        model: page.keys
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: 48; radius: 10; color: page.theme.chip
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 140; elide: Text.ElideRight; textFormat: Text.PlainText
                   text: modelData.file.split("/").pop() + " · " + modelData.type + (modelData.comment ? " · " + modelData.comment : "")
                   color: page.theme.ink; font.pixelSize: 13 }
            Button { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                     theme: page.theme; label: "Copy"; onClicked: page.copy(modelData.key) }
        }
    }

    SettingRow {
        theme: page.theme; label: "Project tools"; highlighted: page.host.highlight === "projects"
        detail: "In a project folder, run the command below: the language's tools are then there whenever you are in that folder, and nowhere else. Or ask Nexus to set the project up."
    }
    Row {
        spacing: 8
        Choice { theme: page.theme; name: "Language"; current: page.lang
                 options: D.LANGUAGES.map(l => ({ value: l, label: ({ python: "Python", node: "Node", rust: "Rust", go: "Go", java: "Java", dotnet: ".NET", c: "C/C++", ml: "Machine learning" })[l] }))
                 onChose: v => page.lang = v }
        Button { theme: page.theme; label: "Copy command"; onClicked: page.copy(D.initCommand(page.lang)) }
    }
    SettingRow {
        theme: page.theme; label: "Containers"; highlighted: page.host.highlight === "containers"
        detail: "docker and docker compose work, on Podman: containers run as you, with no service running as root. Dev Containers in VS Code use the same."
    }
    // Tailscale: there once Guardian added it; signing in opens the browser (tailscale up, as the operator).
    property bool tailscaleThere: false
    property var tailscale: ({ state: "", name: "", address: "" })
    Process { running: true; command: ["sh", "-c", "command -v tailscale"]; onExited: (code) => { page.tailscaleThere = code === 0; if (code === 0) tsRead.running = true } }
    Process { id: tsRead; command: ["tailscale", "status", "--json"]; stdout: StdioCollector { onStreamFinished: page.tailscale = D.tailscaleStatus(text) } }
    Process { id: tsUp; command: ["sh", "-c", "tailscale up 2>&1 | grep -m1 -o 'https://[^ ]*' | xargs -r xdg-open"]; onExited: tsRead.running = true }
    Process { id: tsDown; command: ["tailscale", "down"]; onExited: tsRead.running = true }
    SettingRow {
        theme: page.theme; label: "Tailscale"; highlighted: page.host.highlight === "tailscale"
        detail: !page.tailscaleThere ? "Reach your own computers and development servers from anywhere, as if on the same network (WireGuard)."
              : page.tailscale.state === "Running" ? "Connected as " + page.tailscale.name + " (" + page.tailscale.address + "). Your other devices on Tailscale can reach this one."
              : "Added. Sign in with your Tailscale account to connect; it connects by itself after that."
        Row {
            spacing: 8
            Button { visible: !page.tailscaleThere; theme: page.theme; label: "Turn on…"; onClicked: page.host.proposeSystem(D.tailscalePlan(true)) }
            Button { visible: page.tailscaleThere && page.tailscale.state !== "Running"; theme: page.theme; label: "Sign in…"
                     enabled: !tsUp.running; onClicked: tsUp.running = true }
            Button { visible: page.tailscaleThere && page.tailscale.state === "Running"; theme: page.theme; label: "Disconnect"
                     onClicked: tsDown.running = true }
        }
    }
    // Your containers (podman, as you): start, stop, follow the logs in a terminal.
    property var containers: []
    Process { id: ctrRead; command: ["podman", "ps", "-a", "--format", "json"]
              stdout: StdioCollector { onStreamFinished: page.containers = D.containers(text) } }
    Timer { running: page.visible; repeat: true; interval: 5000; triggeredOnStart: true; onTriggered: if (!ctrRead.running) ctrRead.running = true }
    Process { id: ctrAct; onExited: ctrRead.running = true }
    Repeater {
        model: page.containers
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: 52; radius: 10; color: page.theme.chip
            Column {
                x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - ctrButtons.width - 40; spacing: 2
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: page.theme.ink; font.pixelSize: 13
                       text: (modelData.running ? "● " : "○ ") + modelData.name }
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; color: page.theme.inkSecondary; font.pixelSize: 11
                       text: D.containerText(modelData) }
            }
            Row {
                id: ctrButtons
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 6
                Button { theme: page.theme; label: modelData.running ? "Stop" : "Start"; enabled: !ctrAct.running
                         onClicked: { ctrAct.command = ["podman", modelData.running ? "stop" : "start", modelData.id]; ctrAct.running = true } }
                Button { theme: page.theme; label: "Logs"
                         onClicked: Quickshell.execDetached(["kitty", "--title", "Logs: " + modelData.name, "podman", "logs", "-f", modelData.id]) }
            }
        }
    }
    property bool lowPortsOn: false
    Process { running: true; command: ["cat", "/proc/sys/net/ipv4/ip_unprivileged_port_start"]
              stdout: StdioCollector { onStreamFinished: page.lowPortsOn = D.lowPortsOn(text) } }
    SettingRow {
        theme: page.theme; label: "Ports 80 and 443 for containers"; highlighted: page.host.highlight === "lowports"
        detail: page.lowPortsOn ? "On: containers and your own programs can listen on 80 and 443, as docker run -p 80:80 expects."
                                : "Ports below 1024 are for the system, so a rootless container cannot publish 80 or 443. Turning this on allows them from 80 up."
        Button { theme: page.theme; label: page.lowPortsOn ? "Turn off…" : "Turn on…"; onClicked: page.host.proposeSystem(D.lowPortsPlan(!page.lowPortsOn)) }
    }
    SettingRow {
        theme: page.theme; label: "Boards and phones"; highlighted: page.host.highlight === "boards"
        detail: "Arduino, ESP32, Raspberry Pi Pico and other USB serial boards can be programmed without a password; adb and fastboot are installed for Android phones."
    }
    SettingRow {
        theme: page.theme; label: "Virtual machines"; highlighted: page.host.highlight === "vms"
        detail: page.vmsOn
            ? "On. Windows in a window runs programs that need Windows (Office, Adobe, work tools) beside your apps; games with anti-cheat refuse virtual machines, so use Restart into Windows for those."
            : "Run Windows or another system in a window (KVM, QEMU, virt-manager). Turning this on is a system change: Guardian builds and checks it first."
        Button { visible: !page.vmsOn; theme: page.theme; label: "Turn on…"; onClicked: page.host.proposeSystem(D.VM_PLAN) }
        Button { visible: page.vmsOn; theme: page.theme; label: "Windows in a window…"; onClicked: Quickshell.execDetached(["nexus-windows-vm"]) }
        Button { visible: page.vmsOn; theme: page.theme; label: "Open"; onClicked: Quickshell.execDetached(["virt-manager"]) }
    }

    // What is listening: a dev server, a database, something left running. Your own can be stopped here.
    property var ports: []
    Process { id: portRead; command: ["ss", "-ltnupH"]; stdout: StdioCollector { onStreamFinished: page.ports = D.ports(text) } }
    Timer { running: page.visible; repeat: true; interval: 5000; triggeredOnStart: true; onTriggered: if (!portRead.running) portRead.running = true }
    Process { id: portStop; onExited: portRead.running = true }
    SettingRow {
        theme: page.theme; label: "Ports in use"; highlighted: page.host.highlight === "ports"
        detail: page.ports.length === 0 ? "Nothing is listening for connections."
              : "What is waiting for connections, such as a development server or database. The firewall still decides what other computers reach."
    }
    Repeater {
        model: page.ports
        delegate: Rectangle {
            required property var modelData
            width: page.width; height: 44; radius: 10; color: page.theme.chip
            Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; elide: Text.ElideRight; textFormat: Text.PlainText
                   text: D.portText(modelData); color: page.theme.ink; font.pixelSize: 13 }
            Button { visible: modelData.pid > 0; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                     theme: page.theme; label: "Stop"
                     onClicked: { portStop.command = ["kill", String(modelData.pid)]; portStop.running = true } }
        }
    }
}
