"""Settings, Accounts: the root helper's password change keeps the disk's password in step, safely."""
import importlib.util
import json
import os
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("nexus_account", ROOT / "scripts/accounts/nexus_account.py")
A = importlib.util.module_from_spec(spec)
spec.loader.exec_module(A)


class FakeMachine:
    """cryptsetup and chpasswd as the helper calls them: a disk with key slots, and login passwords."""
    def __init__(self, disk_keys=("old-password-1",), encrypted=True, chpasswd_fails=False):
        self.keys = list(disk_keys)
        self.encrypted = encrypted
        self.chpasswd_fails = chpasswd_fails
        self.logins = {}
        self.commands = []

    def run(self, command, input_text=None):
        self.commands.append(command[0] + " " + (command[1] if len(command) > 1 else ""))
        if command[:2] == ["cryptsetup", "status"]:
            return (0, "  type:    LUKS2\n  device:  /dev/nvme0n1p2\n", "") if self.encrypted else (4, "", "inactive")
        if command[0] == "cryptsetup":
            key = Path(command[command.index("--key-file") + 1]).read_text()
            if command[1] == "open":
                return (0 if key in self.keys else 2), "", ""
            if command[1] == "luksAddKey":
                if key not in self.keys:
                    return 2, "", "No key available"
                self.keys.append(Path(command[-1]).read_text())
                return 0, "", ""
            if command[1] == "luksRemoveKey":
                if key not in self.keys:
                    return 2, "", "No key"
                self.keys.remove(key)
                return 0, "", ""
        if command[0] == "chpasswd":
            if self.chpasswd_fails:
                return 1, "", "chpasswd: PAM: Authentication token manipulation error"
            login, _, password = input_text.rstrip("\n").partition(":")
            self.logins[login] = password
            return 0, "", ""
        return 0, "", ""


class PasswordChange(unittest.TestCase):
    def test_the_disk_follows_the_login_password(self):
        m = FakeMachine()
        result = A.change_password("ada", "old-password-1", "new-password-2", m.run)
        self.assertEqual("changed", result["disk"])
        self.assertEqual(["new-password-2"], m.keys)               # the old password no longer opens the disk
        self.assertEqual("new-password-2", m.logins["ada"])
        # The new password is on the disk before the login one changes, the old one leaves last.
        order = [c for c in m.commands if c.split()[0] in ("chpasswd",) or "luks" in c]
        self.assertEqual(["cryptsetup luksAddKey", "chpasswd ", "cryptsetup luksRemoveKey"], order)

    def test_a_failed_login_change_leaves_the_disk_as_it_was(self):
        m = FakeMachine(chpasswd_fails=True)
        with self.assertRaisesRegex(A.AccountError, "could not be changed"):
            A.change_password("ada", "old-password-1", "new-password-2", m.run)
        self.assertEqual(["old-password-1"], m.keys)

    def test_a_disk_with_a_different_password_is_left_alone_and_said_so(self):
        m = FakeMachine(disk_keys=("disk-only-pass",))
        result = A.change_password("ada", "old-password-1", "new-password-2", m.run)
        self.assertEqual("different", result["disk"])
        self.assertEqual(["disk-only-pass"], m.keys)
        self.assertIn("enter the disk's password", result["message"])
        # Then the disk's own password brings it in step.
        self.assertEqual("changed", A.change_disk_password("disk-only-pass", "new-password-2", m.run)["disk"])
        self.assertEqual(["new-password-2"], m.keys)
        with self.assertRaisesRegex(A.AccountError, "not the disk's password"):
            A.change_disk_password("wrong-password", "another-pass", m.run)

    def test_an_unencrypted_computer_changes_only_the_login(self):
        m = FakeMachine(encrypted=False)
        self.assertEqual("none", A.change_password("ada", "old-password-1", "new-password-2", m.run)["disk"])

    def test_short_or_same_passwords_are_refused(self):
        m = FakeMachine()
        for new in ("short", "old-password-1", "has\nnewline-in"):
            with self.subTest(new=new), self.assertRaises(A.AccountError):
                A.change_password("ada", "old-password-1", new, m.run)
        self.assertEqual(["old-password-1"], m.keys)

    def test_key_files_are_private_and_removed(self):
        with A.KeyFiles("secret-value") as (path,):
            self.assertEqual(0o600, os.stat(path).st_mode & 0o777)
            self.assertEqual(0o700, os.stat(os.path.dirname(path)).st_mode & 0o777)
            folder = os.path.dirname(path)
        self.assertFalse(os.path.exists(folder))


