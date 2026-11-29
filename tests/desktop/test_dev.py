"""nexus-dev db: development databases in containers only this computer can reach."""
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/desktop/nexus-dev.sh"


class DevDatabases(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        (self.tmp / "bin").mkdir()
        self.log = self.tmp / "log"
        fake = self.tmp / "bin/podman"
        fake.write_text(f"""#!/bin/sh
echo "$*" >> {self.log}
if [ "$1 $2" = "container exists" ]; then [ -e {self.tmp}/exists ]; exit $?; fi
exit 0
""")
        fake.chmod(0o755)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def dev(self, *args):
        env = dict(os.environ, PATH=f"{self.tmp / 'bin'}:{os.environ['PATH']}")
        return subprocess.run(["sh", str(SCRIPT), *args], capture_output=True, text=True, env=env)

    def test_a_database_listens_on_this_computer_only_and_keeps_its_data(self):
        r = self.dev("db", "postgres")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("postgresql://postgres:dev@127.0.0.1:5432/postgres", r.stdout)
        run = [l for l in self.log.read_text().splitlines() if l.startswith("run ")][0]
        self.assertIn("-p 127.0.0.1:5432:5432", run)
        self.assertIn("-v nexus-postgres:/var/lib/postgresql/data", run)
        self.assertNotIn("0.0.0.0", run)
        (self.tmp / "exists").touch()
        self.log.unlink()
        self.assertEqual(self.dev("db", "redis").returncode, 0)
        self.assertIn("start nexus-redis", self.log.read_text())
        self.assertIn("stop nexus-redis", (self.dev("db", "redis", "stop"), self.log.read_text())[1])

    def test_only_known_databases(self):
        for bad in [("db",), ("db", "oracle"), ("db", "postgres", "drop"), ("frobnicate",)]:
            self.assertEqual(self.dev(*bad).returncode, 2, bad)



class DevInit(unittest.TestCase):
    """nexus-dev init with no language: the project's files say which tools it needs."""
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        (self.tmp / "bin").mkdir()
        for tool in ("direnv", "git"):
            fake = self.tmp / "bin" / tool
            fake.write_text("#!/bin/sh\nexit 1\n")
            fake.chmod(0o755)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def init(self, *args, cwd=None):
        env = dict(os.environ, PATH=f"{self.tmp / 'bin'}:{os.environ['PATH']}")
        return subprocess.run(["sh", str(SCRIPT), "init", *args], capture_output=True, text=True, env=env, cwd=cwd)

    def project(self, *files):
        folder = self.tmp / "project"
        folder.mkdir()
        for f in files:
            (folder / f).write_text("")
        return folder

    def test_a_node_and_python_project_gets_both(self):
        folder = self.project("package.json", "requirements.txt")
        done = self.init(str(folder))
        self.assertEqual(done.returncode, 0, done.stderr)
        flake = (folder / "flake.nix").read_text()
        self.assertIn("pkgs.nodejs_22", flake)
        self.assertIn("pkgs.python3 ", flake)
        self.assertIn(". .venv/bin/activate", flake)
        self.assertIn("A python, node project", flake)
        self.assertEqual((folder / ".envrc").read_text().strip(), "use flake")

    def test_each_kind_of_project_is_recognised(self):
        cases = {"Cargo.toml": "pkgs.cargo", "go.mod": "pkgs.go ", "pom.xml": "pkgs.jdk21", "app.csproj": "pkgs.dotnet-sdk_8",
                 "CMakeLists.txt": "pkgs.cmake", "main.c": "pkgs.gcc", "main.tf": "pkgs.opentofu"}
        for name, package in cases.items():
            with self.subTest(name=name):
                folder = self.project(name)
                done = self.init("auto", str(folder))
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertIn(package, (folder / "flake.nix").read_text())
                shutil.rmtree(folder)

    def test_the_current_folder_and_a_named_language_still_work(self):
        folder = self.project("go.mod")
        self.assertEqual(self.init(cwd=folder).returncode, 0)
        self.assertIn("pkgs.gopls", (folder / "flake.nix").read_text())
        other = self.tmp / "named"
        self.assertEqual(self.init("rust", str(other)).returncode, 0)
        self.assertIn("pkgs.rust-analyzer", (other / "flake.nix").read_text())

    def test_machine_learning_gets_pytorch_and_jupyter(self):
        folder = self.project("analysis.ipynb", "requirements.txt")
        (folder / "requirements.txt").write_text("torch>=2\nnumpy\n")
        done = self.init(str(folder))
        self.assertEqual(done.returncode, 0, done.stderr)
        flake = (folder / "flake.nix").read_text()
        self.assertIn("(pkgs.python3.withPackages (ps: with ps; [ torch numpy pandas scikit-learn matplotlib jupyterlab ipykernel ]))", flake)
        self.assertNotIn("pkgs.python3Packages.pip", flake)          # ml stands in for plain python
        self.assertIn("export LD_LIBRARY_PATH=/run/opengl-driver/lib:$LD_LIBRARY_PATH", flake)
        self.assertNotIn("${", flake)                                  # nothing Nix would read as its own
        self.assertIn("A ml project", flake)

    def test_nothing_to_go_on_says_how_to_choose(self):
        folder = self.project("notes.txt")
        done = self.init(str(folder))
        self.assertEqual(done.returncode, 2)
        self.assertIn("Say which: nexus-dev init python", done.stderr)
        self.assertFalse((folder / "flake.nix").exists())
        self.assertEqual(self.init("cobol", str(folder)).returncode, 2)


if __name__ == "__main__":
    unittest.main()
