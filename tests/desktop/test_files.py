"""Files' helper: copying and moving never overwrite, the trash can be undone, names are checked, archives stay inside."""
import datetime
import errno
import importlib.util
import json
import os
import shutil
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("nexus_files", ROOT / "scripts/desktop/nexus_files.py")
F = importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.a, self.b = self.tmp / "a", self.tmp / "b"
        self.a.mkdir()
        self.b.mkdir()
        self.events = []

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def file(self, path, text="x"):
        path = Path(path)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path


class Names(Base):
    def test_unique_names_and_extensions(self):
        self.assertEqual(F.split_ext("photo.jpg"), ("photo", ".jpg"))
        self.assertEqual(F.split_ext("backup.tar.gz"), ("backup", ".tar.gz"))
        self.assertEqual(F.split_ext(".bashrc"), (".bashrc", ""))
        self.assertEqual(F.split_ext("README"), ("README", ""))
        self.file(self.a / "Report.pdf")
        self.assertEqual(F.unique(self.a, "Report.pdf").name, "Report (2).pdf")
        self.file(self.a / "Report (2).pdf")
        self.assertEqual(F.unique(self.a, "Report (2).pdf").name, "Report (3).pdf")
        self.assertEqual(F.unique(self.a, "new.txt").name, "new.txt")

    def test_bad_names_are_refused(self):
        for bad in ["", "  ", ".", "..", "a/b", "x" * 300]:
            with self.assertRaises(F.FilesError, msg=bad):
                F.check_name(bad)

    def test_rename_and_bulk_rename(self):
        p = self.file(self.a / "old.txt")
        r = F.rename(p, "new.txt")
        self.assertTrue((self.a / "new.txt").exists())
        self.assertEqual(r["pairs"], [[str(p), str(self.a / "new.txt")]])
        self.file(self.a / "taken.txt")
        with self.assertRaisesRegex(F.FilesError, "already something"):
            F.rename(self.a / "new.txt", "taken.txt")
        self.assertEqual(F.pattern_names("Holiday #", ["b.jpg", "a.png", "c"]), ["Holiday 1.jpg", "Holiday 2.png", "Holiday 3"])
        self.assertEqual(F.pattern_names("Scan ###", ["x.pdf"]), ["Scan 001.pdf"])
        self.assertEqual(F.pattern_names("Trip", [f"{i}.jpg" for i in range(12)])[0], "Trip 01.jpg")
        files = [self.file(self.b / n) for n in ("one.jpg", "two.jpg", "three.png")]
        r = F.bulk_rename("Holiday #", files)
        self.assertEqual(sorted(p.name for p in self.b.iterdir()), ["Holiday 1.jpg", "Holiday 2.jpg", "Holiday 3.png"])
        self.assertEqual(len(r["pairs"]), 3)

    def test_new_folder_and_file_never_clash(self):
        self.assertEqual(Path(F.make("dir", self.a, "New folder")["path"]).name, "New folder")
        self.assertEqual(Path(F.make("dir", self.a, "New folder")["path"]).name, "New folder (2)")
        self.assertEqual(Path(F.make("file", self.a, "notes.txt")["path"]).name, "notes.txt")
        with self.assertRaises(F.FilesError):
            F.make("dir", self.a, "../escape")


