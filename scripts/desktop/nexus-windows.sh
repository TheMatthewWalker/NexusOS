# nexus-windows: Windows as an app, for computers with Windows installed
# beside NexusOS. The computer always starts NexusOS (no start-up menu);
# this restarts into Windows once. The restart after that comes back to
# NexusOS by itself.
#   Windows on the same disk is in the start-up menu: systemd-boot's one-time
#   entry starts it (allowed for the person at the screen without a password).
#   Windows on another disk is not, but the firmware knows it: its "next start
#   only" setting (BootNext) does the same, set by nexus-windows-once as root.
#
#   nexus-windows          ask, then restart into Windows
#   nexus-windows now      restart into Windows (already asked)
#   nexus-windows found    succeed if Windows is installed, printing where
#   nexus-windows entry    at login: put "Windows" in the apps only where it is installed
#   nexus-windows once     as root: the firmware starts Windows next time, once
set -eu

menu_entry() {
  systemctl reboot --boot-loader-entry=help 2>/dev/null | grep -xE 'auto-windows|windows[A-Za-z0-9._-]*' | head -1 || true
}
# The number of the firmware's entry for Windows, only if the partition it names
# is still in this computer (firmware keeps entries for disks long gone).
firmware_entry() {
  local line number partition
  efibootmgr -v 2>/dev/null | grep -iE '^Boot[0-9A-F]{4}.*\\EFI\\Microsoft\\Boot\\bootmgfw\.efi' | while IFS= read -r line; do
    number="${line:4:4}"
    partition="$(sed -nE 's/.*GPT,([0-9A-Fa-f-]{36}).*/\1/p' <<<"$line" | tr '[:upper:]' '[:lower:]')"
    if [ -n "$partition" ] && [ -e "${NEXUS_PARTUUIDS:-/dev/disk/by-partuuid}/$partition" ]; then echo "$number"; break; fi
  done || true
}
found() {
  local entry
  entry="$(menu_entry)"
  if [ -n "$entry" ]; then echo "menu $entry"; return 0; fi
  entry="$(firmware_entry)"
  if [ -n "$entry" ]; then echo "firmware $entry"; return 0; fi
  return 1
}
go() {
  local where
  if ! where="$(found)"; then
    notify-send --app-name=Windows "Windows was not found" "Windows is not installed beside NexusOS on this computer."
    exit 1
  fi
  case "$where" in
    menu*) exec systemctl reboot --boot-loader-entry="${where#menu }" ;;
    *) if ! /run/wrappers/bin/pkexec /run/current-system/sw/bin/nexus-windows-once; then
         notify-send --app-name=Windows "Could not start Windows" "This computer's firmware did not take the change. Choose Windows in its own start-up menu instead (often F12 or F8 as it starts)."
         exit 1
       fi
       exec systemctl reboot ;;
  esac
}

app="${XDG_DATA_HOME:-${HOME:-/root}/.local/share}/applications/nexus-windows.desktop"
case "${1:-ask}" in
  found) found ;;
  once)
    number="$(firmware_entry)"
    [ -n "$number" ] || { echo "Windows was not found in the firmware's list" >&2; exit 1; }
    efibootmgr --quiet --bootnext "$number" ;;
  now) go ;;
  entry)
    if found > /dev/null; then
      mkdir -p "$(dirname "$app")"
      printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=Windows' \
        'Comment=Restart into Windows (NexusOS starts again the time after)' \
        'Exec=nexus-windows' 'Icon=system-reboot' 'Categories=System;' 'Keywords=windows;dual boot;restart;games;' > "$app"
    else
      rm -f "$app"
    fi ;;
  ask)
    found > /dev/null || go
    zenity --question --title="Windows" --ok-label="Restart into Windows" --cancel-label="Cancel" \
      --text="Restart into Windows?\n\nSave your work first. The computer starts Windows this once, and NexusOS again the time after." || exit 0
    go ;;
  *) echo "nexus-windows [now|found|entry|once]" >&2; exit 2 ;;
esac
