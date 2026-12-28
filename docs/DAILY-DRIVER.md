# NexusOS as a daily driver: what it needs to replace Windows

**Goal:** a computer someone can use happily every day instead of Windows:
for home, school, office work, gaming, creative work and software
development, without needing to know it is Linux.

This list is the working plan. It is meant to be long: some items will take
a long time, and some depend on other projects. Work goes through it in
batches (one branch and pull request per batch; a 0.x release after each),
and each item is ticked here when it is built and tested. **1.0.0 only when
the owner agrees it is ready.**

**Status:** ✅ done · 🟡 partly · ⬜ missing · 🔍 not verified (may already work; check first)
**Priority:** **P1** blocks daily use for many people · **P2** expected of a modern OS · **P3** nice to have

---

## 1. Hardware that just works

| Item | P | Status | Notes |
|---|---|---|---|
| Bluetooth turned on (bluez, audio, input devices) | P1 | ✅ | On at start-up, battery levels (0.2) |
| Bluetooth audio codecs (AAC, aptX, LDAC) and headset profiles | P2 | 🔍 | PipeWire picks them with bluez on; check with real headphones |
| Touchpad: tap to click, natural scrolling, two-finger scroll, speed | P1 | ✅ | Settings, Mouse and touchpad (0.2) |
| Touchpad gestures (swipe between workspaces, overview) | P2 | ✅ | Three fingers sideways between workspaces (0.2), up for the overview (0.4) |
| Mouse: speed, acceleration, left-handed, scroll direction | P1 | ✅ | Settings, Mouse and touchpad (0.2) |
| On-screen indicators for volume, brightness, caps lock, media keys | P1 | ✅ | Volume, mute, microphone, brightness and media keys (0.2); Caps Lock (0.4) |
| Keyboard backlight control | P3 | ✅ | The keyboard light keys, with the on-screen bar (0.10) |
| Webcam works in apps and browsers (portals, PipeWire camera) | P1 | 🔍 | Test in Firefox and a video-call site |
| Fingerprint login and unlock (fprintd) | P2 | ✅ | Settings, Accounts through Guardian: lock screen and approvals; login keeps the password (0.8) |
| Touchscreen, screen rotation on convertibles, on-screen keyboard | P3 | ✅ | Screen, touch and pen turn with the computer (iio-sensor-proxy), with a lock in Settings, Display; on-screen keyboard (wvkbd) in Accessibility (0.11) |
| Graphics tablets and pens (Wacom) | P3 | ✅ | libinput and libwacom drive them; Settings, Mouse picks the screen the pen covers; they turn with convertibles (0.11) |
| Thunderbolt devices and docks authorised (bolt) | P2 | ✅ | bolt (0.4) |
| Battery charge limit (80%) for laptop battery health | P2 | ✅ | Settings, Power, through Guardian, where the firmware allows (0.5) |
| Hibernate (suspend to disk) | P3 | ✅ | Settings, Power through Guardian: a swap file the size of the memory on the encrypted disk; systemd finds it on resume (HibernateLocation) (0.12) |
| Power profiles (performance / balanced / saver) | P1 | ✅ | Settings, Power |
| Sleep, screen off, lid | P1 | ✅ | |
| Multi-monitor, docks, projectors | P1 | ✅ | Settings, Display (with revert) |
| Printers and scanners | P1 | ✅ | Found by themselves |
| Firmware updates | P2 | ✅ | fwupd, Settings, Updates |
| NVIDIA, AMD, Intel graphics | P1 | 🟡 | NVIDIA driver and PRIME offload built; hardware checks outstanding |
| Hardware video decoding (VA-API) in browsers and players | P2 | 🟡 | Intel and AMD drivers (0.4); check in Firefox and VLC on hardware |
| Supported-hardware list, tested laptops | P1 | ⬜ | Needs real machines |
| Mobile broadband (WWAN), NFC | P3 | 🟡 | Mobile broadband in Settings, Network: on or off and a set-up for the provider, when a modem is found (0.17); USB NFC readers (ACR122U, ACR1252U and other CCID readers) through pcscd, with contactless cards and tags, and Health names them (0.28); NFC built into laptops still ⬜ |

