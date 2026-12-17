#!/usr/bin/env python3
"""Cursor package contracts, including real rasterization and Xcursor compilation."""
import importlib.util
import shutil
import struct
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("soul_theme", ROOT / "services/input/SoulCursorTheme.py")
theme = importlib.util.module_from_spec(spec)
spec.loader.exec_module(theme)


class CursorPackageTests(unittest.TestCase):
    def test_all_exact_atlas_poses_and_fixed_hotspot(self):
        root = ET.parse(theme.ATLAS).getroot()
        defs = root.find(theme.TAG("defs"))
        poses = {item.get("id"): item.get("d") for item in defs
                 if item.get("id", "").startswith("pose")}
        self.assertEqual(len(poses), 78)
        self.assertEqual(len(set(poses.values())), 78)
        for index in range(78):
            svg = ET.fromstring(theme.frame_svg(root, index))
            paths = svg.findall(".//" + theme.TAG("path"))
            contours = [p for p in paths if p.get("class") == "flameContour"]
            self.assertEqual(len(contours), 9)
            self.assertTrue(all(p.get("d") == poses[f"pose{index}"] for p in contours))
            self.assertEqual(svg.get("viewBox"), "-12 -34 88 112")
            self.assertFalse(svg.findall(".//" + theme.TAG("use")))
        for size in theme.SIZES:
            for scale in (1, 2, 3):
                w, h, x, y = theme.geometry(size * scale)
                self.assertTrue(0 <= x < w and 0 <= y < h)
                self.assertLessEqual(abs(x - w / 2), 0.5)
                self.assertLessEqual(abs(y - h * 77 / 112), 0.5)

    def test_canvas_padding_preserves_every_pixel_and_hotspot(self):
        nominal, width, height, xhot, yhot, delay = (48, 38, 48, 19, 33, 33)
        pixels = b"".join(bytes((row, col, 20, 80))
                          for row in range(height) for col in range(width))
        pack = lambda *words: struct.pack("<" + "I" * len(words), *words)
        raw = (pack(0x72756358, 16, 0x10000, 1)
               + pack(0xfffd0002, nominal, 28)
               + pack(36, 0xfffd0002, nominal, 1, width, height, xhot, yhot, delay)
               + pixels)
        padded = theme.pad_cursor_canvas(raw, [(nominal, width, height, xhot, yhot, delay)])
        self.assertEqual(struct.unpack_from("<9I", padded, 28),
                         (36, 0xfffd0002, nominal, 1, nominal, height, xhot, yhot, delay))
        for row in range(height):
            start = 64 + row * nominal * 4
            self.assertEqual(padded[start:start + width * 4], pixels[row * width * 4:(row + 1) * width * 4])
            self.assertEqual(padded[start + width * 4:start + nominal * 4], bytes((nominal - width) * 4))
        with self.assertRaisesRegex(ValueError, "SHORT_XCURSOR_PIXELS"):
            theme.pad_cursor_canvas(raw[:-1], [(nominal, width, height, xhot, yhot, delay)])

    def test_does_not_replace_existing_directory(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source, target = root / "source", root / "target"
            source.mkdir()
            target.mkdir()
            with self.assertRaises(OSError):
                theme.publish_new_directory(source, target)
            self.assertTrue(source.is_dir())
            self.assertTrue(target.is_dir())

    def test_real_static_and_animated_theme(self):
        self.assertTrue(shutil.which("rsvg-convert"), "native rasterizer missing")
        self.assertTrue(shutil.which("xcursorgen"), "native compiler missing")
        with tempfile.TemporaryDirectory() as temp:
            for animated in (False, True):
                output = Path(temp) / ("animated" if animated else "static")
                result = theme.build(output, "Adwaita", 24, animated)
                self.assertEqual(result["frames"], 234 if animated else 3)
                self.assertIn("Inherits=Adwaita", (output / "index.theme").read_text())
                self.assertTrue((output / "cursors/left_ptr").is_file())
                for alias in ("default", "arrow", "top_left_arrow", "left-arrow"):
                    self.assertEqual((output / "cursors" / alias).readlink(), Path("left_ptr"))
                with self.assertRaises(ValueError):
                    theme.build(output, "Adwaita", 24, animated)
            self.assertGreater((Path(temp) / "animated/cursors/left_ptr").stat().st_size,
                               (Path(temp) / "static/cursors/left_ptr").stat().st_size)


if __name__ == "__main__":
    unittest.main()
