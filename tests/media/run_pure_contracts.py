#!/usr/bin/env python3
"""Run unittest contracts without executing standalone native witness programs.

Native scripts below own a QGuiApplication, positional private runtime/PNG
fixtures, or a compiled QTest plugin at module import. They must be launched
explicitly, never imported with unittest's argv. Tests with regular unittest
classes (including intentional conditional native skips) remain discovered.
"""
from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
STANDALONE = {
    "test_elevation_shadow_qt.py": "native-media-pointer-pixels",
    "test_optical_take_lease_native.py": "run_optical_take_lease_private.sh",
    "test_px3_antenna_mating_pixels.py": "run_px3_antenna_pointer_private.sh",
    "test_px7_globe_pointer.py": "px7-orb-retained-pose.yml",
    "test_px7_shift_stop_native.py": "px7-shift-stop.yml",
    "test_shelf_audio_owner_native.py": "run_shelf_audio_owner_private.sh",
    "test_sidecar_grip_qt.py": "native-media-pointer-pixels",
}

def main():
    files = sorted(HERE.glob("test_*.py"))
    assert set(STANDALONE) <= {p.name for p in files}, "native fixture inventory changed"
    sys.path.insert(0, str(HERE))
    loader = unittest.TestLoader()
    suite = unittest.TestSuite()
    for path in files:
        if path.name in STANDALONE:
            print(f"EXPLICIT NATIVE FIXTURE {path.name} // {STANDALONE[path.name]}", flush=True)
        else:
            suite.addTests(loader.discover(str(HERE), pattern=path.name, top_level_dir=str(HERE)))
    return 0 if unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful() else 1

if __name__ == "__main__":
    sys.exit(main())