## 2. The desktop

| Item | P | Status | Notes |
|---|---|---|---|
| Launcher, windows, workspaces, overview | P1 | ✅ | Nexus shell |
| Taskbar-like view of open apps; Alt+Tab | P1 | ✅ | Alt+Tab shows the windows while Alt is held (0.4); Super+Tab the overview |
| System tray icons (Steam, Discord, Nextcloud, VPN apps) | P1 | ✅ | Top bar, with menus (0.3) |
| Media controls (play/pause/next, now playing) from any app | P2 | ✅ | Media keys (0.2); now playing in the top bar (0.3) |
| Per-app volume and output device | P2 | ✅ | Each app's volume (0.6) and the device it plays on (0.14), in Settings, Sound |
| Screenshots: whole screen, window, area; Super+Shift+S like Windows | P1 | ✅ | Super+Shift+S, Print, Alt+Print; copied and saved (0.2) |
| Screen recording | P2 | ✅ | Super+Alt+R, with sound (0.4); OBS on Flathub |
| Clipboard history (Super+V on Windows) | P2 | ✅ | Super+Shift+V (Super+V is push-to-talk) (0.3) |
| Emoji and symbol picker (Super+. on Windows) | P2 | ✅ | Super+. (0.3) |
| Windows-like shortcuts: Super+D show desktop, Super+E files, Ctrl+Shift+Esc task manager, Super+arrows snap | P1 | ✅ | (0.2, 0.3) |
| Keyboard shortcuts page (see and change them) | P2 | ✅ | Listed in Settings, Help and Desktop; the shell's own (Nexus, Settings, Apps, Search, All windows, Code, Images) changed in Settings, Desktop, with clashes refused (0.14) |
| Light and dark mode, followed by GTK, Qt and Flatpak apps | P1 | ✅ | GTK 3/4, libadwaita and Qt dark by default, GTK light or dark in Settings (0.4), Qt follows it through QGnomePlatform (0.10); Flatpak GTK 3 apps through Flathub's adw-gtk3 themes, installed with Flathub (0.19); libadwaita Flatpak apps follow the settings portal |
| Fonts: good defaults, Microsoft-compatible metrics (Carlito, Caladea, Liberation), emoji, CJK | P1 | ✅ | (0.2) |
| Icon theme, cursor theme, sound theme consistent | P2 | ✅ | Adwaita icons and pointer everywhere (GTK, Qt, XWayland, Hyprland), the pointer size in Settings followed by apps, the freedesktop sound theme for event sounds (0.15) |
| Wallpapers and a picker | P3 | ✅ | Settings, Desktop: six backgrounds drawn by Nexus and your Pictures folder, fill, fit or centre; Images' Use as wallpaper (0.18) |
| Sharp apps on a scaled screen (Electron, X11) | P1 | ✅ | Electron and Chromium apps run natively on Wayland (NIXOS_OZONE_WL); older X11 apps scaled or sharp in Settings, Display, with Xft.dpi for those that can draw larger (0.20) |
| Notifications and Do not disturb | P1 | ✅ | |
| Lock screen, login screen | P1 | ✅ | |
| Night light | P2 | ✅ | |
| Desktop widgets (weather, calendar in the top bar) | P3 | ✅ | The clock opens a month calendar with week numbers (0.11), and the weather for a chosen place, from Open-Meteo, off by default (0.12) |

## 3. Files

