# NexusOS user guide

This guide is also in NexusOS itself: **Settings, Help** (or ask Nexus). Each part says where to find things and what to press. Links that start with *Open* go straight to the right page in Settings when you read this on the computer.

## Getting started

NexusOS starts with the **login screen**: choose your name and type your password. If the disk is encrypted (the installer does that unless you said not to), your password is asked once more before that, to unlock the disk.

The first time you log in, **Welcome** asks what you use the computer for (studying, office work, gaming, coding…) and suggests apps and settings to go with it. You can run it again later. [Open Welcome setup](settings:about/welcome)

The **top bar** shows the time, the network, sound, battery and a bell for notifications. The glowing core in the middle of the screen is **Nexus**, the assistant: click it, or press **Super+Space** (Super is the Windows key).

## Asking Nexus

Press **Super+Space** and type what you want, in your own words: "make the text bigger", "open my budget spreadsheet", "why is there no sound?". Hold **Super+V** and speak instead, if you set up voice.

Nexus runs on this computer: what you ask stays here unless you choose a cloud model in Settings, Privacy and AI. It can answer questions, find your files, open apps and change settings. When it wants to change something, it shows a card first and nothing happens until you press **Do it**. Anything that changes the system itself goes through **Guardian** (below) and needs your password.

- **Super+Shift+/** explains what is on the screen.
- **Super+S** searches your files by words or by meaning. [Open Search settings](settings:search/)
- **Super+G** makes and edits pictures (Image Studio), on this computer.
- **Super+C** opens Code, for programming projects.

## Apps and windows

Press **Super+A** for Apps: what is installed, and thousands more from Flathub, installed for you with one click and no password. Open windows orbit a small launcher; **Super+Tab** shows them all at once.

**Wallpaper**: Settings, Desktop has backgrounds drawn by Nexus (Stars, Aurora, Dusk and others) and the pictures in your Pictures folder; choose one, and whether a picture fills the screen, fits inside it or sits in the middle. In Images, **Use as wallpaper** works for any picture. [Open Wallpaper](settings:desktop/wallpaper)

| Keys | What they do |
| --- | --- |
| Super+Space | Nexus |
| Alt+Tab | Switch windows: hold Alt and press Tab to choose, let go to switch (Alt+Shift+Tab goes back) |
| Super+D | The desktop (an empty workspace) |
| Super+Left / Right | Snap the window to that half of the screen |
| Super+Up / Down | Maximise the window / put it back |
| Super+Shift+S | Screenshot of an area (Print: the whole screen; Alt+Print: the window) |
| Super+Shift+T | Copy the text in an area of the screen (read on this computer) |
| Super+Alt+R | Record the screen, with its sound (Super+Shift+R: an area); press again to stop. Saved in Videos, Screen recordings |
| Ctrl+Shift+Esc | Task manager: what is running, how busy the processor, memory, disk and graphics are, and End task for an app that has stopped responding |
| Super+Shift+V | Clipboard history: paste something you copied earlier |
| Super+. | Emoji |
| Super+A | Apps |
| Super+E | Files |
| Super+Return or Ctrl+Alt+T | Terminal |
| Super+I | Settings |
| Super+L | Lock the screen |
| Super+Q | Close the window |
| Super+F / Super+M | Full screen / maximise |
| Alt+Shift | Next keyboard layout (when you have more than one) |
| Super+Alt+S | Screen reader on or off |
| Super+Plus / Super+Minus | Magnifier: zoom in / out around the pointer (Super+Esc stops) |

The top bar shows when an app is using your microphone or camera, or sharing your screen, with its name; what is playing, with play, pause and skip; and the icons apps such as Steam or Discord keep there (right-click one for its menu).

Screenshots are copied, so you can paste them straight away, and saved in Pictures, Screenshots. The volume, brightness and media keys work as on Windows and show how much on the screen; so does Caps Lock. Zip, 7z and RAR archives open in Archive Manager.

Apps are dark, like the desktop; Settings, Desktop switches them to light. [Open Desktop](settings:desktop/apptheme)

Windows float like on Windows or macOS; you can switch to tiled windows in Settings, Desktop. [Open Desktop](settings:desktop/windows)

**Web apps**: Apps, Web apps turns a website into an app with its own window, in All apps and Alt+Tab: Outlook, Teams, Microsoft 365, Google Docs, WhatsApp and others are suggested, or type any address. You stay signed in, as in Chromium. You can also ask Nexus: "make Outlook an app".

**Netflix, Disney+ and Spotify** play in Firefox straight away. For Chromium, turn on **Netflix and Spotify in Chromium** in Settings, Default apps: it downloads Google's Widevine module onto the computer, which is not open source and may not be passed on, so it cannot come with NexusOS. [Open it](settings:defaults/widevine) Netflix sends Linux computers at most 720p, whichever browser is used; that is Netflix's choice, not NexusOS's.

**Default apps** decide which app opens web links, email, folders, music, videos, pictures, text files and PDFs. [Open Default apps](settings:defaults/defaults)

**Startup apps**, on the same page, are the apps that open when you log in: apps such as Steam and Discord add themselves when you ask them to start with the computer, and you can turn each off or add your own. [Open Startup apps](settings:defaults/startup)

Click the date and time in the top bar for a month calendar, with week numbers; the arrows (or the Left and Right keys) go a month either way, and Esc closes it. To see the weather there too, choose a town in Settings, Desktop, Weather in the calendar: it comes from Open-Meteo, which is told only the place's rough position. [Open Weather in the calendar](settings:desktop/weather)

To change the keys that open Nexus, Settings, Apps, Search, All windows, Code or Images, go to Settings, Desktop, Keyboard shortcuts, choose Change beside one and press the new keys (with Super, Ctrl or Alt). Keys the desktop already uses are refused, and Reset puts one back. [Open Keyboard shortcuts](settings:desktop/shortcuts)

## Files

**Files** (Super+E) shows your folders, drives and the Trash. Click a folder in the sidebar, or the parts of the path at the top to go back up; click beside the path (or press Ctrl+L) to type a place, such as `~/Documents/Taxes`. **Find or ask** searches names under the folder you are in; a question ("where are my tax forms?") goes to Nexus. The panel on the right shows a picture or the start of a text file, its details, and Nexus, who can summarise a file or say what is in a folder.

To work on two places at once, as in Dolphin:

| Keys | What they do |
| --- | --- |
| Ctrl+T / Ctrl+W | A new tab / close the tab (middle-click a folder to open it in a new tab) |
| Ctrl+Tab | The next tab (Ctrl+Shift+Tab: the one before) |
| F3 | Split view: two folders side by side; drag files from one to the other |
| Ctrl+1 / 2 / 3 | Icons, compact list or details (click a column title to sort) |
| Ctrl+Plus / Ctrl+Minus | Bigger or smaller (or Ctrl and the mouse wheel) |
| Ctrl+H | Show hidden files |
| Ctrl+I | Filter: only names containing what you type |
| Ctrl+C, Ctrl+X, Ctrl+V | Copy, cut and paste, also between Files and other apps |
| F2 | Rename; with several chosen, one name for all: "Holiday #" makes Holiday 1, Holiday 2… |
| Del / Shift+Del | To the Trash / delete for good |
| Ctrl+Z | Undo the last copy, move, rename or move to the Trash |
| Ctrl+Shift+N | New folder |
| F4 | A terminal in this folder |
| F9 / F11 | Hide or show the sidebar / the panel on the right |
| Alt+Left / Alt+Up | Back / up a folder (Backspace also goes back) |

Drag with the mouse from empty space to choose several items; Ctrl-click adds one, Shift-click a run. Dragging files moves them on the same drive and copies them onto another; hold Ctrl to copy. Right-click for everything else: Open with, Compress to zip, Extract here, Copy path, Add to Places, Use as wallpaper. Copying and moving show their progress at the bottom, and can be stopped. USB sticks, other drives and phones appear under Drives: click one to open it, and the eject button when you are done. In the Trash, Put back returns a file to where it was. Files opens again with the tabs and view you left.

## Windows programs and games

NexusOS does not run Windows programs by itself, but most have a version or an equivalent here. Open a `.exe` or `.msi` you downloaded and NexusOS says what it is and offers the app to use instead (Spotify's installer offers Spotify; Photoshop offers GIMP). For anything else, Bottles runs many Windows programs with Wine.

For games, get Steam (most Windows games work through its Proton), and Heroic for Epic and GOG games, from Apps or Welcome. Xbox, PlayStation and Switch controllers work by cable and Bluetooth. GameMode, gamescope and MangoHud are installed: in a Steam game's Properties, Launch options, `mangohud %command%` shows the frame rate and temperatures over the game, and `gamescope -f -- %command%` runs it in its own small compositor, which can upscale it or hold it to a steady frame rate. A few online games refuse Linux because of their anti-cheat (Valorant, Fortnite, Call of Duty and others): ask Nexus "will Valorant work?", and opening such a game's installer says so before anything is installed.

**Windows in a window**: for programs that need Windows (Office's desktop apps, Adobe, work tools), turn on virtual machines in Settings, Developer, then open **Windows (in a window)** from Apps. It asks for Windows' installation file (an ISO, from Microsoft's website) and you need a Windows licence; Windows then runs in a window beside your apps. Games with anti-cheat refuse virtual machines: for those, Windows beside NexusOS is the answer.

**Windows beside NexusOS**: the computer always starts NexusOS, with no menu to choose from. Where Windows is installed too, on the same disk or another one, **Windows** is in your apps (and in Settings, Power): it restarts into Windows once, and the next start is NexusOS again.

## Files from your old computer

**Move in** copies documents, photos, music and videos from a Windows or Mac drive (or a backup folder) into your home folder. The old drive is only read, never changed. [Open Move in](settings:about/movein)

If the old drive is encrypted with BitLocker, Bring my stuff over asks for its password or its 48-digit recovery key (Windows shows it in Manage BitLocker; for a Microsoft account it is at aka.ms/myrecoverykey). The drive is opened read-only and locked again when you close it.

## Email, cloud drives and documents

**Thunderbird** is the email, calendar and contacts app; it signs in to Microsoft 365, Outlook.com, Gmail and others by itself. Links to email addresses open it.

**Cloud drives**: Settings, Accounts adds OneDrive, Google Drive, Dropbox or Nextcloud. Sign in in the browser window that opens (Nextcloud asks for an app password instead), and the drive is a folder in your home folder and in Files, as on Windows. Files open from a copy on this computer and your changes upload by themselves. Removing a drive there only removes it from this computer. [Open Cloud drives](settings:accounts/clouddrives)

**PDF**: Papers opens PDFs and fills in forms; PDF Arranger joins, splits, reorders and rotates pages; Xournal++ writes and signs on them. Spelling is checked in LibreOffice and Firefox in your language.

## Wi-Fi, Bluetooth and printers

Choose a Wi-Fi network from the top bar or Settings, Network. The **firewall** is on: other computers on the network cannot reach this one, except for what Settings, Network lists (your phone with KDE Connect, finding printers); turning on sharing or remote login opens only what they need. **Share folders from this computer** (also in Settings, Network) lets other computers on your network, Windows ones included, open folders you choose and copy from them, but not change them. Turning sharing on is a system change Guardian checks first. **Mobile hotspot** there shares this computer's internet with a phone or another computer over Wi-Fi, and shows the name and password to connect with. Bluetooth devices pair in Settings, Bluetooth. A phone plugged in by USB shows in Files: on Android, choose "File transfer" on the phone; an iPhone or iPad asks "Trust this computer?" first.

Printers and scanners on your network, or plugged in with USB, **appear by themselves** within a minute of switching them on. Settings, Printers shows them, sets the default and prints a test page; **Scan a document** opens the scanner app. [Open Printers](settings:printers/printers)

If your workplace or school network needs a **proxy**, set it in Settings, Network: a set-up script address (PAC) or a name and port, as your IT department gives them. Firefox and most apps follow it. [Open Proxy](settings:network/proxy)

Some Broadcom Wi-Fi chips (in older MacBooks and some laptops) have no driver in Linux. Settings, Network then says so under **Wi-Fi driver**. The safest fix is a small USB Wi-Fi adapter or a supported M.2 card; Broadcom's own driver can be added through Guardian, but it is unmaintained and has known security flaws, so Guardian asks you to confirm. [Open Wi-Fi driver](settings:network/wifidriver)

## Mouse and touchpad

Settings, Mouse and touchpad sets the pointer speed, acceleration, left-handed buttons and scrolling direction, and for touchpads tap to click and natural scrolling. Swipe three fingers sideways to move between workspaces, or up to see all windows. [Open Mouse and touchpad](settings:mouse/taptoclick)

## Bluetooth and passwords

Turn Bluetooth on and pair devices in Settings, Bluetooth. Passwords you save in browsers and apps are kept in your keyring, which opens when you log in; Passwords and Keys shows them. When you change your password in Settings, Accounts, the keyring's changes with it. On a computer with a fingerprint reader, **Fingerprint** in Settings, Accounts lets a finger unlock the lock screen and approve system changes, as Windows Hello does; logging in still asks for your password, because it also unlocks your keyring (and the disk). [Open Fingerprint](settings:accounts/fingerprint)

If your disk is encrypted and Secure Boot is on, **Unlock the disk by itself** in Settings, Accounts lets the computer's TPM chip unlock the disk when NexusOS starts, as Windows' BitLocker does, so you type your password only once, to log in. Your password still unlocks the disk too, and is asked for at start-up if anything about the start-up changes (Secure Boot turned off, another system started, or a firmware update): that is the TPM keeping the disk shut to anything but NexusOS. Keep your password, then, and turn this off before handing the computer on. [Open Unlock the disk by itself](settings:accounts/tpm)

Xbox controllers pair over Bluetooth like any other device. If you use Microsoft's **Xbox Wireless Adapter** (the USB dongle) instead, plug it in and Settings, Bluetooth offers to turn it on (through Guardian, which downloads Microsoft's firmware for it). [Open Xbox Wireless Adapter](settings:bluetooth/xboxdongle)

## Screens, sound and power

Settings, Sound has the volume, the output device and the microphone, and **each app's own volume** while it plays, as Windows' volume mixer. Settings, Display has brightness, night light and the scale (bigger text and windows). With **more than one screen**, each one can go left, right, above or below the main one, show the same picture, or be off, with its own resolution and scale. A change goes back by itself after 15 seconds unless you press Keep, so a screen that shows nothing never leaves you stuck. [Open Display](settings:display/screens)

With the scale above 100%, most apps stay sharp. A few older ones (some games, Steam, Java and other X11 apps) are stretched to the right size and can look a little blurry: **Older apps on a scaled screen**, in Settings, Display, can draw them sharp instead, at the screen's own pixels, though some then look small. [Open it](settings:display/olderapps)

Settings, Power sets when the screen turns off, when the computer sleeps (on battery and plugged in), and what closing the lid does. The screen locks when the computer sleeps. On laptops whose firmware allows it, **Battery care** stops charging at 80%, which keeps the battery healthy for longer if it is mostly plugged in. [Open Power](settings:power/sleep)

**Variable refresh rate** in Settings, Display uses FreeSync or G-Sync on screens that have it, so games run without tearing or stutter. It is on for full-screen games and videos to start with; choose Off if a screen flickers. [Open Variable refresh rate](settings:display/vrr)

On a convertible laptop or tablet, the screen, touch and pen turn with the computer. **Rotate the screen** in Settings, Display locks it. An **on-screen keyboard** is in Settings, Accessibility. [Open Rotate the screen](settings:display/rotation)

**Hibernate** (Settings, Power, through Guardian) saves everything to the disk and turns the computer off, so nothing is lost if the battery runs out; the next start asks for the disk's password as usual and carries on where you were. It needs as much free disk space as the computer has memory. [Open Hibernate](settings:power/hibernate)

With more than one speaker or headset, Settings, Sound can send each app to its own: music to the speakers and a call to the headset, for example. Each app playing sound has a choice of device beside its volume.

## Seeing, hearing and using it more easily

Settings, Accessibility has bigger text, high contrast, a bigger pointer, less motion, the **screen reader** (Super+Alt+S), and Describe this, which tells you what is on the screen. The **magnifier** enlarges the screen around the pointer: Super+Plus and Super+Minus, as on Windows. A **colour filter** shows the screen in grey or inverted, or makes colours easier to tell apart if you are colour blind. You can also ask Nexus: "zoom in", "turn on the colour blind filter". [Open Accessibility](settings:accessibility/magnifier)

**Live captions** in Settings, Accessibility installs Live Captions, which shows captions for anything you hear (a video, a call) as Windows' Live captions does. The speech is turned into text on this computer; it understands English. [Open Live captions](settings:accessibility/captions)

**Sticky keys** (Settings, Accessibility, through Guardian) let you press Shift, Ctrl, Alt or Super, let go, and then the next key, instead of holding them together: Ctrl, then C, copies. [Open Sticky keys](settings:accessibility/sticky)

**Slow keys** make a key count only once it has been held for half a second, so brushing the wrong key types nothing; **bounce keys** ignore a key pressed again straight after letting it go, for hands that tremble. Both are in Settings, Accessibility, through Guardian, as Windows' Filter Keys. [Open Slow keys](settings:accessibility/slowkeys)

## Notifications

App notifications appear at the top right and stay in the **notification centre** (the bell in the top bar) until you clear them. **Do not disturb** keeps them quiet: urgent ones still show. You can also ask Nexus to turn it on, or make an automation do it (for example, while a presentation is open). [Open Desktop](settings:desktop/donotdisturb)

## Your account and other people

Settings, Accounts changes your password. If the disk is encrypted, the disk's password changes with it, so you only ever have one. You can add accounts for other people (an administrator's password is asked) and remove them, keeping or removing their files. [Open Accounts](settings:accounts/password)

For a child's account (a standard one, not an administrator), **Screen time…** beside it sets the hours it can be used, such as 07:00 to 20:00, and how many minutes a day, as Windows' Family Safety does. Outside those hours, or once the day's minutes are used, the child cannot log in; if they are already using the computer they get 5 minutes' warning and are then signed out, so they should save their work. Time counts while they are signed in, locked or not. **Apps not allowed** in the same place closes apps the child may not use, such as `steam` or `discord`, within a minute of opening them, with a notice saying why; a name matches the app's command or its Flathub id. Only an administrator can change it. [Open accounts for other people](settings:accounts/accounts)

**Block adult websites** (Settings, Accounts, through Guardian) stops adult and harmful sites opening for everyone on the computer, in every browser and on every network, by looking names up through Cloudflare's 1.1.1.1 for Families; Google and YouTube in Chromium are kept to their safe modes too. Only an administrator can turn it off. It is a filter, not a guarantee: a VPN can go round it. [Open Block adult websites](settings:accounts/familysafe)

For someone just borrowing the computer, turn on the **Guest account** in Settings, Accounts (through Guardian). The login screen then offers "Use as Guest", with no password. A guest cannot see your files or change the system, and everything they do (files, browsing, sign-ins) is wiped when they log out. [Open Guest account](settings:accounts/guest)

## Language, formats and time zone

Settings, Language and region sets your language, how dates, numbers and money are written, and your time zone; they take effect when you log in again. **Keyboard layouts** can be added there to type in more than one language: Alt+Shift switches between them. **Chinese, Japanese and Korean** typing (Pinyin, Mozc and Hangul) is on by itself when your language is one of them, and can be turned on for anyone; Ctrl+Space switches. [Open Language and region](settings:language/language)

The desktop itself is in **English, German, Spanish, French, Arabic and Hebrew**; it follows your language at the next login, and anything not translated yet stays in English. In **Arabic and Hebrew** the desktop is laid out right to left: the top bar, Settings and every Nexus window mirror, and notifications appear on the left, by the bell.

## Backups

Plug in a USB drive or an external disk, open Settings, Backups and choose **Set up backups**. NexusOS then backs up your home folder **once a day by itself** whenever the drive is plugged in, keeping each day for a week, each week for a month and each month for a year. Each backup only adds what changed. Once a month NexusOS also reads part of the backup back to check it, and tells you if the drive looks to be failing.

The backup is **encrypted** with a backup password, so the drive is safe to lose. Write the password down somewhere other than this computer: without it, the backup cannot be opened if the computer is lost.

To get files back, choose a backup and what to bring back (Documents, Pictures… or everything). They are put in **Restored files** in your home folder; nothing you have now is changed. [Open Backups](settings:backups/backups)

## Updates

NexusOS updates itself safely. Guardian looks for updates every week; each one is **built and tested first**, then offered for you to approve with your password. It is used from the next restart. If that start goes wrong, the computer goes back to the version before by itself; you can also choose an earlier version in the start-up menu: hold **Space** as the computer starts to see it.

Settings, Updates shows NexusOS's updates and lets you check now. The **channel** is Stable (tested releases) or Testing (new versions first, to help find problems). [Open Updates](settings:updates/system)

**Firmware** (the computer's own BIOS/UEFI, docks, SSDs, some mice and keyboards) is updated from the makers through the Linux Vendor Firmware Service; a notice says when there is one, and Settings, Updates installs it. Keep the charger plugged in. [Open Firmware](settings:updates/firmware)

## Storage

Settings, Storage shows how full the disk is and what uses it. Emptying the trash, clearing apps' caches and removing system versions older than two weeks make room without touching your files. [Open Storage](settings:storage/storage)

**Empty old items from the trash**, in Settings, Storage, removes what has been in the trash for more than 30 days, once a day, as Windows' Storage Sense does; it is off until you turn it on. [Open it](settings:storage/tidytrash)

## Secure Boot

Secure Boot makes the computer start only software signed with trusted keys. NexusOS uses keys made on your own computer. Turning it on takes a few steps, each explained in Settings, About: approve the change, clear the keys in the firmware settings (Setup Mode), put this computer's keys in, and switch Secure Boot on in the firmware. Microsoft's keys stay, so Windows still starts beside NexusOS. [Open Secure Boot](settings:about/secureboot)

## For developers

Settings, Developer has your SSH keys (create one and copy it for GitHub, GitLab or a server; the keyring keeps it unlocked while you are logged in). In a project folder, `nexus-dev init` sets the project up: it looks at the project's files (package.json, pyproject.toml, Cargo.toml, go.mod, pom.xml, a .csproj, CMakeLists.txt…) and brings every language's tools, and they are there whenever you are in the folder. `nexus-dev init python` (or node, rust, go, java, dotnet, c) chooses one yourself. `docker` and `docker compose` work, on Podman, without anything running as root. `pip install --user`, `pipx install` and `npm install -g` install into your home folder, as on other systems. `git` over HTTPS signs in to GitHub, GitLab or Azure DevOps in the browser once, as on Windows, and keeps the sign-in in your keyring. Security keys (YubiKey and other FIDO2 keys) work in browsers. Arduino, ESP32 and other boards can be programmed straight away, and virtual machines can be turned on there too. [Open Developer](settings:developer/ssh)

The usual tools are there: `rg` (ripgrep), `fd`, `jq`, `yq`, `bat`, `fzf`, `btop`, `tmux`, `lazygit`, `gh` and `glab`, `http` (HTTPie), `shellcheck`, and `delta`, which git uses to show diffs. For a command that is not installed, the terminal says which package has it, and `, name` runs it once without installing anything (for example `, cowsay hello`); the list of commands is downloaded once a week. `mkcert -install` then `mkcert localhost` gives a development server HTTPS that browsers trust. JetBrains Mono and Fira Code are installed for code.

Your containers are listed under Containers in Settings, Developer, with Start, Stop and Logs. The terminal's prompt shows the git branch and what changed; zsh and fish are installed too (`chsh -s $(which fish)` to switch). `chezmoi` keeps your dotfiles in a git repository and brings them back on a new computer (`chezmoi init --apply your-github-name`).

A rootless container cannot publish ports 80 or 443 (`docker run -p 80:80`) until **Ports 80 and 443 for containers** is turned on in Settings, Developer (through Guardian). The Coding bundle in Apps adds Podman Desktop, DBeaver for databases and Bruno for web APIs.

Settings, Developer also sets **your name in commits** (git's name and email), and shows the **ports in use**: what is listening, such as a development server on 3000 or a database on 5432, whether only this computer can reach it, and a Stop button for your own. [Open Ports in use](settings:developer/ports)

The manuals are on the computer, with no internet needed: `man ls`, `man 3 printf` for the C library, `man 1p cd` for POSIX, and `man -k word` (or `apropos word`) to search them all.

`nexus-dev init ml` sets a folder up for machine learning: Python with PyTorch, NumPy, pandas, scikit-learn, Matplotlib and JupyterLab (`jupyter lab`), and a virtual environment for anything else; on a computer with an NVIDIA graphics card, `pip install torch` there uses it. Projects that pin their tools with `.tool-versions`, `.nvmrc` or `mise.toml` work with `mise install`, as on other systems. **Tailscale** (Settings, Developer, through Guardian) reaches your own computers and servers from anywhere once you sign in. [Open Tailscale](settings:developer/tailscale)

`nexus-dev init cloud` sets a folder up with kubectl, Helm, k9s, the AWS, Azure and Google Cloud command lines and OpenTofu. `nexus-dev db postgres` (or `mysql`, `redis`) starts a database for development that only this computer can reach, prints how to connect (the password is `dev`) and keeps its data between starts; `nexus-dev db postgres stop` stops it.

## Privacy

**App permissions**, in Settings, Privacy and AI, show what each app from Flathub may reach (the internet, your files, the camera and devices, your location, running in the background) and let you turn each off, for you only. [Open App permissions](settings:privacy/permissions)

Everything Nexus does stays on this computer unless you choose otherwise. Settings, Privacy and AI shows what Nexus remembers, how long, and which model answers; a cloud model is used only if you add one. The **Timeline** lists every change Nexus or you made, and most can be undone from there. [Open Privacy and AI](settings:privacy/notes)

**Smart cards** work with a USB card reader: a national ID card, a work or government badge (PIV, CAC) or a signing card. A website that asks for the card's certificate, in Firefox or Chromium, gets it once you type the card's PIN; `pcsc_scan` in a terminal shows what the reader sees. **NFC readers** on USB (such as the ACS ACR122U or ACR1252U) are card readers too: contactless ID cards work the same way, and `pcsc_scan` shows a card's or tag's id when you hold it to the reader. The NFC built into some laptops is not supported yet.

**Scan for viruses** in Settings, Privacy adds ClamAV (through Guardian) and then checks Downloads, or a folder you choose, when you ask. It never deletes anything: it tells you which files it found, and you remove them in Files. [Open Scan for viruses](settings:privacy/virusscan)

## When something goes wrong

- **Fix it**: Settings, Health checks the computer (disk, updates, network, sound, battery) and each problem has a Fix it button. You can also tell Nexus what is wrong. [Open Health](settings:health/)
- **Devices that do not work**: Settings, Health lists any device in or plugged into the computer that Linux has no driver for, as Windows' Device Manager does, with what to do about each and **Ask Nexus**. Where NexusOS can add the driver itself (the FaceTime HD camera in older MacBooks, Broadcom Wi-Fi, the Xbox Wireless Adapter), a button turns it on, after Guardian's approval. [Open Devices without a driver](settings:health/drivers)
- **What went wrong**: Settings, Health also lists the errors apps and the system reported since the computer started, as Windows' Event Viewer does, with a repeated one shown once. **Ask Nexus** explains one; **Copy** gives the list to someone helping you. [Open the errors](settings:health/logs)
- **An app stopped**: turn on **Crash notices** in Settings, Feedback to be told when an app crashes.
- **Tell the NexusOS project**: Settings, Feedback writes a report of the problem or idea. You see all of it first; sending opens it on GitHub, where you can still change it. Nothing is sent by itself. [Open Feedback](settings:feedback/report)
- **The computer does not start properly after an update**: restart, hold **Space** as it starts, and choose an earlier version in the start-up menu.

## Getting help from someone

To let a friend or a support person see your screen and help, as with Windows' Quick Assist, get **RustDesk** from Apps (search for it), on both computers. You give them the number and password RustDesk shows; only someone you give them to can connect, and you can end it at any time. On NexusOS they see your screen and you stay in control of the mouse and keyboard.

## Starting fresh

Settings, About, **Start fresh** puts your desktop, language and Nexus settings back to how they came and restarts the desktop. Your files and apps stay, and the old settings are kept: **Put back** brings them back. For the system itself, every change makes a new version, and an earlier one can be chosen as the computer starts (hold Space). [Open Start fresh](settings:about/reset)

## For schools and companies

Whoever looks after a group of NexusOS computers can fix some desktop settings for everyone in the system's configuration, for example `nexusos.managed.settings = { appTheme = "light"; screenOffMinutes = 10; };` in `/etc/nixos/local.nix`. Those settings are applied at every login, and Settings says "This setting is set by your organisation" instead of changing them.

They can also set policies the same way:

- **Browsers** (`nexusos.managed.browser`): a start page (`homepage`), `bookmarks` on the bar, `blockedSites` that will not open, extensions installed for everyone (`firefoxExtensions`, `chromiumExtensions`), and whether private windows (`privateBrowsing`) and saving passwords (`savePasswords`) are allowed, in both Firefox and Chromium.
- **Apps** (`nexusos.managed.apps.blocked`): apps nobody may use here, such as `[ "steam" ]`. One that is opened anyway is closed within a minute, with a notice saying the organisation does not allow it.
- **Nexus** (`nexusos.managed.nexus`): `cloud = false` keeps every answer on the computer, `historyDays` limits how long conversations are kept, and `notes` tells Nexus about the organisation (where work is saved, who to call for help), which it follows before the person's own notes.

**Joining a directory**: a computer a company or school looks after can join its Active Directory (or Samba acting as one), as a Windows computer joins a domain. In Settings, Accounts, **Work or school directory**, turn it on (through Guardian, which asks an administrator), then **Join…** with the domain's name, such as corp.example.com, and an IT administrator's name and password; the computer must be on the work or school network or its VPN. Then the directory's people log in as name@corp.example.com under "Someone else" on the login screen. Their home folder is made the first time, and once they have logged in here they can again with no network. **Leave…** takes the computer out of the directory again and keeps their home folders. Microsoft Entra ID (Azure AD) on its own, without an Active Directory, cannot be joined yet. [Open Work or school directory](settings:accounts/directory)

## Where to learn more

- Installing: [INSTALL.md](https://github.com/TheMatthewWalker/NexusOS/blob/main/docs/INSTALL.md)
- How NexusOS works: [ARCHITECTURE.md](https://github.com/TheMatthewWalker/NexusOS/blob/main/docs/ARCHITECTURE.md)
- Everything is open source: [github.com/TheMatthewWalker/NexusOS](https://github.com/TheMatthewWalker/NexusOS)
