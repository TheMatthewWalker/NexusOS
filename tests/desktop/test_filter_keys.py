"""Slow keys and bounce keys: the filter's decisions, with times in seconds."""
import importlib.util
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("nexus_filter_keys", ROOT / "scripts/desktop/nexus_filter_keys.py")
F = importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)
A, B, SHIFT = 30, 48, 42


class SlowKeys(unittest.TestCase):
    def test_a_key_counts_once_held_long_enough(self):
        f = F.Filter(slow_ms=500)
        self.assertEqual(f.feed(A, F.DOWN, 0.0), [])
        self.assertEqual(f.next_due(), 0.5)
        self.assertEqual(f.poll(0.3), [])
        self.assertEqual(f.feed(A, F.REPEAT, 0.4), [])           # no repeats before it counts
        self.assertEqual(f.poll(0.5), [(A, F.DOWN)])
        self.assertEqual(f.feed(A, F.REPEAT, 0.6), [(A, F.REPEAT)])
        self.assertEqual(f.feed(A, F.UP, 0.7), [(A, F.UP)])
        self.assertIsNone(f.next_due())

    def test_a_brush_against_a_key_types_nothing(self):
        f = F.Filter(slow_ms=500)
        f.feed(A, F.DOWN, 0.0)
        self.assertEqual(f.feed(A, F.UP, 0.1), [])
        self.assertEqual(f.poll(1.0), [])

    def test_shift_held_then_a_letter(self):
        f = F.Filter(slow_ms=300)
        f.feed(SHIFT, F.DOWN, 0.0)
        self.assertEqual(f.poll(0.3), [(SHIFT, F.DOWN)])
        f.feed(A, F.DOWN, 0.4)
        self.assertEqual(f.poll(0.7), [(A, F.DOWN)])
        self.assertEqual(f.feed(A, F.UP, 0.8) + f.feed(SHIFT, F.UP, 0.9), [(A, F.UP), (SHIFT, F.UP)])


class BounceKeys(unittest.TestCase):
    def test_the_same_key_again_too_soon_is_ignored_with_its_release(self):
        f = F.Filter(bounce_ms=500)
        self.assertEqual(f.feed(A, F.DOWN, 0.0) + f.feed(A, F.UP, 0.05), [(A, F.DOWN), (A, F.UP)])
        self.assertEqual(f.feed(A, F.DOWN, 0.2), [])
        self.assertEqual(f.feed(A, F.UP, 0.25), [])
        self.assertEqual(f.feed(A, F.DOWN, 0.9), [(A, F.DOWN)])  # 0.65 s after the last release that counted

    def test_other_keys_in_between_are_not_held_back(self):
        f = F.Filter(bounce_ms=500)
        f.feed(A, F.DOWN, 0.0); f.feed(A, F.UP, 0.05)
        self.assertEqual(f.feed(B, F.DOWN, 0.1), [(B, F.DOWN)])
        f.feed(B, F.UP, 0.15)
        self.assertEqual(f.feed(A, F.DOWN, 0.2), [(A, F.DOWN)])  # not the key let go last

    def test_both_together(self):
        f = F.Filter(slow_ms=200, bounce_ms=500)
        f.feed(A, F.DOWN, 0.0)
        self.assertEqual(f.poll(0.2), [(A, F.DOWN)])
        self.assertEqual(f.feed(A, F.UP, 0.3), [(A, F.UP)])
        self.assertEqual(f.feed(A, F.DOWN, 0.4), [])
        self.assertEqual(f.poll(1.0), [])
        self.assertEqual(f.feed(A, F.UP, 1.0), [])

    def test_off_passes_everything(self):
        f = F.Filter()
        events = [(A, F.DOWN), (A, F.REPEAT), (A, F.UP), (A, F.DOWN), (A, F.UP)]
        self.assertEqual([e for i, (c, v) in enumerate(events) for e in f.feed(c, v, i * 0.01)], events)
        self.assertEqual(F.main([]), 0)


if __name__ == "__main__":
    unittest.main()