| Item | P | Status | Notes |
|---|---|---|---|
| File manager with thumbnails, drives, trash | P1 | ✅ | Files, NexusOS's own (0.26): tabs, split view, icons/compact/details, filter, undo, bulk rename, archives, drives and phones, Trash with Put back; old trash emptied by itself after 30 days if you choose, as Storage Sense (0.23) |
| USB drives open by themselves; NTFS and exFAT | P1 | ✅ | NTFS and exFAT support (0.2); check on hardware |
| BitLocker drives (read Windows encrypted drives) | P2 | ✅ | Bring my stuff over unlocks BitLocker and LUKS drives with the password or recovery key, read-only (0.9) |
| Network shares: Windows (SMB) and NAS; browse and connect | P1 | ✅ | Settings, Network: type \\\\server\\share or browse (0.3) |
| Share a folder with other computers | P3 | ✅ | Settings, Network, read-only, Guardian turns it on (0.7); changing files later |
| Cloud drives: OneDrive, Google Drive, Dropbox, Nextcloud | P1 | ✅ | Settings, Accounts: a folder in the home folder and Files, rclone with a local cache (0.4) |
| Phone integration: files, notifications, texts (KDE Connect) | P2 | ✅ | KDE Connect (0.3) |
| Phone file transfer over USB (MTP), iPhone photos | P2 | 🟡 | Android in Files through gvfs's MTP; iPhone and iPad through usbmuxd and gvfs, ifuse in the terminal (0.18); check with real phones |
| Backups | P1 | ✅ | Settings, Backups; checked once a month by reading part of the backup back |
| Search | P1 | ✅ | Super+S |
| Archives (zip, 7z, rar) | P1 | ✅ | File Roller with p7zip and unar (0.4) |

## 4. Internet and communication

| Item | P | Status | Notes |
|---|---|---|---|
| Browsers (Firefox, Chromium) | P1 | ✅ | |
| DRM video (Netflix, Spotify web): Widevine | P1 | ✅ | Firefox allows it by policy, no prompt (0.5); Chromium through Guardian from Settings, Default apps, downloaded onto the computer since it may not be passed on (0.19); Netflix itself limits Linux to 720p |
| Password keyring (Secret Service) for browsers and apps | P1 | ✅ | gnome-keyring unlocked at login, follows password changes, Seahorse (0.2) |
| Email, calendar and contacts (Thunderbird), with Microsoft 365 and Google | P1 | ✅ | Thunderbird preinstalled, opens mail links; signs in itself (0.4) |
| Online accounts (sign in to Google, Microsoft once for mail, calendar, files) | P2 | 🟡 | Mail and calendar sign in in Thunderbird, files in Cloud drives; one sign-in for both is later |
| Video calls: Teams, Zoom, Meet (camera, mic, screen sharing) | P1 | 🔍 | Screen sharing needs xdg-desktop-portal-hyprland; test |
| Chat apps (WhatsApp, Discord, Slack, Signal, Telegram) | P2 | 🟡 | Flathub; offered in Welcome bundles |
| VPN: WireGuard, OpenVPN, corporate (Cisco AnyConnect, GlobalProtect, Fortinet) | P1 | ✅ | Settings, Network: from a file, or the connection editor (0.3) |
| Work and school Wi-Fi (802.1X, eduroam) in Settings | P1 | ✅ | The connection editor from Settings (0.3) |
| Wi-Fi hotspot | P3 | ✅ | Settings, Network (0.6) |
| Proxy settings | P3 | ✅ | Settings, Network: off, set-up script (PAC) or manual, as GNOME proxy settings for Firefox and GTK apps (0.10) |
| Install a website as an app (PWA) | P2 | ✅ | Apps, Web apps, or ask Nexus (0.4) |

## 5. Office, school and productivity

| Item | P | Status | Notes |
|---|---|---|---|
| Office suite (LibreOffice) | P1 | ✅ | |
| Microsoft Office documents look right (fonts, templates) | P1 | 🟡 | Metric-compatible fonts (0.2), which fontconfig substitutes for Calibri, Cambria, Arial…; check real documents |
| Microsoft 365 / Google Docs in the browser, as apps | P1 | ✅ | Suggested in Apps, Web apps (0.4) |
| PDF: read, fill forms, sign, annotate, merge | P1 | ✅ | Papers reads and fills forms; PDF Arranger merges and splits; Xournal++ annotates and signs (0.4) |
| Notes, to-do, calendar apps | P2 | ✅ | Calendar and tasks in Thunderbird; Errands (to-do) and Iotas (notes) in the Office bundle (0.15) |
| Text recognition (OCR) for scans and screenshots | P3 | ✅ | Super+Shift+T copies the text in an area, on this computer (0.6) |
| Spell checking in many languages | P2 | ✅ | hunspell dictionaries for the installer's languages, in LibreOffice and Firefox (0.4) |

## 6. Media and creative