class Transfer(Base):
    def test_copy_keeps_both_and_reports_progress(self):
        self.file(self.a / "doc.txt", "hello")
        self.file(self.a / "folder" / "inner.txt", "world")
        self.file(self.b / "doc.txt", "already here")
        r = F.transfer("copy", self.b, [self.a / "doc.txt", self.a / "folder"], emit=self.events.append)
        self.assertEqual(r["errors"], [])
        self.assertEqual((self.b / "doc.txt").read_text(), "already here")
        self.assertEqual((self.b / "doc (2).txt").read_text(), "hello")
        self.assertEqual((self.b / "folder" / "inner.txt").read_text(), "world")
        self.assertTrue((self.a / "doc.txt").exists())
        self.assertEqual(self.events[-1]["progress"], self.events[-1]["total"])

    def test_copy_into_the_same_folder_makes_a_copy(self):
        self.file(self.a / "doc.txt")
        F.transfer("copy", self.a, [self.a / "doc.txt"], emit=self.events.append)
        self.assertTrue((self.a / "doc (2).txt").exists())

    def test_move_and_put_back(self):
        src = self.file(self.a / "doc.txt", "hello")
        r = F.transfer("move", self.b, [src], emit=self.events.append)
        self.assertFalse(src.exists())
        self.assertEqual((self.b / "doc.txt").read_text(), "hello")
        F.move_pairs(r["pairs"])                   # undo
        self.assertEqual(src.read_text(), "hello")
        self.assertFalse((self.b / "doc.txt").exists())

    def test_a_folder_never_goes_inside_itself(self):
        (self.a / "sub").mkdir()
        with self.assertRaisesRegex(F.FilesError, "inside itself"):
            F.transfer("move", self.a / "sub", [self.a], emit=self.events.append)
        with self.assertRaisesRegex(F.FilesError, "not a folder"):
            F.transfer("copy", self.a / "nope", [self.a], emit=self.events.append)

    def test_duplicate(self):
        self.file(self.a / "Report.pdf")
        r = F.duplicate([self.a / "Report.pdf"])
        self.assertEqual(Path(r["done"][0]).name, "Report (copy).pdf")


class AwkwardCopies(Base):
    """USB sticks and phones that keep no permissions, pipes, full disks, unreadable files."""

    def test_a_disk_that_keeps_no_permissions_still_gets_the_files(self):
        self.file(self.a / "folder" / "inner.txt", "hello")
        with mock.patch.object(F.shutil, "copystat", side_effect=PermissionError(1, "Operation not permitted")):
            r = F.transfer("copy", self.b, [self.a / "folder"], emit=self.events.append)
        self.assertEqual(r["errors"], [])
        self.assertEqual((self.b / "folder" / "inner.txt").read_text(), "hello")

    def test_one_bad_item_does_not_stop_the_folder_and_a_move_keeps_the_original(self):
        self.file(self.a / "folder" / "a.txt", "a")
        os.mkfifo(self.a / "folder" / "b-pipe")
        self.file(self.a / "folder" / "c.txt", "c")
        r = F.transfer("copy", self.b, [self.a / "folder"], emit=self.events.append)
        self.assertEqual(sorted(os.listdir(self.b / "folder")), ["a.txt", "c.txt"])
        self.assertEqual(len(r["errors"]), 1)
        self.assertIn("b-pipe", r["errors"][0])
        with mock.patch.object(F.os, "rename", side_effect=OSError(errno.EXDEV, "another disk")):
            r = F.transfer("move", self.b, [self.a / "folder"], emit=self.events.append)
        self.assertTrue((self.a / "folder" / "a.txt").exists())
        self.assertIn("the original was kept", " ".join(r["errors"]))
        self.assertEqual(r["pairs"], [])                    # nothing to undo: it was not moved

    def test_a_full_disk_leaves_no_half_copy(self):
        self.file(self.a / "folder" / "a.txt", "a")
        self.file(self.a / "folder" / "b.txt", "b")
        class Full(F.Progress):
            def add(self, n, name):
                if name == "b.txt":
                    raise OSError(errno.ENOSPC, "No space left on device")
        with mock.patch.object(F, "Progress", Full):
            r = F.transfer("copy", self.b, [self.a / "folder"], emit=self.events.append)
        self.assertEqual(r["errors"], ["folder: No space left on device"])
        self.assertEqual(os.listdir(self.b), [])
        self.assertTrue((self.a / "folder" / "b.txt").exists())

    def test_a_copy_whose_original_cannot_be_removed_is_kept(self):
        self.file(self.a / "doc.txt", "hello")
        with mock.patch.object(F.os, "rename", side_effect=OSError(errno.EXDEV, "another disk")), \
             mock.patch.object(F, "remove", side_effect=PermissionError(13, "Permission denied")):
            r = F.transfer("move", self.b, [self.a / "doc.txt"], emit=self.events.append)
        self.assertEqual((self.b / "doc.txt").read_text(), "hello")
        self.assertIn("could not be removed", r["errors"][0])

    def test_renaming_to_another_case_never_replaces_another_file(self):
        self.file(self.a / "Readme", "mine")
        self.file(self.a / "README", "yours")
        with self.assertRaisesRegex(F.FilesError, "already something"):
            F.rename(self.a / "Readme", "README")
        self.assertEqual((self.a / "README").read_text(), "yours")
        F.rename(self.a / "Readme", "readme")

    def test_a_bulk_rename_that_cannot_start_hides_nothing(self):
        paths = [self.file(self.a / n) for n in ("x", "y", "z")]
        real = os.rename
        def rename(src, dst):
            if Path(src).name == "z":
                raise PermissionError(13, "Permission denied")
            real(src, dst)
        with mock.patch.object(F.os, "rename", rename), self.assertRaisesRegex(F.FilesError, "Nothing was renamed"):
            F.bulk_rename("Holiday #", paths)
        self.assertEqual(sorted(os.listdir(self.a)), ["x", "y", "z"])


