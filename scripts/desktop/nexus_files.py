#!/usr/bin/env python3
"""The work behind Files (shell/qml/Files.qml), as the person, one JSON object
per line on standard output.

  copy DEST SRC...            copy into the folder DEST; progress lines, then the result
  move DEST SRC...            move into DEST (renamed if the name is taken there)
  move-pairs                  [[from, to], ...] on stdin: put things back (undo)
  trash PATH...               to the trash (~/.local/share/Trash, the freedesktop way), undoable
  restore NAME...             trash items (their names in Trash/files) back where they were
  trash-list                  what is in the trash, with where each came from and when
  delete PATH...              gone for good
  empty-trash                 everything in the trash, gone for good
  mkdir DIR NAME              a new folder (renamed if the name is taken)
  newfile DIR NAME            a new empty file
  rename PATH NAME            in the same folder
  bulk-rename PATTERN PATH... "Holiday #" -> Holiday 1.jpg, Holiday 2.jpg (the extension kept)
  duplicate PATH...           "Report (copy).pdf" beside each
  compress DEST.zip PATH...   a zip of the items
  extract ARCHIVE [DIR]       into DIR, or a folder named after the archive beside it
  size PATH...                bytes, files and folders, all the way down
  free DIR                    free space on DIR's disk, and where that disk is mounted
  info PATH                   type, size, dates, owner, permissions
  apps-for PATH               the apps that open it, the default first
  launch APP-ID PATH...       open them with that app
  search DIR QUERY            names containing QUERY under DIR (fd), up to 500
  recent                      recently used files (recently-used.xbel), newest first
  drives                      disks and sticks that can be opened, mounted or not
  mount DEVICE | unmount DEVICE | eject DEVICE   (udisksctl, as the person)
  unmount-path PATH           let go of a phone or a network share (gvfs)

Nothing here needs root: it is the person's files, with the person's rights.
"""
import datetime
import errno
import json
import os
import re
import shutil
import signal
import stat
import subprocess
import sys
import urllib.parse
from pathlib import Path

HOME = Path(os.environ.get("HOME", "~")).expanduser()
DATA = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share"))
TRASH = Path(os.environ.get("NEXUS_TRASH", DATA / "Trash"))
CHUNK = 1 << 20
SEARCH_LIMIT = 500


class FilesError(Exception):
    pass


def out(obj):
    print(json.dumps(obj), flush=True)


def run(command, input_text=None, timeout=None):
    r = subprocess.run(command, input=input_text, capture_output=True, text=True, check=False, timeout=timeout)
    return r.returncode, r.stdout, r.stderr


# ---- names ----

def check_name(name):
    name = str(name or "").strip()
    if not name or name in (".", "..") or "/" in name or "\0" in name:
        raise FilesError("A name cannot be empty or contain /.")
    if len(name.encode()) > 255:
        raise FilesError("That name is too long.")
    return name


def split_ext(name):
    """('archive', '.tar.gz'), ('photo', '.jpg'), ('.bashrc', '')."""
    if name.startswith(".") and name.count(".") == 1:
        return name, ""
    for double in (".tar.gz", ".tar.xz", ".tar.bz2", ".tar.zst"):
        if name.lower().endswith(double) and len(name) > len(double):
            return name[:-len(double)], name[-len(double):]
    stem, dot, ext = name.rpartition(".")
    return (stem, "." + ext) if dot and stem else (name, "")


def unique(folder, name):
    """name, or "name (2).ext", "name (3).ext"... whichever is free in folder."""
    folder = Path(folder)
    if not (folder / name).exists() and not (folder / name).is_symlink():
        return folder / name
    stem, ext = split_ext(name)
    m = re.match(r"^(.*) \((\d+)\)$", stem)
    base, n = (m.group(1), int(m.group(2))) if m else (stem, 1)
    while True:
        n += 1
        candidate = folder / f"{base} ({n}){ext}"
        if not candidate.exists() and not candidate.is_symlink():
            return candidate


