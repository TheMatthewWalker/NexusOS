"""Super+arrows (nexus-snap): half the screen, on a turned and scaled one too."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/desktop/nexus-snap.sh"


@unittest.skipUnless(shutil.which("jq") and shutil.which("awk"), "jq and awk not installed")
class Snap(unittest.TestCase):
    def snap(self, direction, **monitor):
        monitor = {"id": 0, "x": 0, "y": 0, "width": 2560, "height": 1440, "scale": 1, "transform": 0, "reserved": [0, 40, 0, 0], **monitor}
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "win").write_text(json.dumps({"address": "0x1", "floating": True, "fullscreen": 0, "monitor": 0}))
            Path(tmp, "mon").write_text(json.dumps([monitor]))
            stub = Path(tmp, "hyprctl")
            stub.write_text(f'#!/bin/sh\ncase "$*" in "-j activewindow") cat {tmp}/win ;; "-j monitors") cat {tmp}/mon ;; *) echo "$*" ;; esac\n')
            stub.chmod(0o755)
            r = subprocess.run(["bash", str(SCRIPT), direction], capture_output=True, text=True, env={**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}"})
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def test_right_half(self):
        out = self.snap("right")
        self.assertIn("resizewindowpixel exact 1280 1400,address:0x1", out)
        self.assertIn("movewindowpixel exact 1280 40,address:0x1", out)

    def test_a_portrait_screen_is_as_wide_as_it_stands(self):
        # Hyprland gives the panel's own width and height, and the turn beside them.
        for turn in (1, 3, 5, 7):
            self.assertIn("resizewindowpixel exact 720 2520,address:0x1", self.snap("left", transform=turn))
        self.assertIn("resizewindowpixel exact 360 1240,address:0x1", self.snap("left", transform=1, scale=2))
        self.assertIn("resizewindowpixel exact 1280 1400,address:0x1", self.snap("left", transform=2))     # upside down: still wide


if __name__ == "__main__":
    unittest.main()
