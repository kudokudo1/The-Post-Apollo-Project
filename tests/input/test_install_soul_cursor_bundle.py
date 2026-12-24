#!/usr/bin/env python3
"""Verify the checked-in bundle and native-tool-free installation."""
import importlib.util
import json
import hashlib
from pathlib import Path
import tempfile
import struct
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
    def test_padded_bundle_retains_nominal_hotspot_and_animation_metadata(self):
        with zipfile.ZipFile(installer.BUNDLE) as archive:
            entries = json.loads(archive.read("manifest.json"))["entries"]
        self.assertEqual(set(entries), set(installer.HASHES))
        for size in builder.SIZES:
            for animated in (False, True):
                data = installer.payload(size, animated)
                key = f"{size}-{'animated' if animated else 'static'}"
                self.assertEqual(entries[key], {"file": key + ".xcursor", "bytes": len(data),
                                                "sha256": hashlib.sha256(data).hexdigest()})
                expected = builder.expected_rasters(size, animated)
                builder.validate_cursor_bytes(data, [
                    (nominal, nominal, height, xhot, yhot, delay)
                    for nominal, _, height, xhot, yhot, delay in expected
                ])
                for index, (nominal, art_width, height, _, _, _) in enumerate(expected):
                    pos = struct.unpack_from("<I", data, 16 + index * 12 + 8)[0] + 36
                    for row in range(height):
                        start = pos + (row * nominal + art_width) * 4
                        self.assertFalse(any(data[start:start + (nominal - art_width) * 4]),
                                         (size, animated, index, row))

    def test_reuse_refuses_modified_or_redirected_package(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            output = root / installer.package_name("default", 24, False)
            self.assertNotEqual(output.name, installer.package_name("Adwaita", 24, False))
            installer.install(output, "default", 24, False, builder, reuse=True)
            target = output / "cursors/left_ptr"
            data = target.read_bytes()
            changed = bytes([data[0] ^ 1]) + data[1:]
            target.write_bytes(changed)
            with self.assertRaisesRegex(ValueError, "EXISTING_CURSOR_PACKAGE_MISMATCH"):
                installer.install(output, "default", 24, False, builder, reuse=True)
            self.assertEqual(target.read_bytes(), changed)
            target.write_bytes(data)
            alias = output / "cursors/default"
            alias.unlink()
            alias.symlink_to("/tmp/other")
            with self.assertRaisesRegex(ValueError, "EXISTING_CURSOR_PACKAGE_MISMATCH"):
                installer.install(output, "default", 24, False, builder, reuse=True)
            self.assertEqual(str(alias.readlink()), "/tmp/other")
            redirected = root / "redirected"
            redirected.symlink_to(output, target_is_directory=True)
            with self.assertRaisesRegex(ValueError, "UNSAFE_EXISTING_CURSOR_PACKAGE"):
                installer.install(redirected, "default", 24, False, builder, reuse=True)

    def test_original_sc8i_roles_and_standard_aliases_are_installed(self):
        role_payloads = installer.role_payloads(builder)
        with zipfile.ZipFile(ROOT / "assets/prism/soul-cursor-roles-source.zip") as archive:
            roles = json.loads(archive.read("roles.json"))
            self.assertEqual(set(roles), set(role_payloads))
            self.assertEqual(len(roles), 18)
            for role, definition in roles.items():
                self.assertEqual(tuple(definition["aliases"]), installer.ROLE_ALIASES[role])
                original = archive.read("cursors/" + installer.ROLE_ART_ASSIGNMENT.get(role, role))
                current = role_payloads[role]
                # The four original small cursor rasters remain byte-for-byte.
                for index in range(4):
                    _, nominal, old_pos = struct.unpack_from("<3I", original, 16 + 12*index)
                    _, current_nominal, new_pos = struct.unpack_from("<3I", current, 16 + 12*index)
                    self.assertEqual(nominal, current_nominal)
                    length = 36 + 4*nominal*nominal
                    self.assertEqual(original[old_pos:old_pos+length],
                                     current[new_pos:new_pos+length])
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / installer.package_name("default", 48, True)
            self.assertTrue(output.name.startswith("PostApollo-Soul-v3-"))
            installer.install(output, "default", 48, True, builder, reuse=True)
            for role, data in role_payloads.items():
                self.assertEqual((output / "cursors" / role).read_bytes(), data)
                for alias in installer.ROLE_ALIASES[role]:
                    self.assertEqual((output / "cursors" / alias).readlink(), Path(role))
            installer.install(output, "default", 48, True, builder, reuse=True)
            alias = output / "cursors" / "right_side"
            alias.unlink()
            alias.symlink_to("left_ptr")
            with self.assertRaisesRegex(ValueError, "EXISTING_CURSOR_PACKAGE_MISMATCH"):
                installer.install(output, "default", 48, True, builder, reuse=True)

    def test_clickable_and_draggable_only_swap_with_new_package_identity(self):
        # Compare exact full compiled payloads including 96px and original hotspots.
        with zipfile.ZipFile(installer.ROLE_BUNDLE) as archive:
            originals = {name: archive.read(name + ".xcursor") for name in installer.ROLE_ALIASES}
        final = installer.role_payloads(builder)
        self.assertEqual(installer.ROLE_ART_ASSIGNMENT, {"pointer": "grab", "grab": "pointer"})
        self.assertEqual(final["pointer"], originals["grab"])
        self.assertEqual(final["grab"], originals["pointer"])
        for name in originals.keys() - {"pointer", "grab"}:
            self.assertEqual(final[name], originals[name], name)
        self.assertNotEqual(final["pointer"], final["grab"])
        fallback, size, animated = "default", 96, True
        key = "96-animated"
        old_index = b"[Icon Theme]\nName=Post Apollo Soul\nComment=SC10J 75 percent with original SC8I roles\nInherits=default\n"
        old_identity = b"SC10J-SC8I-package-v2\0" + old_index + b"\0" + key.encode() + b"\0" + installer.HASHES[key].encode() + b"\0" + installer.ROLE_BUNDLE_SHA256.encode()
        old_name = "PostApollo-Soul-v2-" + hashlib.sha256(old_identity).hexdigest()[:48]
        new_name = installer.package_name(fallback, size, animated)
        self.assertNotEqual(new_name, old_name)
        self.assertTrue(new_name.startswith("PostApollo-Soul-v3-"))
        with patch.object(installer, "ROLE_ART_ASSIGNMENT", {}):
            self.assertNotEqual(installer.package_name(fallback, size, animated), new_name)
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / new_name
            installer.install(output, fallback, size, animated, builder, reuse=True)
            self.assertEqual((output / "cursors/left_ptr").read_bytes(), installer.payload(size, animated))
            for alias in ("hand", "hand1", "hand2"):
                self.assertEqual((output / "cursors" / alias).read_bytes(), originals["grab"])
            for alias in ("openhand", "9141b49c8149039304290b508d208c40"):
                self.assertEqual((output / "cursors" / alias).read_bytes(), originals["pointer"])
            self.assertEqual((output / "cursors/closedhand").read_bytes(), originals["grabbing"])
            self.assertEqual((output / "cursors/cross").read_bytes(), originals["crosshair"])
            self.assertEqual((output / "cursors/fleur").read_bytes(), originals["move"])
            installer.install(output, fallback, size, animated, builder, reuse=True)

    def test_variant_size_limit_refuses_before_decompression(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "oversized.zip"
            with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as z:
                z.writestr("24-static.xcursor", bytes(32768))
            with patch.object(zipfile.ZipFile, "read", side_effect=AssertionError("oversized data inflated")):
                with self.assertRaisesRegex(ValueError, "INVALID_CURSOR_BUNDLE_ENTRY"):
                    installer.payload(24, False, archive)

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