def inside(path, folder):
    """True when path is folder or something in it (moving a folder into itself)."""
    try:
        Path(path).resolve().relative_to(Path(folder).resolve())
        return True
    except ValueError:
        return False


# ---- copying and moving, with progress ----

def tree_size(paths):
    total = files = folders = 0
    for p in paths:
        p = Path(p)
        if p.is_symlink() or p.is_file():
            files += 1
            try:
                total += p.lstat().st_size
            except OSError:
                pass
        elif p.is_dir():
            folders += 1
            for root, dirs, names in os.walk(p, onerror=lambda e: None):
                folders += len(dirs)
                for n in names:
                    files += 1
                    try:
                        total += os.lstat(os.path.join(root, n)).st_size
                    except OSError:
                        pass
    return total, files, folders


class Progress:
    def __init__(self, total, emit=out, every=CHUNK * 8):
        self.total, self.done, self.emit, self.every, self.last = total, 0, emit, every, -1

    def add(self, n, name):
        self.done += n
        if self.done - self.last >= self.every or self.done == self.total:
            self.last = self.done
            self.emit({"progress": self.done, "total": self.total, "file": name})


# What stops a whole copy, not just one file of it: a full or read-only disk, or one that went away.
STOPS = {errno.ENOSPC, errno.EDQUOT, errno.EROFS, errno.EIO, errno.ENODEV, errno.ENOTCONN, errno.ESTALE}


def keep_dates(src, dst):
    """The dates and permissions too, where the disk can hold them (USB sticks and phones often cannot)."""
    try:
        shutil.copystat(src, dst, follow_symlinks=False)
    except OSError:
        pass


def remove(path):
    if os.path.isdir(path) and not os.path.islink(path):
        shutil.rmtree(path)
    else:
        os.unlink(path)


def clear(path):
    """Take away an unfinished copy, as far as possible."""
    if os.path.isdir(path) and not os.path.islink(path):
        shutil.rmtree(path, ignore_errors=True)
    else:
        try:
            os.unlink(path)
        except OSError:
            pass


def copy_file(src, dst, progress):
    if os.path.islink(src):
        os.symlink(os.readlink(src), dst)
        return
    if not stat.S_ISREG(os.stat(src).st_mode):
        raise OSError(errno.EINVAL, "is not a file that can be copied (a device or a pipe)")
    with open(src, "rb") as fin, open(dst, "xb") as fout:
        try:
            while True:
                block = fin.read(CHUNK)
                if not block:
                    break
                fout.write(block)
                progress.add(len(block), os.path.basename(src))
            fout.flush()
        except BaseException:              # half a file must not look like the file
            clear(dst)
            raise
    keep_dates(src, dst)


def copy_tree(src, dst, progress, problems=None):
    """Copy a file or a folder. In a folder, a file that cannot be copied is added to problems and the rest goes on."""
    if os.path.isdir(src) and not os.path.islink(src):
        entries = sorted(os.listdir(src))
        os.mkdir(dst)
        for entry in entries:
            try:
                copy_tree(os.path.join(src, entry), os.path.join(dst, entry), progress, problems)
            except OSError as e:
                if problems is None or e.errno in STOPS:
                    raise
                problems.append(f"{entry}: {e.strerror or e}")
        keep_dates(src, dst)
    else:
        copy_file(src, dst, progress)


def copy_whole(src, target, progress):
    """copy_tree to a name that is free; if it stops part-way, what it made is removed. The files left out, as sentences."""
    problems = []
    try:
        copy_tree(str(src), str(target), progress, problems)
    except BaseException:
        clear(target)
        raise
    return problems


def move_whole(src, target, progress):
    """Move, to another disk too: the original goes only once all of it is copied. The problems, as sentences."""
    try:
        os.rename(src, target)                         # same disk: instant
        progress.add(tree_size([target])[0], os.path.basename(src))
        return []
    except OSError as e:
        if e.errno != errno.EXDEV:
            raise
    problems = copy_whole(src, target, progress)
    if problems:
        return problems + [f"{os.path.basename(src)} was copied without those, so the original was kept."]
    try:
        remove(src)
    except OSError as e:
        return [f"{os.path.basename(src)} was copied, but the original could not be removed: {e.strerror or e}"]
    return []