| Item | P | Status | Notes |
|---|---|---|---|
| Video and music players with codecs | P1 | ✅ | VLC |
| Photo library (import from camera/phone, albums) | P2 | ✅ | Shotwell in the Creative bundle (0.9) |
| Image editing (GIMP, Krita), vector (Inkscape) | P2 | 🟡 | Flathub; Creative bundle |
| Video editing (Kdenlive, DaVinci Resolve) | P2 | 🟡 | Flathub |
| Audio recording and editing; music production (low-latency audio) | P3 | ✅ | PipeWire as JACK and ALSA, rtkit real-time priority (0.10); Audacity in the Creative bundle |
| Streaming and recording (OBS) | P2 | 🟡 | Flathub; needs screen-capture portal |
| Spotify and other media apps | P2 | 🟡 | Flathub |

## 7. Gaming

| Item | P | Status | Notes |
|---|---|---|---|
| Steam with Proton (most Windows games) | P1 | 🟡 | Flathub Steam in the Gaming bundle; native `programs.steam` has 32-bit graphics and udev for controllers |
| Epic, GOG (Heroic), other launchers (Lutris) | P2 | 🟡 | Flathub |
| Game controllers (Xbox, PlayStation, Switch), wireless dongles | P1 | 🟡 | Steam's controller rules and Xbox over Bluetooth (0.4); the Xbox Wireless Adapter (xone, Microsoft's firmware) through Guardian from Settings, Bluetooth (0.14); check with real controllers |
| Game mode (performance, notifications quiet) | P2 | ✅ | Shell game mode |
| GameMode / gamescope / MangoHud | P3 | ✅ | GameMode (0.4); gamescope and MangoHud for Steam's launch options (0.18) |
| VRR / FreeSync / G-Sync, HDR | P3 | 🟡 | Variable refresh rate in Settings, Display: off, full-screen games (default) or always (0.10); HDR is early |
| Anti-cheat games (some never work: tell people which) | P2 | ✅ | Nexus's check_game and the Windows program window say so before installing (0.5) |
| Windows beside NexusOS without a boot menu | P2 | ✅ | Always starts NexusOS; Windows is an app that restarts into it once (0.5), on the same disk or another |
| Guided Windows VM set-up (Office desktop, Adobe, work tools) | P2 | ✅ | Windows (in a window): ISO, TPM, UEFI, as the person, no password (0.5); not for anti-cheat games |
| Discord with screen sharing | P2 | 🟡 | Portal |

## 8. Running Windows software