class Trash(Base):
    def test_names_with_spaces_at_the_ends_come_back(self):
        trash_dir = self.tmp / "Trash"
        doc = self.file(self.a / " draft ", "keep me")
        name = F.trash([doc], trash_dir)["trashed"][0]["name"]
        self.assertEqual(F.restore([name], trash_dir), {"restored": [str(doc)], "errors": []})
        with self.assertRaises(F.FilesError):
            F.restore(["../x"], trash_dir)

    def test_trash_restore_and_list(self):
        trash_dir = self.tmp / "Trash"
        doc = self.file(self.a / "doc.txt", "keep me")
        when = datetime.datetime(2026, 11, 30, 9, 15)
        r = F.trash([doc], trash_dir, when)
        name = r["trashed"][0]["name"]
        self.assertFalse(doc.exists())
        self.assertTrue((trash_dir / "files" / name).exists())
        info = (trash_dir / "info" / (name + ".trashinfo")).read_text()
        self.assertIn("Path=" + str(doc), info)
        self.assertIn("DeletionDate=2026-11-30T09:15:00", info)
        listed = F.trash_list(trash_dir)["items"]
        self.assertEqual([(i["name"], i["from"]) for i in listed], [(name, str(doc))])
        # Something else took the name meanwhile: restored beside it, nothing lost.
        self.file(doc, "new one")
        back = F.restore([name], trash_dir)["restored"][0]
        self.assertEqual(Path(back).name, "doc (2).txt")
        self.assertEqual(Path(back).read_text(), "keep me")
        self.assertEqual(F.trash_list(trash_dir)["items"], [])

    def test_two_with_one_name(self):
        trash_dir = self.tmp / "Trash"
        F.trash([self.file(self.a / "x.txt")], trash_dir)
        r = F.trash([self.file(self.b / "x.txt")], trash_dir)
        self.assertEqual(r["trashed"][0]["name"], "x (2).txt")

    def test_delete(self):
        self.file(self.a / "folder" / "f")
        F.delete([self.a / "folder"])
        self.assertFalse((self.a / "folder").exists())


class TrashEmptying(Base):
    def test_deleting_from_the_trash_removes_its_record_and_empty_clears_all(self):
        trash_dir = self.tmp / "Trash"
        a = self.file(self.a / "a.txt", "a")
        b = self.file(self.a / "b.txt", "b")
        F.trash([str(a), str(b)], trash_dir)
        F.delete([str(trash_dir / "files" / "a.txt")], trash_dir)
        self.assertFalse((trash_dir / "info" / "a.txt.trashinfo").exists())
        self.assertTrue((trash_dir / "info" / "b.txt.trashinfo").exists())
        r = F.empty_trash(trash_dir)
        self.assertEqual(len(r["deleted"]), 1)
        self.assertEqual(list((trash_dir / "files").iterdir()), [])
        self.assertEqual(list((trash_dir / "info").iterdir()), [])

    def test_launch_takes_only_desktop_ids(self):
        with self.assertRaises(F.FilesError):
            F.launch("../../bin/sh", ["/tmp/x"])


