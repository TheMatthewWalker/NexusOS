"""Joining a company or school directory: names checked, the password only on stdin, SSSD told, leaving undone cleanly."""
import importlib.util
import os
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("nexus_directory", ROOT / "scripts/accounts/nexus_directory.py")
D = importlib.util.module_from_spec(spec)
spec.loader.exec_module(D)


class Fake:
    def __init__(self, join=(0, "", ""), delete=(0, "", "")):
        self.join, self.delete, self.calls = join, delete, []

    def __call__(self, command, input_text=None):
        self.calls.append((command, input_text))
        if command[:2] == ["adcli", "join"]:
            return self.join
        if command[:2] == ["adcli", "delete-computer"]:
            return self.delete
        return 0, "", ""


class Directory(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.conf = os.path.join(self.dir, "conf.d")
        self.keytab = os.path.join(self.dir, "krb5.keytab")

    def tearDown(self):
        shutil.rmtree(self.dir)

    def join(self, fake, **request):
        return D.join(dict({"domain": "Corp.Example.com", "admin": "jsmith", "password": "s3cret pass"}, **request), fake, self.conf)

    def test_joining_writes_a_private_sssd_domain_and_restarts_it(self):
        fake = Fake()
        result = self.join(fake)
        self.assertEqual(result["domain"], "corp.example.com")
        command, stdin = fake.calls[0]
        self.assertEqual(command, ["adcli", "join", "--domain", "corp.example.com", "--login-user", "jsmith", "--stdin-password"])
        self.assertEqual(stdin, "s3cret pass\n")
        self.assertNotIn("s3cret pass", " ".join(command))
        path = os.path.join(self.conf, D.SNIPPET)
        self.assertEqual(os.stat(path).st_mode & 0o777, 0o600)
        text = Path(path).read_text()
        self.assertIn("[domain/CORP.EXAMPLE.COM]", text)
        self.assertIn("enabled = true", text)
        self.assertIn("id_provider = ad", text)
        self.assertIn("cache_credentials = true", text)
        self.assertIn(["systemctl", "restart", "sssd.service"], [c for c, _ in fake.calls])
        self.assertEqual(D.joined(self.conf), "corp.example.com")
        with self.assertRaisesRegex(D.DirectoryError, "already joined"):
            self.join(Fake())

    def test_names_and_passwords_are_checked_before_anything_runs(self):
        for bad in [{"domain": "corp"}, {"domain": "-x.example.com"}, {"domain": "a b.com"}, {"domain": "x.com\n[sssd]"},
                    {"admin": "j smith"}, {"admin": "jsmith@corp.example.com"}, {"admin": "--help"},
                    {"password": ""}, {"password": "two\nlines"}, {"password": 5}]:
            fake = Fake()
            with self.assertRaises(D.DirectoryError, msg=bad):
                self.join(fake, **bad)
            self.assertEqual(fake.calls, [], bad)
        self.assertIsNone(D.joined(self.conf))

    def test_a_refused_join_says_why_and_changes_nothing(self):
        with self.assertRaisesRegex(D.DirectoryError, "No directory called corp.example.com was found"):
            self.join(Fake(join=(1, "", "adcli: Couldn't discover domain controllers for corp.example.com")))
        with self.assertRaisesRegex(D.DirectoryError, "did not accept jsmith's password"):
            self.join(Fake(join=(1, "", "adcli: Couldn't authenticate as: jsmith@CORP.EXAMPLE.COM: Preauthentication failed")))
        self.assertIsNone(D.joined(self.conf))

    def test_leaving_removes_the_record_the_domain_and_the_keytab(self):
        self.join(Fake())
        Path(self.keytab).write_text("key")
        fake = Fake()
        result = D.leave({"admin": "jsmith", "password": "s3cret pass"}, fake, self.conf, self.keytab)
        self.assertFalse(result["joined"])
        self.assertEqual(fake.calls[0][0][:2], ["adcli", "delete-computer"])
        self.assertEqual(fake.calls[0][1], "s3cret pass\n")
        self.assertIn(["systemctl", "stop", "sssd.service"], [c for c, _ in fake.calls])
        self.assertFalse(os.path.exists(self.keytab))
        self.assertIsNone(D.joined(self.conf))
        with self.assertRaisesRegex(D.DirectoryError, "not joined"):
            D.leave({}, Fake(), self.conf, self.keytab)

    def test_leaving_without_the_directory_says_to_ask_it(self):
        self.join(Fake())
        with self.assertRaisesRegex(D.DirectoryError, "did not remove"):
            D.leave({"admin": "jsmith", "password": "x"}, Fake(delete=(1, "", "adcli: No such computer")), self.conf, self.keytab)
        self.assertEqual(D.joined(self.conf), "corp.example.com")
        result = D.leave({}, Fake(), self.conf, self.keytab)
        self.assertIn("Ask your IT department", result["message"])


if __name__ == "__main__":
    unittest.main()