| Item | P | Status | Notes |
|---|---|---|---|
| Open a .exe or .msi: run it with Wine (Bottles), or explain the alternative | P1 | ✅ | Says what it is, offers the app here, Bottles for the rest (0.4) |
| Windows in a virtual machine (for apps that need it) | P2 | ✅ | Guided set-up (0.5) |
| Program equivalents ("what do I use instead of X") | P1 | ✅ | Move in and Windows installers share one list (0.4) |
| Dual boot with Windows, with the clocks agreeing | P1 | ✅ | On the same disk (free space, or in place of a partition; Windows' 100 MB EFI partition is enough) or another disk |

## 9. System tools

| Item | P | Status | Notes |
|---|---|---|---|
| Task manager: apps and processes, CPU/memory/disk/GPU, end a frozen app | P1 | ✅ | Ctrl+Shift+Esc (0.3); disk, and graphics where the driver reports it (0.4) |
| Startup apps (what runs at login) | P2 | ✅ | Settings, Default apps (0.4) |
| Disk and partition tools | P2 | ✅ | GNOME Disks |
| System information, health check | P1 | ✅ | About, Health |
| Logs, for when something goes wrong | P3 | ✅ | Nexus reads the journal; Settings, Health lists the errors since start-up, grouped, to copy or ask Nexus about (0.19) |
| Storage cleanup | P1 | ✅ | Settings, Storage |
| Date, time, time zone | P1 | ✅ | |
| Users and passwords | P1 | ✅ | |
| Parental controls, screen time, child accounts | P2 | ✅ | Screen time (hours, minutes a day) at login and each minute (0.9); adult and harmful websites blocked for the whole computer through Guardian (0.18); apps a child may not use closed each minute, with a notice (0.22) |
| Guest session | P3 | ✅ | Settings, Accounts through Guardian: "Use as Guest" on the login screen, no password, wiped at log out and at each start (0.13) |
| Reset / reinstall without losing files | P2 | ✅ | Start fresh resets settings, keeps files, can be undone (0.7); the installer reinstalls NexusOS and keeps files, accounts and saved networks (0.30); earlier versions for the system |
| Remote help (let a friend see the screen and help) | P2 | 🟡 | RustDesk from Flathub, in the guide (0.7); remote control on Wayland is limited |

## 10. Security and privacy

| Item | P | Status | Notes |
|---|---|---|---|
| Disk encryption | P1 | ✅ | LUKS2 |
| Unlock the disk with the TPM (no second password) | P2 | ✅ | Settings, Accounts: systemd-cryptenroll bound to Secure Boot (PCR 7), only with Secure Boot on; the password stays (0.9) |
| Secure Boot | P2 | ✅ | Own keys, guided |
| Automatic security updates | P1 | ✅ | Guardian |
| Firewall, with a simple Settings page | P2 | ✅ | On; Settings, Network says in words what is let in (0.8) |
| Camera, microphone and screen-sharing in use: indicators | P1 | ✅ | Top bar, with the app's name (0.3) |
| App permissions (Flatpak: files, camera, location) | P2 | ✅ | Settings, Privacy: internet, files, devices, camera, background (0.4); location, through geoclue and the location portal, asked for first (0.27) |
| Passkeys and security keys (FIDO2, YubiKey) | P2 | 🟡 | libfido2's udev rules (0.4); check with a real key |
| Smart cards: national ID cards, work badges (PIV/CAC), signing cards | P2 | ✅ | pcscd and OpenSC, registered with Firefox (policy) and Chromium (p11-kit) (0.23); check with a real reader |
| Password manager | P2 | ✅ | Browsers' own; Bitwarden and KeePassXC in the Browsing bundle (0.15) |
| Malware scanning of downloads (optional) | P3 | ✅ | Settings, Privacy through Guardian: ClamAV on demand for Downloads or a folder, definitions by freshclam; nothing deleted (0.12) |

## 11. Software and updates

| Item | P | Status | Notes |
|---|---|---|---|
| App store (Flathub), with updates | P1 | ✅ | Apps window |
| System updates with rollback, channels | P1 | ✅ | |
| AppImage files run by double-click | P2 | ✅ | (0.2) |
| .deb packages (Ubuntu/Debian software) | P2 | ✅ | `apt` in a container |
| Drivers for unusual hardware (Broadcom Wi-Fi, etc.) found and offered | P2 | ✅ | Broadcom Wi-Fi with no driver: Settings, Network says so, advises a supported card, and offers Broadcom's driver through Guardian as elevated (0.13); Settings, Health lists every PCI and USB device with no driver, as Device Manager does, with what to do and Ask Nexus (0.27); from there, a button adds the drivers NexusOS can: the FaceTime HD camera of older MacBooks (facetimehd, Apple's firmware; new), Broadcom Wi-Fi and the Xbox Wireless Adapter, through Guardian (0.29) |

## 12. Developer tools