class Archives(Base):
    def test_compress_and_extract(self):
        self.file(self.a / "pics" / "one.jpg", "1")
        self.file(self.a / "notes.txt", "n")
        z = Path(F.compress(self.b / "bundle", [self.a / "pics", self.a / "notes.txt"])["path"])
        self.assertEqual(z.name, "bundle.zip")
        self.assertEqual(sorted(zipfile.ZipFile(z).namelist()), ["notes.txt", "pics/one.jpg"])
        out = Path(F.extract(z)["path"])
        self.assertEqual(out.name, "bundle")
        self.assertEqual((out / "pics" / "one.jpg").read_text(), "1")

    def test_an_archive_cannot_escape(self):
        evil = self.a / "evil.zip"
        with zipfile.ZipFile(evil, "w") as z:
            z.writestr("../../escaped.txt", "x")
        try:
            F.extract(evil)
        except F.FilesError:
            pass
        self.assertFalse((self.tmp / "escaped.txt").exists())
        self.assertFalse((self.tmp.parent / "escaped.txt").exists())

    def test_a_tar_that_leads_outside_is_refused_and_leaves_nothing(self):
        import io
        import tarfile
        for how in ("dots", "link"):
            evil = self.a / f"{how}.tar.gz"
            with tarfile.open(evil, "w:gz") as t:
                if how == "link":
                    link = tarfile.TarInfo("way-out")
                    link.type, link.linkname = tarfile.SYMTYPE, str(self.tmp)
                    t.addfile(link)
                member = tarfile.TarInfo("way-out/escaped.txt" if how == "link" else "../escaped.txt")
                member.size = 1
                t.addfile(member, io.BytesIO(b"x"))
            with self.assertRaisesRegex(F.FilesError, "outside its folder"):
                F.extract(evil)
            self.assertFalse((self.a / "escaped.txt").exists() or (self.tmp / "escaped.txt").exists())
            self.assertFalse((self.a / how).exists())

    def test_compress_keeps_empty_folders_old_dates_and_reports_what_it_left_out(self):
        (self.a / "pics" / "empty").mkdir(parents=True)
        old = self.file(self.a / "pics" / "old.jpg", "1")
        os.utime(old, (0, 0))                                 # 1970: before zip's first year
        (self.a / "pics" / "broken").symlink_to(self.a / "gone")
        r = F.compress(self.b / "bundle", [self.a / "pics"])
        self.assertEqual(sorted(zipfile.ZipFile(r["path"]).namelist()), ["pics/empty/", "pics/old.jpg"])
        self.assertEqual(len(r["errors"]), 1)
        self.assertIn("broken", r["errors"][0])

    def test_a_damaged_archive_leaves_no_empty_folder(self):
        bad = self.file(self.a / "bad.tar.gz", "not a tar")
        with mock.patch.object(F, "run", return_value=(1, "", "Unrecognized archive format")), self.assertRaisesRegex(F.FilesError, "could not be opened"):
            F.extract(bad)
        self.assertFalse((self.a / "bad").exists())