def transfer(op, dest, sources, emit=out):
    """copy or move sources into the folder dest; never overwrites, renames instead."""
    dest = Path(dest)
    if not dest.is_dir():
        raise FilesError(f"{dest} is not a folder.")
    sources = [Path(s) for s in sources]
    for s in sources:
        if not s.exists() and not s.is_symlink():
            raise FilesError(f"{s.name} is no longer there.")
        if s.is_dir() and not s.is_symlink() and inside(dest, s):
            raise FilesError(f"{s.name} cannot go inside itself.")
    total = tree_size(sources)[0]
    progress = Progress(total, emit)
    done, pairs, errors = [], [], []
    for s in sources:
        if op == "move" and s.parent.resolve() == dest.resolve():
            continue                                   # already there
        target = unique(dest, s.name)
        try:
            problems = (copy_whole if op == "copy" else move_whole)(s, target, progress)
            done.append(str(target))
            errors += problems
            if op == "copy" or not problems:           # an unfinished move is not one to undo
                pairs.append([str(s), str(target)])
        except OSError as e:
            errors.append(f"{s.name}: {e.strerror or e}")
    return {"done": done, "pairs": pairs, "errors": errors}


def move_pairs(pairs):
    """Undo of a move or rename: each [from, to] back to from (renamed if from is taken now)."""
    back, errors = [], []
    for frm, to in pairs:
        frm, to = Path(frm), Path(to)
        target = frm if not frm.exists() and not frm.is_symlink() else unique(frm.parent, frm.name)
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            errors += move_whole(to, target, Progress(0, emit=lambda _: None))
            back.append(str(target))
        except OSError as e:
            errors.append(f"{to.name}: {e.strerror or e}")
    return {"done": back, "errors": errors}


# ---- the trash (freedesktop.org trash specification, the home trash) ----

def trash(paths, trash_dir=None, now=None):
    trash_dir = Path(trash_dir or TRASH)
    files_dir, info_dir = trash_dir / "files", trash_dir / "info"
    files_dir.mkdir(parents=True, exist_ok=True)
    info_dir.mkdir(parents=True, exist_ok=True)
    now = now or datetime.datetime.now()
    trashed, errors = [], []
    for p in map(Path, paths):
        try:
            if p.stat(follow_symlinks=False).st_dev != files_dir.stat().st_dev:
                # Another disk (a USB stick): its own trash, through gio; not undoable here.
                status, _, err = run(["gio", "trash", "--", str(p)])
                if status != 0:
                    raise OSError(err.strip() or "could not be moved to the trash")
                trashed.append({"path": str(p), "name": None})
                continue
            name = unique(files_dir, p.name).name
            # Reserve the name first, so two trashings never pick the same one.
            info = info_dir / (name + ".trashinfo")
            with open(info, "x") as stream:
                stream.write("[Trash Info]\nPath=" + urllib.parse.quote(str(p.absolute())) +
                             "\nDeletionDate=" + now.strftime("%Y-%m-%dT%H:%M:%S") + "\n")
            try:
                os.rename(p, files_dir / name)
            except OSError:
                info.unlink()
                raise
            trashed.append({"path": str(p), "name": name})
        except OSError as e:
            errors.append(f"{p.name}: {e.strerror or e}")
    return {"trashed": trashed, "errors": errors}


def trash_info(info_path):
    path = date = ""
    try:
        for line in Path(info_path).read_text(errors="replace").splitlines():
            if line.startswith("Path="):
                path = urllib.parse.unquote(line[5:])
            elif line.startswith("DeletionDate="):
                date = line[13:]
    except OSError:
        pass
    return path, date


