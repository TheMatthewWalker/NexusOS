#!/usr/bin/env python3
"""Storage (Settings, Storage): what is using the disk, and making room.

  nexus-storage report         the disk, and how much each kind of file uses (JSON)
  nexus-storage empty-trash    empty the trash
  nexus-storage clear-cache    remove what apps keep in ~/.cache (they make it again when needed)
  nexus-storage tidy-trash     remove what went in the trash more than 30 days ago (each day, when
                               ~/.config/nexusos/tidy-trash exists: Settings, Storage, as Storage Sense)
  nexus-storage clean-system   (root, through pkexec: nexus-storage-clean) remove system versions
                               older than two weeks (the one running and the two before it stay)
                               and apps' unused runtimes, then free the space they used
"""
import json
import os
import re
import time
from pathlib import Path
import shutil
import subprocess
import sys

HOME = Path(os.environ.get("HOME", "~")).expanduser()
DATA = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache"))
TRASH = DATA / "Trash"
PROFILES = Path("/nix/var/nix/profiles")
KEEP_CACHE = {"nexusos"}        # Nexus's own (models being downloaded): not "cache" to the person


def user_folder(key, name, dirs=None):
    """Documents and the rest have the language's own names (xdg-user-dirs: Dokumente), kept in user-dirs.dirs."""
    dirs = dirs or Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config")) / "user-dirs.dirs"
    try:
        m = re.search(rf'^XDG_{key}_DIR="(.*)"$', dirs.read_text(errors="replace"), re.M)
    except OSError:
        m = None
    path = Path(m.group(1).replace("$HOME", str(HOME), 1)) if m else HOME / name
    # One that was turned off points at the home folder itself.
    return path if path.is_absolute() and path != HOME else HOME / name


FOLDERS = [
    ("Documents", user_folder("DOCUMENTS", "Documents")), ("Downloads", user_folder("DOWNLOAD", "Downloads")),
    ("Pictures", user_folder("PICTURES", "Pictures")), ("Videos", user_folder("VIDEOS", "Videos")),
    ("Music", user_folder("MUSIC", "Music")), ("Desktop", user_folder("DESKTOP", "Desktop")),
    ("Apps from Flathub", DATA / "flatpak"), ("Trash", TRASH), ("Caches", CACHE),
    ("Local AI models", DATA / "nexusos"),
]


def run(command, timeout=None):
    r = subprocess.run(command, capture_output=True, text=True, check=False, timeout=timeout)
    return r.returncode, r.stdout, r.stderr


def size_of(path, runner=run):
    if not Path(path).exists():
        return 0
    try:
        status, out, _ = runner(["du", "-s", "-B1", "-x", str(path)], timeout=120)
    except subprocess.TimeoutExpired:
        return 0
    try:
        return int(out.split()[0]) if status in (0, 1) and out else 0
    except ValueError:
        return 0


def volume(path):
    st = os.statvfs(path)
    return {"path": str(path), "totalBytes": st.f_blocks * st.f_frsize, "freeBytes": st.f_bavail * st.f_frsize,
            "usedBytes": (st.f_blocks - st.f_bfree) * st.f_frsize, "device": os.stat(path).st_dev}


def generations(profiles=None):
    """system-N-link names, oldest first (by N: 10 comes after 9)."""
    profiles = profiles or PROFILES
    if not profiles.is_dir():
        return []
    names = [p.name for p in profiles.glob("system-*-link") if p.name[len("system-"):-len("-link")].isdigit()]
    return sorted(names, key=lambda n: int(n[len("system-"):-len("-link")]))


def report(runner=run):
    volumes, seen = [], set()
    for p in ("/", str(HOME)):
        try:
            v = volume(p)
        except OSError:
            continue
        if v["device"] not in seen:
            seen.add(v["device"])
            volumes.append({k: v[k] for k in ("path", "totalBytes", "freeBytes", "usedBytes")})
    kinds = [{"label": label, "path": str(path), "bytes": size_of(path, runner)} for label, path in FOLDERS]
    return {"volumes": volumes, "kinds": [k for k in kinds if k["bytes"] > 0], "systemVersions": len(generations())}


def used(entry):
    """The space a file or folder takes, counting what can be read (a folder that cannot must not stop its removal)."""
    total = 0
    if entry.is_symlink() or not entry.is_dir():
        return entry.lstat().st_blocks * 512
    for root, _, names in os.walk(entry):
        for n in names:
            try:
                total += os.lstat(os.path.join(root, n)).st_blocks * 512
            except OSError:
                pass
    return total


