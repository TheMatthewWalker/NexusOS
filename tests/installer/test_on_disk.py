"""nexus-install's partitioning on a real (loop) disk, laid out as Windows does it.

The other tests check the plans against recordings; these run the script's own
planning and partitioning on a 64 GB sparse image with a real partition table,
and look at the result: what was added, and that nothing else changed. They
need root, a free loop device, and the installer's tools, so CI runs them with
sudo (installer.yml); anywhere else they are skipped.
"""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = (ROOT / "nix/installer/nexus-install.sh").read_text()
MiB = 1048576
SECTORS = MiB // 512
XBOOTLDR = "BC13C2FF-59E6-4262-A352-B275FD6F7172"
LINUX = "0FC63DAF-8483-4772-8E79-3D69D8477DE4"
TOOLS = ("losetup", "sfdisk", "partx", "parted", "mkfs.fat", "mkfs.ext4", "wipefs", "blkid", "lsblk", "jq")


def part(start, end):
    a = SCRIPT.index(start)
    return SCRIPT[a:SCRIPT.index(end, a)]


PLAN = part("# --- Alongside planning", "# --- end of alongside planning")
PROGRESS = part("# --- Progress", "# --- end of progress")
PARTITIONING = part('step prepare "Preparing $disk"', "# --- end of partitioning")

LSBLK = r"""
lsblk() {
  local types
  types="$(for p in "$disk"p*; do printf '%s\t%s\n' "$p" "$(blkid -p -o value -s TYPE "$p" || true)"; done | jq -Rn '[inputs | split("\t") | {(.[0]): .[1]}] | add')"
  command lsblk "$@" | jq --argjson t "$types" '(.. | objects | select(has("fstype"))) |= (.fstype = ($t[.path] // null))'
}
"""


def usable():
    if os.environ.get("NEXUS_DISK_TESTS"):      # CI: failing is better than a skip nobody sees
        return True
    if os.geteuid() != 0 or not all(shutil.which(t) for t in TOOLS):
        return False
    return subprocess.run(["losetup", "-f"], capture_output=True).returncode == 0