| Item | P | Status | Notes |
|---|---|---|---|
| Terminal, editor (VSCodium), git | P1 | ✅ | (0.2) |
| SSH: keys, agent, connect to servers; SSH server off by default | P1 | ✅ | Settings, Developer; keyring agent (0.3) |
| Docker-compatible containers, `docker` and `docker compose` commands | P1 | ✅ | On rootless Podman, socket and DOCKER_HOST per person (0.2, 0.3); ports 80 and 443 for containers through Guardian, and Podman Desktop, DBeaver and Bruno in the Coding bundle (0.24) |
| Language toolchains in a project (Python, Node, Rust, Go, Java, .NET, C/C++) | P1 | 🟡 | `nexus-dev init` and direnv (0.3); with no language it reads the project's files and sets up every language they use (0.19) |
| Python and Node global tools that work like elsewhere (pip, npm -g) | P1 | 🟡 | pip --user, pipx and npm -g into ~/.local (0.4); wheels needing system libraries are best in `nexus-dev init python` |
| Run downloaded Linux programs (nix-ld) | P1 | ✅ | (0.2) |
| JetBrains IDEs, Android Studio | P2 | 🟡 | Flathub; adb and fastboot installed (0.3) |
| Microcontrollers and serial devices (Arduino, ESP32): serial port access | P2 | ✅ | (0.3) |
| Virtual machines (KVM, QEMU, virt-manager) | P2 | ✅ | Settings, Developer, through Guardian (0.3) |
| Kubernetes and cloud CLIs (kubectl, aws, az, gcloud) | P3 | ✅ | `nexus-dev init cloud`: kubectl, Helm, k9s, AWS, Azure and Google Cloud CLIs, OpenTofu (0.11) |
| Databases for development (PostgreSQL, MySQL, Redis) | P3 | ✅ | `nexus-dev db postgres\|mysql\|redis`: Podman, 127.0.0.1 only, data kept in a volume (0.11) |
| Local AI coding help | P2 | ✅ | Code (Super+C) |
| GitHub/GitLab sign-in for git (credential helper) | P2 | ✅ | SSH keys (0.3); Git Credential Manager with the keyring (0.4) |
| man pages and documentation offline | P3 | ✅ | Every command's manual, the C library's and POSIX's, and the `man -k` / `apropos` index (0.18) |
| Everyday CLI tools (ripgrep, fd, jq, fzf, bat, btop, tmux, lazygit, gh, glab, delta, HTTPie) and code fonts | P1 | ✅ | Installed, with git's diffs through delta and "main" for new repositories (0.24) |
| A missing command says which package has it, and runs once without installing | P2 | ✅ | nix-index's command-not-found and comma (`, cmd`), the index downloaded weekly (0.24) |
| Git name and email, and the ports in use, in Settings | P2 | ✅ | Settings, Developer: your name in commits; what is listening, who can reach it, Stop for your own (0.24) |
| Local HTTPS for development | P3 | ✅ | mkcert (0.24) |
| Machine learning projects (PyTorch, Jupyter, GPU) | P2 | ✅ | `nexus-dev init ml`, picked by itself for notebooks or a requirements.txt with torch; CUDA wheels find the NVIDIA driver (0.25) |
| Version managers projects expect (.tool-versions, .nvmrc) | P2 | ✅ | mise, activated in bash (0.25) |
| Reach your own machines from anywhere (Tailscale) | P3 | ✅ | Through Guardian, signed in from Settings, Developer (0.25) |
| A git-aware prompt; zsh and fish | P2 | ✅ | Starship in bash, zsh (with suggestions and highlighting) and fish (0.25) |
| Containers listed, started, stopped, with logs | P2 | ✅ | Settings, Developer (0.25) |
| Dotfiles to and from git | P3 | ✅ | chezmoi (0.25) |

## 13. Accessibility

| Item | P | Status | Notes |
|---|---|---|---|
| Screen reader | P1 | ✅ | Orca, Super+Alt+S |
| Text size, high contrast, larger pointer | P1 | ✅ | |
| Magnifier (zoom) | P1 | ✅ | Super+Plus/Minus as on Windows, Settings, or ask Nexus (0.4) |
| Sticky keys, slow keys, bounce keys | P2 | ✅ | Sticky keys through Guardian from Settings, Accessibility (keyd one-shot modifiers, 0.15); key repeat slower or off (0.16); slow and bounce keys through Guardian, filtering each keyboard below the desktop (0.18) |
| Colour filters for colour blindness | P3 | ✅ | Greyscale, inverted, protanopia, deuteranopia, tritanopia (0.4) |
| Live captions for any audio (local speech recognition) | P2 | ✅ | Live Captions (Flathub, on device, English) from Settings, Accessibility (0.9) |
| Voice control | P2 | ✅ | |

## 14. Languages