def trash_list(trash_dir=None):
    trash_dir = Path(trash_dir or TRASH)
    items = []
    for f in sorted((trash_dir / "files").glob("*")) if (trash_dir / "files").is_dir() else []:
        path, date = trash_info(trash_dir / "info" / (f.name + ".trashinfo"))
        items.append({"name": f.name, "trashPath": str(f), "from": path, "deleted": date, "isDir": f.is_dir()})
    items.sort(key=lambda i: i["deleted"], reverse=True)
    return {"items": items}


def restore(names, trash_dir=None):
    trash_dir = Path(trash_dir or TRASH)
    restored, errors = [], []
    for name in names:
        if not name or name in (".", "..") or "/" in name or "\0" in name:     # a name from the Trash, exactly as it is there
            raise FilesError("That is not a name in the trash.")
        src, info = trash_dir / "files" / name, trash_dir / "info" / (name + ".trashinfo")
        original, _ = trash_info(info)
        if not src.exists() and not src.is_symlink():
            errors.append(f"{name} is no longer in the trash.")
            continue
        target = Path(original) if original else HOME / name
        target = unique(target.parent, target.name)
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            left = move_whole(src, target, Progress(0, emit=lambda _: None))
            errors += left
            if not left:
                info.unlink(missing_ok=True)
            restored.append(str(target))
        except OSError as e:
            errors.append(f"{name}: {e.strerror or e}")
    return {"restored": restored, "errors": errors}


def delete(paths, trash_dir=None):
    trash_files = (Path(trash_dir or TRASH) / "files").absolute()
    gone, errors = [], []
    for p in map(Path, paths):
        try:
            if p.is_dir() and not p.is_symlink():
                shutil.rmtree(p)
            else:
                p.unlink()
            gone.append(str(p))
            # Deleting from the Trash: its record goes too.
            if p.absolute().parent == trash_files:
                (trash_files.parent / "info" / (p.name + ".trashinfo")).unlink(missing_ok=True)
        except OSError as e:
            errors.append(f"{p.name}: {e.strerror or e}")
    return {"deleted": gone, "errors": errors}


def empty_trash(trash_dir=None):
    files = Path(trash_dir or TRASH) / "files"
    result = delete(sorted(files.iterdir()) if files.is_dir() else [], trash_dir)
    info = Path(trash_dir or TRASH) / "info"
    for stale in info.glob("*.trashinfo") if info.is_dir() else []:
        if not (files / stale.name[:-len(".trashinfo")]).exists():
            stale.unlink(missing_ok=True)
    return result


