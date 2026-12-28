"""Reinstalling over an earlier NexusOS (--keep-files): what stays, what is put aside, what goes, and what is refused."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT_PATH = ROOT / "nix/installer/nexus-install.sh"
SCRIPT = SCRIPT_PATH.read_text()
KEEP = SCRIPT[SCRIPT.index("# --- Keeping files"):SCRIPT.index("# --- end of keeping files")]


class KeepFiles(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name) / "root"
        for path, text in {
            "home/ada/Documents/letter.txt": "dear", "home/bob/x": "b", "projects/plan": "mine", "srv/site": "s",
            "nix/store/pkg/bin": "old", "boot/kernel": "old", "usr/bin/env": "old", "tmp/t": "t", "var/cache/c": "c",
            "etc/passwd": "ada:x:1000:\nbob:x:1001:", "etc/shadow": "ada:!", "etc/hostname": "old",
            "etc/NetworkManager/system-connections/Home.nmconnection": "psk", "etc/nixos/local.nix": '{\n  nexusos.user = "ada";\n}\n',
            "var/lib/nixos/uid-map": "{}", "var/lib/private/ollama/models/m": "model", "var/lib/flatpak/app": "app",
            "var/lib/nexus/screen-time/limits/bob.json": "{}", "var/lib/nexus/hibernate.swap": "swap",
            "var/lib/broken-service/state": "broken", "var/log/journal": "log",
        }.items():
            self.write(path, text)
        (self.root / "var/lib/ollama").symlink_to("private/ollama")

    def write(self, path, text):
        (self.root / path).parent.mkdir(parents=True, exist_ok=True)
        (self.root / path).write_text(text)

    def run_it(self, command, room=100 << 30):
        script = ("set -euo pipefail\npartition=/dev/x4\ngb() { echo \"$(($1 / 1073741824)) GB\"; }\n"
                  "fail() { echo \"$*\" >&2; exit 1; }\n" + KEEP + f"df() {{ echo Avail; echo {room}; }}\n" + command)
        return subprocess.run(["bash", "-c", script, "bash", str(self.root)], capture_output=True, text=True)

    def files(self):
        return {str(p.relative_to(self.root)): p.read_text() for p in self.root.rglob("*") if p.is_file()}

    def test_files_accounts_and_networks_stay_and_the_system_goes(self):
        r = self.run_it('keep_check "$1" ada; keep_files "$1"')
        self.assertEqual(r.returncode, 0, r.stderr)
        now = self.files()
        for kept in ("home/ada/Documents/letter.txt", "home/bob/x", "projects/plan", "srv/site", "etc/passwd", "etc/shadow",
                     "etc/NetworkManager/system-connections/Home.nmconnection", "var/lib/nixos/uid-map", "var/lib/private/ollama/models/m",
                     "var/lib/flatpak/app", "var/lib/nexus/screen-time/limits/bob.json", "var/log/journal"):
            self.assertIn(kept, now)
        for gone in ("nix", "boot", "usr", "tmp", "var/cache", "etc/hostname", "etc/nixos", "var/lib/broken-service", "var/lib/nexus/hibernate.swap"):
            self.assertFalse((self.root / gone).exists(), gone)
        self.assertEqual(os.readlink(self.root / "var/lib/ollama"), "private/ollama")
        # The rest is put aside, for the administrator only.
        self.assertIn("var/old-nexusos/etc/nixos/local.nix", now)
        self.assertIn("var/old-nexusos/lib/broken-service/state", now)
        self.assertEqual((self.root / "var/old-nexusos").stat().st_mode & 0o777, 0o700)

    def test_it_can_be_done_again_after_stopping_anywhere(self):
        self.assertEqual(self.run_it('keep_files "$1"').returncode, 0)
        whole = self.files()
        # The failed attempt had started to write a new system.
        self.write("nix/store/new", "n")
        self.write("etc/nixos/local.nix", "{ }")
        self.write("etc/passwd", "root:x:0:")
        r = self.run_it('keep_check "$1" ada; keep_files "$1"')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.files(), whole)
        # Stopped half-way through the moves.
        (self.root / "var/lib/flatpak").rename(self.root / "var/old-nexusos/lib/flatpak")
        self.assertEqual(self.run_it('keep_files "$1"').returncode, 0)
        self.assertEqual(self.files(), whole)

    def test_a_later_reinstall_puts_that_system_aside_instead(self):
        self.run_it('keep_files "$1"')
        (self.root / ".nexus-reinstall").unlink()
        self.write("etc/nixos/local.nix", "second")
        self.assertEqual(self.run_it('keep_files "$1"').returncode, 0)
        self.assertEqual((self.root / "var/old-nexusos/etc/nixos/local.nix").read_text(), "second")

    def test_what_cannot_be_kept_is_refused_with_nothing_changed(self):
        before = self.files()
        for user, room, words in (("bob", 100 << 30, "installed for the login name ada"), ("ada", 1 << 30, "too little space")):
            r = self.run_it(f'keep_check "$1" {user}', room)
            self.assertNotEqual(r.returncode, 0)
            self.assertIn(words, r.stderr)
        (self.root / "etc/nixos/local.nix").unlink()
        self.assertIn("there are: ada bob", self.run_it('keep_check "$1" carol').stderr)
        del before["etc/nixos/local.nix"]
        self.assertEqual(self.files(), before)

    def test_the_flag_needs_a_partition(self):
        r = subprocess.run(["bash", str(SCRIPT_PATH), "--keep-files", "--disk", "/dev/x"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)
        self.assertIn("--keep-files needs --partition", r.stderr)


if __name__ == "__main__":
    unittest.main()
