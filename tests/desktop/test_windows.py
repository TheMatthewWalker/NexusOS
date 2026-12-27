"""nexus-windows: Windows found on the same disk (start-up menu) or another (firmware), and started once."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/desktop/nexus-windows.sh"
GUID = "7f1c0f5a-1111-2222-3333-444455556666"
# efibootmgr -v, version 18 (and 17's File(...) form).
FIRMWARE = f"""BootCurrent: 0002
Timeout: 1 seconds
BootOrder: 0002,0000,0001
Boot0000* Windows Boot Manager	HD(1,GPT,99999999-1111-2222-3333-444455556666,0x800,0x32000)/\\EFI\\Microsoft\\Boot\\bootmgfw.efi57494e444f5753
Boot000A* Windows Boot Manager	HD(1,GPT,{GUID.upper()},0x800,0x32000)/File(\\EFI\\Microsoft\\Boot\\bootmgfw.efi)WINDOWS
Boot0002* Linux Boot Manager	HD(1,GPT,{GUID},0x800,0x32000)/\\EFI\\systemd\\systemd-bootx64.efi
"""


class Windows(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.dir = Path(self.tmp.name)
        (self.dir / "disks").mkdir()
        (self.dir / "bin").mkdir()
        (self.dir / "menu").write_text("nixos-generation-12.conf\nauto-reboot-to-firmware-setup\n")
        (self.dir / "firmware").write_text(FIRMWARE)
        self.stub("systemctl", 'case "$2" in --boot-loader-entry=help) cat "$T/menu" ;; *) echo "systemctl $*" >> "$T/ran" ;; esac')
        self.stub("efibootmgr", 'if [ "$1" = -v ]; then cat "$T/firmware"; else echo "efibootmgr $*" >> "$T/ran"; fi')
        self.stub("notify-send", 'echo "notify $*" >> "$T/ran"')

    def stub(self, name, body):
        path = self.dir / "bin" / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def run_it(self, *args):
        return subprocess.run(["bash", "-euo", "pipefail", str(SCRIPT), *args], capture_output=True, text=True, env={
            **os.environ, "PATH": f"{self.dir}/bin:{os.environ['PATH']}", "T": str(self.dir), "HOME": str(self.dir),
            "XDG_DATA_HOME": str(self.dir / "data"), "NEXUS_PARTUUIDS": str(self.dir / "disks")})

    def ran(self):
        path = self.dir / "ran"
        return path.read_text() if path.exists() else ""

    def test_the_start_up_menu_comes_first(self):
        (self.dir / "menu").write_text("nixos-generation-12.conf\nauto-windows\n")
        (self.dir / "disks" / GUID).touch()
        self.assertEqual(self.run_it("found").stdout, "menu auto-windows\n")
        self.assertEqual(self.run_it("now").returncode, 0)
        self.assertEqual(self.ran(), "systemctl reboot --boot-loader-entry=auto-windows\n")

    def test_windows_on_another_disk_is_the_firmwares_entry_whose_disk_is_here(self):
        (self.dir / "disks" / GUID).touch()
        self.assertEqual(self.run_it("found").stdout, "firmware 000A\n")
        self.assertEqual(self.run_it("once").returncode, 0)
        self.assertEqual(self.ran(), "efibootmgr --quiet --bootnext 000A\n")

    def test_an_entry_for_a_disk_that_is_gone_is_not_windows(self):
        self.assertEqual(self.run_it("found").returncode, 1)
        r = self.run_it("once")
        self.assertEqual(r.returncode, 1)
        self.assertIn("not found", r.stderr)
        self.assertEqual(self.run_it("now").returncode, 1)
        self.assertIn("Windows was not found", self.ran())
        self.assertNotIn("reboot", self.ran())

    def test_the_app_is_there_only_with_windows(self):
        app = self.dir / "data/applications/nexus-windows.desktop"
        (self.dir / "disks" / GUID).touch()
        self.assertEqual(self.run_it("entry").returncode, 0)
        self.assertIn("Exec=nexus-windows\n", app.read_text())
        (self.dir / "disks" / GUID).unlink()
        self.assertEqual(self.run_it("entry").returncode, 0)
        self.assertFalse(app.exists())


if __name__ == "__main__":
    unittest.main()