def launch(app_id, paths):
    """Open the paths with the app (its desktop ID), and return at once."""
    if not re.fullmatch(r"[A-Za-z0-9._-]+", app_id or ""):
        raise FilesError("That is not an app.")
    app = app_id[:-8] if app_id.endswith(".desktop") else app_id
    subprocess.Popen(["gtk-launch", app] + list(paths), start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return {"launched": app}


# ---- making and naming ----

def make(kind, folder, name):
    target = unique(folder, check_name(name))
    if kind == "dir":
        target.mkdir()
    else:
        target.touch(exist_ok=False)
    return {"path": str(target)}


def rename(path, name):
    path = Path(path)
    name = check_name(name)
    if name == path.name:
        return {"pairs": []}
    target = path.parent / name
    # On a disk that ignores case (a USB stick), Readme and README are one file: that rename is fine.
    taken = target.exists() or target.is_symlink()
    if taken and not (name.lower() == path.name.lower() and os.path.samestat(os.lstat(target), os.lstat(path))):
        raise FilesError(f"There is already something called {name} here.")
    os.rename(path, target)
    return {"path": str(target), "pairs": [[str(path), str(target)]]}


def pattern_names(pattern, names):
    """'Holiday #' for 3 files -> Holiday 1, 2, 3 (## pads to two digits); the extensions stay."""
    pattern = check_name(pattern)
    count = len(names)
    hashes = max((len(m) for m in re.findall(r"#+", pattern)), default=0)
    width = max(hashes, len(str(count)) if hashes else 0)
    out_names = []
    for i, name in enumerate(names, 1):
        _, ext = split_ext(name)
        if hashes:
            base = re.sub(r"#+", str(i).zfill(width), pattern, count=1)
        else:
            base = f"{pattern} {str(i).zfill(len(str(count)))}"
        out_names.append(base + ext)
    return out_names


def bulk_rename(pattern, paths):
    paths = [Path(p) for p in paths]
    new_names = pattern_names(pattern, [p.name for p in paths])
    pairs, errors = [], []
    # Two steps through temporary names, so "a"->"b" and "b"->"c" never collide.
    temps = []
    for p in paths:
        t = p.parent / (".nexus-rename-" + os.urandom(4).hex())
        try:
            os.rename(p, t)
        except OSError as e:                           # none renamed rather than some hidden
            for original, temp in zip(paths, temps):
                os.rename(temp, original)
            raise FilesError(f"{p.name}: {e.strerror or e}. Nothing was renamed.")
        temps.append(t)
    for p, t, new in zip(paths, temps, new_names):
        target = unique(p.parent, new)
        try:
            os.rename(t, target)
            pairs.append([str(p), str(target)])
        except OSError as e:
            os.rename(t, p)
            errors.append(f"{p.name}: {e.strerror or e}")
    return {"pairs": pairs, "errors": errors}


def duplicate(paths, emit=out):
    done, errors = [], []
    for p in map(Path, paths):
        stem, ext = split_ext(p.name)
        target = unique(p.parent, f"{stem} (copy){ext}")
        try:
            errors += copy_whole(p, target, Progress(0, emit=lambda _: None))
            done.append(str(target))
        except OSError as e:
            errors.append(f"{p.name}: {e.strerror or e}")
    return {"done": done, "errors": errors}


# ---- archives ----

def compress(dest, paths):
    import zipfile
    dest = Path(dest)
    if dest.suffix.lower() != ".zip":
        dest = dest.with_name(dest.name + ".zip")
    dest = unique(dest.parent, dest.name)
    errors = []

    def add(z, full, name):
        try:
            if full.exists() and not full.is_file() and not full.is_dir():
                raise OSError(errno.EINVAL, "is not a file that can be compressed (a device or a pipe)")
            z.write(full, name)
        except OSError as e:
            if e.errno in STOPS:
                raise
            errors.append(f"{full.name}: {e.strerror or e}")

    try:
        # strict_timestamps: files dated before 1980 (a zip's first year) go in as 1980.
        with zipfile.ZipFile(dest, "x", zipfile.ZIP_DEFLATED, strict_timestamps=False) as z:
            for p in map(Path, paths):
                if p.is_dir() and not p.is_symlink():
                    for root, folders, names in os.walk(p):
                        if not folders and not names:          # empty folders are kept too
                            add(z, Path(root), Path(root).relative_to(p.parent))
                        for n in names + [f for f in folders if (Path(root) / f).is_symlink()]:
                            add(z, Path(root) / n, (Path(root) / n).relative_to(p.parent))
                else:
                    add(z, p, p.name)
            empty = not z.namelist()
    except BaseException:
        clear(dest)
        raise
    if empty:
        clear(dest)
        raise FilesError("Nothing could be compressed. " + " ".join(errors))
    return {"path": str(dest), "errors": errors}


def unpack(archive, target):
    """Unpack into target. Each of these keeps everything inside it: names with .. or links leading out are refused or skipped."""
    import tarfile
    import zipfile
    if zipfile.is_zipfile(archive):
        try:
            shutil.unpack_archive(str(archive), str(target), "zip")
            return
        except RuntimeError as e:
            if not isinstance(e, NotImplementedError):          # zipfile's word for "encrypted"
                raise FilesError(f"{archive.name} is locked with a password. Open it with Archive Manager, which asks for it.")
        except zipfile.BadZipFile as e:
            raise FilesError(f"{archive.name} is damaged: {e}")
    elif tarfile.is_tarfile(archive):
        try:
            with tarfile.open(archive) as t:
                t.extractall(target, filter="data")
            return
        except tarfile.FilterError:
            raise FilesError("That archive tried to put files outside its folder.")
        except (tarfile.TarError, EOFError) as e:
            raise FilesError(f"{archive.name} is damaged: {e}")
    # 7z, RAR, ISO and the rest. bsdtar itself refuses paths and links leading out of the folder.
    status, _, err = run(["bsdtar", "-xf", str(archive), "-C", str(target)], input_text="")
    if status != 0:
        raise FilesError(f"{archive.name} could not be opened: {err.strip() or 'not an archive'}")


def extract(archive, folder=None):
    archive = Path(archive)
    stem, _ = split_ext(archive.name)
    target = Path(folder) if folder else unique(archive.parent, stem)
    ours = not target.exists()
    target.mkdir(parents=True, exist_ok=True)
    try:
        unpack(archive, target)
    except BaseException:
        if ours:
            clear(target)
        raise
    return {"path": str(target)}


# ---- looking things up ----

def info(path):
    p = Path(path)
    st = p.lstat()
    status, mime, _ = run(["file", "--brief", "--mime-type", str(p)])
    import pwd
    try:
        owner = pwd.getpwuid(st.st_uid).pw_name
    except KeyError:
        owner = str(st.st_uid)
    return {"path": str(p), "mime": mime.strip() if status == 0 else "", "size": st.st_size,
            "modified": int(st.st_mtime), "accessed": int(st.st_atime),
            "created": int(getattr(st, "st_birthtime", st.st_ctime)),
            "owner": owner, "mode": stat.filemode(st.st_mode), "link": os.readlink(p) if p.is_symlink() else ""}


def free(folder):
    p = Path(folder).resolve()
    mount = p
    while not os.path.ismount(mount) and mount != mount.parent:
        mount = mount.parent
    usage = shutil.disk_usage(p)
    return {"free": usage.free, "total": usage.total, "mount": str(mount)}


def desktop_name(desktop_id):
    dirs = [DATA] + [Path(d) for d in os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":") if d]
    for d in dirs:
        f = d / "applications" / desktop_id
        if f.is_file():
            try:
                for line in f.read_text(errors="replace").splitlines():
                    if line.startswith("Name="):
                        return line[5:].strip()
            except OSError:
                pass
    return desktop_id.removesuffix(".desktop")