def empty_dir(path, keep=()):
    if not Path(path).is_dir():
        return 0
    return sum(remove(entry) for entry in Path(path).iterdir() if entry.name not in keep)


def empty_trash():
    freed = empty_dir(TRASH / "files") + empty_dir(TRASH / "info") + empty_dir(TRASH / "expunged")
    return {"message": "The trash is empty.", "freedBytes": freed}


TIDY_DAYS = 30


def remove(entry):
    """Delete a file or folder, returning the space it freed."""
    try:
        freed = used(entry)
        if entry.is_dir() and not entry.is_symlink():
            # Read-only folders inside (Go's module cache, for one) are the person's too: open them, then delete.
            for root, folders, _ in os.walk(entry):
                for d in [root] + [os.path.join(root, f) for f in folders]:
                    try:
                        if not os.path.islink(d):
                            os.chmod(d, 0o700)
                    except OSError:
                        pass
            shutil.rmtree(entry, ignore_errors=True)
            return max(0, freed - used(entry)) if entry.exists() else freed
        entry.unlink()
        return freed
    except OSError:
        return 0


def deleted_at(info):
    """When a .trashinfo says its file went in the trash (seconds), or None."""
    import datetime
    try:
        for line in info.read_text(errors="replace").splitlines():
            if line.startswith("DeletionDate="):
                return datetime.datetime.fromisoformat(line.split("=", 1)[1].strip()).timestamp()
    except (OSError, ValueError):
        pass
    return None


def tidy_trash(days=TIDY_DAYS, now=None, trash=None):
    """Remove what went in the trash more than `days` ago; anything newer, or undated, stays."""
    trash = Path(trash or TRASH)
    now = time.time() if now is None else now
    freed, count = 0, 0
    info_dir = trash / "info"
    if info_dir.is_dir():
        for info in info_dir.glob("*.trashinfo"):
            when = deleted_at(info)
            if when is None or now - when < days * 86400:
                continue
            name = info.name[:-len(".trashinfo")]
            target = trash / "files" / name
            if "/" in name or name in ("", ".", ".."):
                continue
            freed += remove(target) if target.exists() or target.is_symlink() else 0
            if target.exists():        # it could not be deleted: it stays in the trash, with its record
                continue
            freed += remove(info)
            count += 1
    return {"message": f"{count} item{'s' if count != 1 else ''} older than {days} days removed from the trash.",
            "freedBytes": freed, "removed": count}


def clear_cache():
    freed = empty_dir(CACHE, keep=KEEP_CACHE)
    return {"message": "Caches cleared. Apps make what they need again as you use them.", "freedBytes": freed}


def clean_system(runner=run):
    if os.geteuid() != 0:
        return {"error": "Removing earlier system versions needs an administrator."}
    before = volume("/nix")["freeBytes"] if Path("/nix").exists() else 0
    # Older than two weeks, but always the running version and the two before it (for Earlier versions).
    gens = generations()
    keep = set(gens[-3:])
    try:      # the version in use, even after going back to an earlier one
        keep.add(os.readlink(PROFILES / "system"))
    except OSError:
        pass
    for name in gens:
        if name in keep:
            continue
        number = name[len("system-"):-len("-link")]
        link = PROFILES / name
        try:
            age = time.time() - link.lstat().st_mtime
        except OSError:
            continue
        if age > 14 * 86400 and number.isdigit():
            runner(["nix-env", "--profile", str(PROFILES / "system"), "--delete-generations", number])
    runner(["flatpak", "uninstall", "--system", "--unused", "--noninteractive", "-y"])
    status, _, err = runner(["nix-store", "--gc"])
    if status != 0:
        return {"error": "The space could not be freed: " + (err.strip().splitlines() or ["nix-store failed"])[-1]}
    # The start-up menu lists only the versions that are left.
    runner(["/run/current-system/bin/switch-to-configuration", "boot"])
    after = volume("/nix")["freeBytes"] if Path("/nix").exists() else 0
    return {"message": "Earlier system versions older than two weeks were removed.", "freedBytes": max(0, after - before)}


def main(argv):
    ops = {"report": report, "empty-trash": empty_trash, "clear-cache": clear_cache, "clean-system": clean_system,
           "tidy-trash": tidy_trash}
    if len(argv) != 1 or argv[0] not in ops:
        print(json.dumps({"error": "Use: " + ", ".join(ops)}))
        return 2
    result = ops[argv[0]]()
    print(json.dumps(result))
    return 1 if "error" in result else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