class Accounts(unittest.TestCase):
    def test_logins_and_names_are_checked(self):
        for bad in ("Root", "root", "1abc", "a b", "../x", "x" * 40):
            with self.subTest(login=bad), self.assertRaises(A.AccountError):
                A.check_login(bad)
        self.assertEqual("bob", A.check_login("bob"))
        with self.assertRaisesRegex(A.AccountError, "one line"):
            A.add_account("bob2", "Bob\nEvil", "password-123", False, FakeMachine().run)

    def test_no_one_removes_themselves_or_the_first_account(self):
        with self.assertRaisesRegex(A.AccountError, "you are using"):
            A.remove_account("ada", False, "ada", ["ada"], FakeMachine().run)
        with self.assertRaisesRegex(A.AccountError, "first account"):
            A.remove_account("ada", False, "bob", ["ada"], FakeMachine().run)

    def test_the_helper_needs_pkexec_for_changes(self):
        if os.geteuid() == 0:
            self.skipTest("running as root")
        self.assertEqual(1, A.main(["password"]))


class TpmUnlock(unittest.TestCase):
    """The disk unlocking itself with the TPM: only safe with Secure Boot, and only with the disk's password."""
    def setUp(self):
        import tempfile
        self.dir = tempfile.mkdtemp()
        self.marker = os.path.join(self.dir, "nexus", "tpm-unlock")

    def tearDown(self):
        import shutil
        shutil.rmtree(self.dir)

    def turn(self, m, on, password="old-password-1", secure=True, tpm=True):
        return A.set_tpm_unlock(password, on, m.run, lambda: secure, lambda: tpm, self.marker)

    def test_it_binds_to_secure_boot_and_records_it(self):
        m = FakeMachine()
        enrolled = []
        def run(command, input_text=None):
            if command[0] == "systemd-cryptenroll":
                enrolled.append(command)
                self.assertTrue(Path(command[1].split("=", 1)[1]).read_text() == "old-password-1")
            return m.run(command, input_text)
        result = A.set_tpm_unlock("old-password-1", True, run, lambda: True, lambda: True, self.marker)
        self.assertTrue(result["tpm"])
        self.assertIn("--tpm2-pcrs=7", enrolled[0])
        self.assertIn("--wipe-slot=tpm2", enrolled[0])
        self.assertEqual(enrolled[0][-1], "/dev/nvme0n1p2")
        self.assertTrue(os.path.exists(self.marker))
        self.assertFalse(self.turn(m, False)["tpm"])
        self.assertFalse(os.path.exists(self.marker))

    def test_it_is_refused_without_secure_boot_a_tpm_encryption_or_the_password(self):
        with self.assertRaisesRegex(A.AccountError, "Secure Boot"):
            self.turn(FakeMachine(), True, secure=False)
        with self.assertRaisesRegex(A.AccountError, "TPM"):
            self.turn(FakeMachine(), True, tpm=False)
        with self.assertRaisesRegex(A.AccountError, "not encrypted"):
            self.turn(FakeMachine(encrypted=False), True)
        m = FakeMachine()
        with self.assertRaisesRegex(A.AccountError, "not the disk's password"):
            self.turn(m, True, password="wrong")
        self.assertFalse(any(c.startswith("systemd-cryptenroll") for c in m.commands))
        self.assertFalse(os.path.exists(self.marker))

    def test_turning_it_off_needs_no_secure_boot(self):
        self.assertFalse(self.turn(FakeMachine(), False, secure=False, tpm=False)["tpm"])

    def test_secure_boot_is_read_from_the_efi_variable(self):
        path = os.path.join(self.dir, "sb")
        with open(path, "wb") as f:
            f.write(bytes([6, 0, 0, 0, 1]))
        self.assertTrue(A.secure_boot_on(path))
        with open(path, "wb") as f:
            f.write(bytes([6, 0, 0, 0, 0]))
        self.assertFalse(A.secure_boot_on(path))
        self.assertFalse(A.secure_boot_on(path + "-missing"))


class DirectoryJoin(unittest.TestCase):
    def test_it_goes_to_nexus_directory_with_the_password_on_stdin(self):
        import tempfile
        tool = tempfile.NamedTemporaryFile(delete=False)
        tool.close()
        os.environ["NEXUS_DIRECTORY"] = tool.name
        try:
            calls = []
            def run(command, input_text=None):
                calls.append((command, input_text))
                return 0, '{"joined": true, "domain": "corp.example.com", "message": "Joined"}', ""
            result = A.directory({"action": "join", "domain": "corp.example.com", "admin": "it", "password": "pw", "extra": 1}, run)
            self.assertTrue(result["joined"])
            self.assertEqual(calls[0][0], [tool.name, "join"])
            self.assertEqual(json.loads(calls[0][1]), {"domain": "corp.example.com", "admin": "it", "password": "pw"})
            with self.assertRaises(A.AccountError):
                A.directory({"action": "rm -rf"}, run)
            with self.assertRaisesRegex(A.AccountError, "No directory"):
                A.directory({"action": "join"}, lambda c, i=None: (1, '{"error": "No directory called x"}', ""))
            os.environ["NEXUS_DIRECTORY"] = tool.name + "-missing"
            with self.assertRaisesRegex(A.AccountError, "not turned on"):
                A.directory({"action": "leave"}, run)
        finally:
            del os.environ["NEXUS_DIRECTORY"]
            os.unlink(tool.name)


if __name__ == "__main__":
    unittest.main()