def parse_gio_mime(text):
    """`gio mime TYPE` -> (default id, [ids])."""
    default, apps, section = "", [], ""
    for line in text.splitlines():
        m = re.match(r"Default application for .*: (\S+)", line)
        if m:
            default = m.group(1)
        elif line.startswith("Registered applications") or line.startswith("Recommended applications"):
            section = "list"
        elif section == "list" and line.startswith("\t") and line.strip().endswith(".desktop"):
            if line.strip() not in apps:
                apps.append(line.strip())
        elif not line.startswith("\t"):
            section = ""
    return default, apps


def apps_for(path):
    status, mime, _ = run(["file", "--brief", "--mime-type", str(path)])
    mime = mime.strip() if status == 0 else "application/octet-stream"
    if Path(path).is_dir():
        mime = "inode/directory"
    _, text, _ = run(["gio", "mime", mime])
    default, ids = parse_gio_mime(text)
    ordered = ([default] if default else []) + [i for i in ids if i != default]
    return {"mime": mime, "apps": [{"id": i, "name": desktop_name(i), "default": i == default} for i in ordered]}


def walk_search(folder, query):
    """Without fd: names containing query, any case, in the same order of limits."""
    q, found = query.lower(), []
    for root, dirs, files in os.walk(folder):
        dirs[:] = [d for d in dirs if d != ".git"]
        for name in dirs + files:
            if q in name.lower():
                found.append(os.path.join(root, name) + ("/" if name in dirs else ""))
                if len(found) >= SEARCH_LIMIT:
                    return found
    return found


