#!/usr/bin/env python3
"""Verify the checked-in bundle and native-tool-free installation."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[2]
def load(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / "services/input" / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

installer = load("InstallSoulCursorBundle")
builder = load("SoulCursorTheme")

class Bundle(unittest.TestCase):
    def test_all_variants_install_without_compilers(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(builder.subprocess, "run", side_effect=AssertionError("compiler invoked")):
            for size in builder.SIZES:
                for animated in (False, True):
                    output = Path(tmp) / f"{size}-{animated}"
                    installer.install(output, "default", size, animated, builder)
                    self.assertEqual((output / "cursors/left_ptr").read_bytes(), installer.payload(size, animated))
                    self.assertTrue((output / "cursors/default").is_symlink())
                    self.assertIn("Inherits=default", (output / "index.theme").read_text())
    def test_tampering_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "bad.zip"
            with zipfile.ZipFile(archive, "w") as z:
                z.writestr("24-static.xcursor", b"not a cursor")
            output = Path(tmp) / "theme"
            with self.assertRaisesRegex(ValueError, "CURSOR_PAYLOAD_HASH_MISMATCH"):
                installer.install(output, "default", 24, False, builder, archive)
            self.assertFalse(output.exists())

if __name__ == "__main__":
    unittest.main()