@unittest.skipUnless(usable(), "needs root, a loop device and the installer's tools")
class OnDisk(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="nexus-disk-"))
        image = self.tmp / "disk.img"
        with open(image, "wb") as f:
            f.truncate(96 << 30)
        self.disk = self.run_ok("losetup", "-fP", "--show", str(image)).strip()

    def tearDown(self):
        subprocess.run(["umount", str(self.tmp / "mnt")], capture_output=True)
        subprocess.run(["losetup", "-d", self.disk], capture_output=True)
        shutil.rmtree(self.tmp)

    def run_ok(self, *command, stdin=None):
        r = subprocess.run(command, input=stdin, capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def windows(self, *sizes_mib, esp_mib=100):
        """A Windows disk: EFI partition, Microsoft reserved, then partitions of the given sizes, the rest free."""
        rows = [f"size={esp_mib}MiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=\"EFI system partition\"",
                "size=16MiB, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name=\"Microsoft reserved partition\""]
        rows += [f"size={s}MiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name=\"Basic data partition\"" for s in sizes_mib]
        self.run_ok("sfdisk", self.disk, stdin="label: gpt\n" + "\n".join(rows) + "\n")
        self.run_ok("partx", "-u", self.disk)
        self.run_ok("mkfs.fat", "-F", "32", self.disk + "p1")
        for i in range(len(sizes_mib)):
            self.run_ok("mkfs.ext4", "-q", "-F", "-L", f"data{i}", f"{self.disk}p{i + 3}")

    def table(self):
        return json.loads(self.run_ok("sfdisk", "-J", self.disk))["partitiontable"]["partitions"]

    def install(self, free_mib, alongside=False, partition="", then="", keep=False):
        """Plan and partition, as nexus-install does; free_mib is the EFI partition's free space."""
        plan = 'plan_alongside "$disk"\n[ "$plan_ok" -eq 1 ] || fail "$plan_reason"\n' if alongside else (
            'plan="$(plan_partitions "$disk")"\n'
            '[ "$(jq -r --arg p "$partition" \'.partitions[] | select(.path == $p) | .possible\' <<<"$plan")" = true ] || fail "refused: $plan"\n'
            'part_esp="$(jq -r .esp <<<"$plan")"\n'
            'plan_boot "$(sfdisk -J "$disk" | jq -r \'.partitiontable.partitions[] | [.node, (.type | ascii_downcase), (.name // "")] | @tsv\')"'
            ' "$part_esp" "$(esp_free_bytes "$part_esp")"\n')
        script = (f'set -euo pipefail\ndisk={self.disk} partition="{partition}" keep={int(keep)} keep_started=0 encrypt=0 user=ada password=x part_ours=0 alongside={int(alongside)} json=0 reported=0 log="" last_cmd=""\n'
                  'emit() { :; }\nlog_tail() { echo "[]"; }\nfail() { echo "$*" >&2; exit 1; }\n' + PROGRESS + PLAN +
                  f"esp_free_bytes() {{ echo $(({free_mib} * 1048576)); }}\n"
                  # No udev in a test container (lsblk asks it for file systems, so blkid answers
                  # instead), and /mnt is the test machine's own.
                  + LSBLK + "udevadm() { :; }\numount() { :; }\ncryptsetup() { :; }\n" + plan + PARTITIONING.replace("/mnt", str(self.tmp / "mnt")) +
                  'echo "root=$root_part boot=$boot_part own=$own_boot_part"\n' + then)
        return subprocess.run(["bash", "-c", script], capture_output=True, text=True, timeout=120)

    def test_reinstalling_keeps_the_files_and_formats_nothing(self):
        self.windows(1024, 40960)
        self.assertEqual(self.install(70, partition=self.disk + "p4").returncode, 0)
        root, mnt = self.disk + "p4", self.tmp / "mnt"
        mnt.mkdir()
        self.run_ok("mkfs.ext4", "-q", "-F", "-L", "nexusos", root)
        self.run_ok("mount", root, str(mnt))
        self.addCleanup(subprocess.run, ["umount", str(mnt)], capture_output=True)
        for path, text in (("home/ada/letter", "dear"), ("nix/store/old", "x"), ("etc/passwd", "ada:x:1000:"), ("var/lib/nixos/uid-map", "{}")):
            (mnt / path).parent.mkdir(parents=True, exist_ok=True)
            (mnt / path).write_text(text)
        self.run_ok("umount", str(mnt))
        before, uuid = self.table(), self.run_ok("blkid", "-p", "-o", "value", "-s", "UUID", root)
        r = self.install(70, partition=root, keep=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.table(), before)
        self.assertEqual(self.run_ok("blkid", "-p", "-o", "value", "-s", "UUID", root), uuid)     # the same file system
        self.assertEqual((mnt / "home/ada/letter").read_text(), "dear")
        self.assertEqual((mnt / "etc/passwd").read_text(), "ada:x:1000:")
        self.assertFalse((mnt / "nix").exists())
        self.assertIn(f"own={self.disk}p5", r.stdout)

    def label(self, node):
        return self.run_ok("blkid", "-p", "-o", "value", "-s", "LABEL", node).strip()

    def test_replacing_a_partition_beside_a_small_efi_partition_adds_a_start_up_partition(self):
        self.windows(1024, 40960, 2048)
        before = self.table()
        r = self.install(70, partition=self.disk + "p4")
        self.assertEqual(r.returncode, 0, r.stderr)
        after = self.table()
        by = {p["node"]: p for p in after}
        for p in (before[0], before[1], before[2], before[4]):
            self.assertEqual(by[p["node"]], p)                       # everything else: exactly as it was
        root, boot = by[self.disk + "p4"], by[self.disk + "p6"]
        self.assertEqual((root["type"], root["name"], root["start"]), (LINUX, "nexusos", before[3]["start"]))
        self.assertEqual((boot["type"], boot["name"], boot["size"]), (XBOOTLDR, "nexusos-boot", 1024 * SECTORS))
        self.assertEqual(root["start"] + root["size"], boot["start"])    # the two fill the old partition
        self.assertEqual(root["size"] + boot["size"], before[3]["size"])
        # The kernel agrees about the new size, and the neighbours' files are there.
        self.assertEqual(int(self.run_ok("blockdev", "--getsize64", root["node"])), root["size"] * 512)
        self.assertEqual((self.label(self.disk + "p3"), self.label(self.disk + "p5")), ("data0", "data2"))
        self.assertEqual(self.label(boot["node"]), "NEXUSOSBOOT")
        self.assertIn(f"boot={self.disk}p1 own={boot['node']}", r.stdout)

    def test_a_failed_replacement_gives_the_partition_its_size_back(self):
        self.windows(1024, 40960, 2048)
        before = self.table()
        r = self.install(70, partition=self.disk + "p4", then="false\n")
        self.assertNotEqual(r.returncode, 0)
        after = self.table()
        self.assertEqual([(p["node"], p["start"], p["size"]) for p in after], [(p["node"], p["start"], p["size"]) for p in before])
        # So trying again works, and ends the same way as a first attempt.
        r = self.install(70, partition=self.disk + "p4")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(len(self.table()), 6)

    def test_with_room_on_the_efi_partition_replacing_changes_only_that_partition(self):
        self.windows(1024, 40960, esp_mib=512)
        before = self.table()
        r = self.install(450, partition=self.disk + "p4")
        self.assertEqual(r.returncode, 0, r.stderr)
        after = self.table()
        self.assertEqual(after[:3], before[:3])
        self.assertEqual((after[3]["start"], after[3]["size"], after[3]["name"]), (before[3]["start"], before[3]["size"], "nexusos"))
        self.assertEqual(len(after), 4)

    def test_alongside_a_small_efi_partition_and_undone_when_it_fails(self):
        self.windows(40960)
        before = self.table()
        r = self.install(70, alongside=True, then="false\n")
        self.assertNotEqual(r.returncode, 0)
        self.assertEqual(self.table(), before)
        r = self.install(70, alongside=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        after = self.table()
        self.assertEqual(after[:3], before)
        self.assertEqual([(p["name"], p["type"]) for p in after[3:]], [("nexusos", LINUX), ("nexusos-boot", XBOOTLDR)])
        self.assertEqual(after[4]["size"], 1024 * SECTORS)
        self.assertEqual(after[3]["start"] + after[3]["size"], after[4]["start"])
        self.assertEqual(self.label(self.disk + "p3"), "data0")

    def test_installing_again_uses_the_same_start_up_partition(self):
        self.windows(1024, 40960)
        self.assertEqual(self.install(70, partition=self.disk + "p4").returncode, 0)
        first = self.table()
        r = self.install(70, partition=self.disk + "p4")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.table(), first)
        self.assertIn(f"own={self.disk}p5", r.stdout)


if __name__ == "__main__":
    unittest.main()