def search(folder, query, runner=run):
    query = str(query or "").strip()
    if not query:
        return {"results": []}
    try:
        status, text, _ = runner(["fd", "--hidden", "--ignore-case", "--fixed-strings", "--max-results", str(SEARCH_LIMIT),
                                  "--exclude", ".git", "--absolute-path", "--", query, str(folder)])
    except FileNotFoundError:
        text = "\n".join(walk_search(folder, query))
    results = []
    for line in text.splitlines():
        p = line.rstrip("/")
        if p:
            results.append({"path": p, "isDir": line.endswith("/") or os.path.isdir(p)})
    return {"results": results, "more": len(results) >= SEARCH_LIMIT}


def recent(xbel=None, limit=50):
    import xml.etree.ElementTree as ET
    xbel = Path(xbel or DATA / "recently-used.xbel")
    items = []
    try:
        root = ET.parse(xbel).getroot()
    except (OSError, ET.ParseError):
        return {"items": []}
    for b in root.iter("bookmark"):
        href = b.get("href", "")
        if not href.startswith("file://"):
            continue
        path = urllib.parse.unquote(href[7:])
        if os.path.exists(path):
            items.append({"path": path, "when": b.get("visited") or b.get("modified") or ""})
    items.sort(key=lambda i: i["when"], reverse=True)
    seen, result = set(), []
    for i in items:
        if i["path"] not in seen:
            seen.add(i["path"])
            result.append(i)
    return {"items": result[:limit]}


SYSTEM_MOUNTS = re.compile(r"^(/|/boot.*|/nix.*|/var.*|/home|/efi|\[SWAP\])$")


def gvfs_mounts(folder=None):
    """Phones (MTP, iPhone) and network shares mounted by gvfs: their folders under $XDG_RUNTIME_DIR/gvfs."""
    folder = Path(folder or Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "gvfs")
    found = []
    try:
        entries = sorted(folder.iterdir())
    except OSError:
        return found
    for e in entries:
        kind, _, rest = e.name.partition(":")
        fields = dict(part.split("=", 1) for part in rest.split(",") if "=" in part)
        label = urllib.parse.unquote(fields.get("host") or fields.get("server") or e.name).replace("_", " ")
        if kind in ("smb-share", "sftp", "ftp", "dav", "davs") and fields.get("share"):
            label = f"{fields['share']} on {label}"
        found.append({"device": "", "label": label, "size": 0, "mount": str(e), "removable": True, "free": 0, "fs": kind})
    return found


def unmount_path(path):
    """A gvfs mount (a phone, a share) is let go with gio."""
    status, _, err = run(["gio", "mount", "-u", "--", str(path)])
    if status != 0:
        raise FilesError(err.strip() or "Could not let go of it.")
    return {"mount": str(path)}


def drives(text=None, gvfs=None):
    """lsblk's JSON -> what a person would open: sticks, external disks and other partitions, not the system;
    then phones and shares mounted by gvfs."""
    if text is None:
        _, text, _ = run(["lsblk", "--json", "--bytes", "--output",
                          "NAME,PATH,LABEL,SIZE,MOUNTPOINT,RM,HOTPLUG,TYPE,FSTYPE,FSAVAIL,MODEL"])
    try:
        devices = json.loads(text or "{}").get("blockdevices", [])
    except ValueError:
        devices = []
    found = []

    def walk(dev, parent):
        for child in dev.get("children") or []:
            walk(child, dev)
        if not dev.get("fstype") or dev.get("fstype") in ("swap", "crypto_LUKS", "LVM2_member"):
            return
        mount = dev.get("mountpoint") or ""
        if SYSTEM_MOUNTS.match(mount):
            return
        removable = bool(dev.get("rm") or dev.get("hotplug") or (parent or {}).get("rm") or (parent or {}).get("hotplug"))
        size = int(dev.get("size") or 0)
        label = dev.get("label") or (parent or {}).get("model") or f"{size / 1e9:.0f} GB drive"
        found.append({"device": dev.get("path"), "label": str(label).strip(), "size": size, "mount": mount,
                      "removable": removable, "free": int(dev.get("fsavail") or 0), "fs": dev.get("fstype")})

    for d in devices:
        walk(d, None)
    return {"drives": found + gvfs_mounts(gvfs)}