| Item | P | Status | Notes |
|---|---|---|---|
| Language, formats, time zone, keyboard layouts | P1 | ✅ | |
| Whole shell translated (not only Settings' navigation) | P2 | 🟡 | German, Spanish and French: all of Settings' titles, labels, buttons and choices (0.16), and the fixed text of Apps, Bring my stuff over, Code, Images, Welcome, Fix it, Search, the task manager, Guardian's windows, the clipboard, emoji and the calendar (0.17); Settings' explanations too, 549 texts in each (0.21), and Settings' text built from live values, through {0} templates (0.22); Arabic and Hebrew, every text (0.28); the last English left in Settings (status messages, hints, buttons and headings), 118 texts in each (0.29); more languages still to come |
| Chinese, Japanese, Korean input (fcitx5) | P2 | ✅ | On for those languages, or chosen in Settings, Language (0.5) |
| Right-to-left languages (Arabic, Hebrew) in the shell | P3 | ✅ | Every shell window mirrors (Mirroring.qml, LayoutMirroring), Settings' planets and page swap sides and notifications open by the bell, with Arabic and Hebrew catalogues (0.28) |
| Nexus answers in the person's language | P2 | ✅ | Follows the language you write in; otherwise the computer's language from Settings, Language, which Nexus is told with every question (0.20) |

## 15. Work and school computers

| Item | P | Status | Notes |
|---|---|---|---|
| Join a company or school directory (Active Directory, Entra ID) | P3 | 🟡 | Active Directory (or Samba as one) from Settings, Accounts, through Guardian: adcli joins, SSSD logs its people in, offline too (0.18); Entra ID on its own still ⬜ |
| Managed settings for an organisation | P3 | ✅ | nexusos.managed.settings fixes desktop settings for everyone; the shell applies them and Settings says they are set by the organisation (0.17); browser policies for Firefox and Chromium (start page, bookmarks, blocked sites, extensions, private windows, saved passwords), apps blocked for everyone, and Nexus's cloud use, history and the organisation's notes (0.27) |
| Microsoft 365 apps, Teams, OneDrive | P1 | ✅ | Web apps and OneDrive as a folder (0.4) |

## 16. Reliability and support

| Item | P | Status | Notes |
|---|---|---|---|
| Earlier versions in the boot menu; automatic fallback | P1 | ✅ | |
| Crash notices and reports | P2 | ✅ | |
| User guide and help | P1 | ✅ | Settings, Help |
| Low-memory protection (zram, systemd-oomd) | P1 | ✅ | (0.2) |
| Real-hardware installs, offline, with encryption | P1 | ⬜ | Needs real machines |
| Independent security review | P1 | ⬜ | Needs a reviewer |

---

## Batches

Each batch is one branch and one pull request, so CI runs once per batch. When
its checks pass it is merged and released as the next 0.x version (minor for
new features, patch for fixes only).

| Batch | Contents | Release |
|---|---|---|
| 1 | Bluetooth on; password keyring; touchpad and mouse settings; on-screen indicators and media keys; screenshots and Windows-like shortcuts; fonts; developer and system basics | 0.2.0 |
| 2 | Task manager; system tray; media controls; clipboard history and emoji picker; camera/mic indicators | 0.3.0 (with 3) |
| 3 | Network shares, phone integration, VPN and work Wi-Fi in Settings (cloud drives moved to a later batch) | 0.3.0 |
| 4 | Developer basics: project toolchains, rootless containers, SSH keys, serial boards, VMs (nix-ld came in 0.2) | 0.3.0 |
| 5 | Windows software: .exe handling with Bottles, program equivalents; controllers, GameMode (Windows VM set-up moved later) | 0.4.0 |
| 6 | Email/calendar (Thunderbird); cloud drives (OneDrive, Google Drive, Dropbox, Nextcloud); web apps; PDF tools; spell checking | 0.4.0 |
| 7 | Accessibility: magnifier and colour filters (keyboard aids and live captions later) | 0.4.0 |
| 8 | P1 polish: Alt+Tab switcher, Caps Lock indicator, light/dark apps, 7z and RAR, disk and graphics in the task manager, pip and npm -g | 0.4.0 |
| 9 | Startup apps, app permissions, screen recording, Thunderbolt, video decoding, security keys, git sign-in, overview gesture | 0.4.0 |
| 10 | Parental controls, TPM unlock, remote help, reset, CJK input | |
| … | The rest of the list, by priority | |