class LookUps(Base):
    def test_size_counts_everything(self):
        self.file(self.a / "x", "12345")
        self.file(self.a / "d" / "y", "123")
        self.assertEqual(F.tree_size([self.a]), (8, 2, 2))

    def test_free_space_names_the_mount(self):
        r = F.free(str(self.a))
        self.assertGreater(r["total"], 0)
        self.assertTrue(os.path.ismount(r["mount"]))
        self.assertTrue(str(self.a.resolve()).startswith(r["mount"]))

    def test_search_works_without_fd(self):
        self.file(self.a / "Notes.txt")
        self.file(self.a / "deep" / "more notes" / "x")
        def missing(cmd):
            raise FileNotFoundError(cmd[0])
        r = F.search(str(self.a), "NOTE", runner=missing)
        self.assertEqual(sorted(os.path.basename(i["path"]) for i in r["results"]), ["Notes.txt", "more notes"])
        self.assertTrue(next(i for i in r["results"] if i["path"].endswith("more notes"))["isDir"])

    def test_gio_mime_is_read(self):
        text = ("Default application for “text/plain”: org.gnome.TextEditor.desktop\n"
                "Registered applications:\n\torg.gnome.TextEditor.desktop\n\tcodium.desktop\n"
                "Recommended applications:\n\torg.gnome.TextEditor.desktop\n")
        self.assertEqual(F.parse_gio_mime(text), ("org.gnome.TextEditor.desktop", ["org.gnome.TextEditor.desktop", "codium.desktop"]))

    def test_search_uses_fd_literally(self):
        calls = []
        def runner(cmd, *a, **k):
            calls.append(cmd)
            return 0, f"{self.a}/Plan.odt\n{self.a}/plans/\n", ""
        r = F.search(self.a, "plan", runner)
        self.assertEqual(r["results"], [{"path": f"{self.a}/Plan.odt", "isDir": False}, {"path": f"{self.a}/plans", "isDir": True}])
        self.assertIn("--fixed-strings", calls[0])
        self.assertEqual(calls[0][-2:], ["plan", str(self.a)])
        self.assertEqual(F.search(self.a, "  ", runner)["results"], [])

    def test_recent_files(self):
        f = self.file(self.a / "Report.pdf")
        xbel = self.tmp / "recent.xbel"
        xbel.write_text(f'''<?xml version="1.0"?><xbel version="1.0">
<bookmark href="file://{f}" added="2026-11-01T10:00:00Z" visited="2026-11-29T10:00:00Z"/>
<bookmark href="file:///gone/away.txt" visited="2026-11-30T10:00:00Z"/>
<bookmark href="https://example.com" visited="2026-11-30T11:00:00Z"/></xbel>''')
        self.assertEqual([i["path"] for i in F.recent(xbel)["items"]], [str(f)])
        self.assertEqual(F.recent(self.tmp / "missing.xbel")["items"], [])

    def test_drives_leave_the_system_out(self):
        lsblk = json.dumps({"blockdevices": [
            {"name": "nvme0n1", "path": "/dev/nvme0n1", "rm": False, "hotplug": False, "type": "disk", "model": "Samsung", "children": [
                {"name": "nvme0n1p1", "path": "/dev/nvme0n1p1", "fstype": "vfat", "mountpoint": "/boot", "size": 1, "rm": False},
                {"name": "nvme0n1p2", "path": "/dev/nvme0n1p2", "fstype": "crypto_LUKS", "size": 2, "rm": False}]},
            {"name": "sda", "path": "/dev/sda", "rm": True, "hotplug": True, "type": "disk", "model": "SanDisk", "children": [
                {"name": "sda1", "path": "/dev/sda1", "fstype": "exfat", "label": "PHOTOS", "size": 64000000000,
                 "mountpoint": "/run/media/ada/PHOTOS", "fsavail": 1000, "rm": True}]},
            {"name": "sdb", "path": "/dev/sdb", "rm": False, "hotplug": True, "type": "disk", "model": "WD Passport", "children": [
                {"name": "sdb1", "path": "/dev/sdb1", "fstype": "ntfs", "size": 1000000000000, "mountpoint": None}]}]})
        d = F.drives(lsblk, gvfs=self.tmp / "none")["drives"]
        self.assertEqual([(x["device"], x["label"], x["mount"], x["removable"]) for x in d],
                         [("/dev/sda1", "PHOTOS", "/run/media/ada/PHOTOS", True), ("/dev/sdb1", "WD Passport", "", True)])
        self.assertEqual(F.drives("not json", gvfs=self.tmp / "none")["drives"], [])

    def test_phones_and_shares_from_gvfs(self):
        g = self.tmp / "gvfs"
        (g / "mtp:host=SAMSUNG_Galaxy_S24").mkdir(parents=True)
        (g / "smb-share:server=nas.local,share=photos").mkdir()
        d = F.drives("{}", gvfs=g)["drives"]
        self.assertEqual([(x["label"], x["device"], x["fs"]) for x in d],
                         [("SAMSUNG Galaxy S24", "", "mtp"), ("photos on nas.local", "", "smb-share")])
        self.assertTrue(d[0]["mount"].endswith("mtp:host=SAMSUNG_Galaxy_S24"))

    def test_udisks_is_given_only_devices(self):
        calls = []
        def runner(cmd, *a, **k):
            calls.append(cmd)
            return 0, "Mounted /dev/sdb1 at /run/media/ada/WD.\n", ""
        self.assertEqual(F.udisks("mount", "/dev/sdb1", runner)["mount"], "/run/media/ada/WD")
        with self.assertRaises(F.FilesError):
            F.udisks("mount", "/dev/sdb1; rm -rf ~", runner)
        F.udisks("eject", "/dev/sdb1", runner)
        self.assertEqual(calls[-1][:2], ["udisksctl", "power-off"])


if __name__ == "__main__":
    unittest.main()