def udisks(action, device, runner=run):
    if not re.fullmatch(r"/dev/[A-Za-z0-9/_-]+", str(device)):
        raise FilesError("That is not a drive.")
    cmd = {"mount": ["udisksctl", "mount", "--no-user-interaction", "-b", device],
           "unmount": ["udisksctl", "unmount", "-b", device],
           "eject": ["udisksctl", "power-off", "-b", device]}[action]
    if action == "eject":
        runner(["udisksctl", "unmount", "-b", device])
    status, text, err = runner(cmd)
    if status != 0:
        raise FilesError((err or text).strip().splitlines()[-1] if (err or text).strip() else f"Could not {action} it.")
    m = re.search(r" at (/\S+?)\.?$", text.strip())
    return {"device": device, "mount": m.group(1) if m else ""}


def main(argv=None):
    if argv is None:
        argv = sys.argv[1:]
        # Cancelled in Files: stop as at an error, so an unfinished copy is cleaned up.
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    if not argv:
        print(__doc__, file=sys.stderr)
        return 2
    cmd, args = argv[0], argv[1:]
    try:
        if cmd in ("copy", "move") and len(args) >= 2:
            result = transfer(cmd, args[0], args[1:])
        elif cmd == "move-pairs":
            result = move_pairs(json.loads(sys.stdin.read() or "[]"))
        elif cmd == "trash" and args:
            result = trash(args)
        elif cmd == "restore" and args:
            result = restore(args)
        elif cmd == "trash-list":
            result = trash_list()
        elif cmd == "delete" and args:
            result = delete(args)
        elif cmd == "empty-trash" and not args:
            result = empty_trash()
        elif cmd == "launch" and len(args) >= 2:
            result = launch(args[0], args[1:])
        elif cmd == "mkdir" and len(args) == 2:
            result = make("dir", *args)
        elif cmd == "newfile" and len(args) == 2:
            result = make("file", *args)
        elif cmd == "rename" and len(args) == 2:
            result = rename(*args)
        elif cmd == "bulk-rename" and len(args) >= 2:
            result = bulk_rename(args[0], args[1:])
        elif cmd == "duplicate" and args:
            result = duplicate(args)
        elif cmd == "compress" and len(args) >= 2:
            result = compress(args[0], args[1:])
        elif cmd == "extract" and 1 <= len(args) <= 2:
            result = extract(*args)
        elif cmd == "size" and args:
            total, files, folders = tree_size(args)
            result = {"bytes": total, "files": files, "folders": folders}
        elif cmd == "free" and len(args) == 1:
            result = free(args[0])
        elif cmd == "info" and len(args) == 1:
            result = info(args[0])
        elif cmd == "apps-for" and len(args) == 1:
            result = apps_for(args[0])
        elif cmd == "search" and len(args) == 2:
            result = search(*args)
        elif cmd == "recent":
            result = recent()
        elif cmd == "drives":
            result = drives()
        elif cmd == "unmount-path" and len(args) == 1:
            result = unmount_path(args[0])
        elif cmd in ("mount", "unmount", "eject") and len(args) == 1:
            result = udisks(cmd, args[0])
        else:
            print(__doc__, file=sys.stderr)
            return 2
    except FilesError as e:
        out({"error": str(e)})
        return 1
    except OSError as e:
        out({"error": e.strerror or str(e)})
        return 1
    except (ValueError, RuntimeError, EOFError, shutil.Error) as e:    # still an answer Files can show
        out({"error": str(e) or type(e).__name__})
        return 1
    out(result)
    return 0 if not result.get("errors") else 1


if __name__ == "__main__":
    sys.exit(main())
