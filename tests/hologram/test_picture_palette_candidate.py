#!/usr/bin/env python3
"""Synthetic pictures and H2b disposable profile-store integration only."""
import copy
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from PIL import Image, ImageFile

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/hologram/profile_store_candidate.py"
sys.path.insert(0, str(SCRIPT.parent))
import picture_palette_candidate as p
import profile_store_candidate as owner


def picture(colors, fmt="PNG", mode="RGB"):
    with Image.new(mode, (80, 40)) as im:
        stripes = len(colors)
        for i, color in enumerate(colors):
            im.paste(color, (i * im.width // stripes, 0, (i + 1) * im.width // stripes, im.height))
        buf = io.BytesIO()
        im.save(buf, format=fmt)
        return buf.getvalue()


def role_for(preview, color):
    return next(s["id"] for s in preview["swatches"] if s["color"] == color)


class Pictures(unittest.TestCase):
    def setUp(self):
        self.warm = picture([(224, 48, 16), (32, 32, 32), (224, 224, 224), (160, 88, 16)])
        self.cool = picture([(24, 48, 224), (40, 40, 40), (216, 216, 216), (16, 160, 192)])

    def test_distinct_images_repeat_and_true_sample_colors(self):
        warm = p.preview_image(self.warm)
        cool = p.preview_image(self.cool)
        self.assertEqual(warm, p.preview_image(self.warm))
        self.assertEqual(cool, p.preview_image(self.cool))
        self.assertNotEqual(warm["swatches"], cool["swatches"])
        self.assertNotEqual(warm["previewSha256"], cool["previewSha256"])
        self.assertEqual({s["color"] for s in warm["swatches"]},
                         {"#E03010", "#202020", "#E0E0E0", "#A05810"})
        self.assertEqual({s["color"] for s in cool["swatches"]},
                         {"#1830E0", "#282828", "#D8D8D8", "#10A0C0"})
        for data, result in ((self.warm, warm), (self.cool, cool)):
            sha = hashlib.sha256(data).hexdigest()
            self.assertEqual(result["source"]["imageSha256"], sha)
            self.assertEqual(result["wallpaperReference"],
                             {"kind": "picture-content-sha256", "sha256": sha})
            self.assertEqual(result["source"]["visibleSamples"], 3200)
            swatches = {s["id"]: s for s in result["swatches"]}
            self.assertEqual(sum(s["sampleCount"] for s in swatches.values()), 3200)
            self.assertTrue(all(swatches[i]["chroma"] <= 24 for i in result["neutralCandidates"]))
            self.assertTrue(all(swatches[i]["chroma"] >= 48 for i in result["accentCandidates"]))
            self.assertEqual(len(result["neutralCandidates"]), 2)
            self.assertEqual(len(result["accentCandidates"]), 2)
            self.assertNotIn("palette", result)
            self.assertNotIn("activeAppearance", result)

    def test_alpha_visibility_no_invented_swatches_and_grid_cap(self):
        rgba = picture([(250, 0, 0, 0), (0, 255, 0, 127),
                        (10, 20, 240, 128), (40, 40, 40, 255)], mode="RGBA")
        preview = p.preview_image(rgba)
        self.assertEqual({s["color"] for s in preview["swatches"]}, {"#0A14F0", "#282828"})
        self.assertEqual(preview["source"]["visibleSamples"], 1600)
        no_alpha = picture([(200, 0, 0, 0)], mode="RGBA")
        with self.assertRaisesRegex(p.Rejected, "NO_VISIBLE_COLOR_SAMPLES"):
            p.preview_image(no_alpha)
        with Image.new("RGB", (600, 400), (120, 120, 120)) as im:
            buf = io.BytesIO()
            im.save(buf, format="PNG")
        flat = p.preview_image(buf.getvalue())
        self.assertEqual(flat["source"]["sampleWidth"], p.GRID_LIMIT)
        self.assertEqual(flat["source"]["sampleHeight"], p.GRID_LIMIT)
        self.assertEqual(flat["source"]["visibleSamples"], p.GRID_LIMIT ** 2)
        self.assertEqual(len(flat["swatches"]), 1)
        self.assertEqual(flat["accentCandidates"], [])
        self.assertEqual(flat["neutralCandidates"], ["s01"])

    def test_bounded_representatives_and_additional_picture_formats(self):
        # A many-color fixture never emits more than the bounded swatch set.
        with Image.new("RGB", (200, 200)) as im:
            im.putdata([(x % 256, y % 256, (x + y) % 256)
                        for y in range(200) for x in range(200)])
            buf = io.BytesIO()
            im.save(buf, format="PNG")
        result = p.preview_image(buf.getvalue())
        self.assertLessEqual(len(result["swatches"]), p.MAX_SWATCHES)
        self.assertEqual(result, p.preview_image(buf.getvalue()))
        for fmt in ("JPEG", "WEBP"):
            raw = picture([(225, 48, 16), (10, 20, 240)], fmt)
            preview = p.preview_image(raw)
            self.assertEqual(preview["source"]["format"], fmt)
            self.assertEqual(preview, p.preview_image(raw))

    def test_malformed_unsupported_animation_and_bounds_refuse(self):
        for bad in (b"not a picture", self.warm[:35], picture([(2, 3, 4)], "GIF")):
            with self.assertRaisesRegex(p.Rejected, "MALFORMED_OR_UNSUPPORTED_PICTURE"):
                p.preview_image(bad)
        with Image.new("RGB", (10, 10), (1, 2, 3)) as first:
            with Image.new("RGB", (10, 10), (4, 5, 6)) as second:
                buf = io.BytesIO()
                first.save(buf, format="PNG", save_all=True, append_images=[second])
        with self.assertRaisesRegex(p.Rejected, "ANIMATED_PICTURE"):
            p.preview_image(buf.getvalue())
        with patch.object(p, "MAX_PIXELS", 50):
            with self.assertRaisesRegex(p.Rejected, "PICTURE_PIXEL_LIMIT"):
                p.preview_image(self.warm)
        with patch.object(p, "MAX_FILE_BYTES", 20):
            with self.assertRaisesRegex(p.Rejected, "INVALID_FILE_SIZE"):
                p.preview_image(self.warm)
        with patch.object(ImageFile, "LOAD_TRUNCATED_IMAGES", True):
            with self.assertRaisesRegex(p.Rejected, "UNSAFE_DECODER_CONFIGURATION"):
                p.preview_image(self.warm)

    def test_read_only_selected_file_and_special_paths_fail_closed(self):
        with tempfile.TemporaryDirectory(prefix="hologram-picture-") as tmp:
            root = Path(tmp)
            actual = root / "warm.png"
            actual.write_bytes(self.warm)
            before = actual.stat()
            self.assertEqual(p.preview_file(str(actual)), p.preview_image(self.warm))
            after = actual.stat()
            self.assertEqual(actual.read_bytes(), self.warm)
            self.assertEqual((before.st_size, before.st_mtime_ns, before.st_ctime_ns),
                             (after.st_size, after.st_mtime_ns, after.st_ctime_ns))
            for bad in ("https://example.test/image.png", "relative.png", str(root) + "/../x"):
                with self.assertRaisesRegex(p.Rejected, "INVALID_LOCAL_PATH"):
                    p.preview_file(bad)
            alias = root / "alias.png"
            alias.symlink_to(actual)
            with self.assertRaisesRegex(p.Rejected, "UNSAFE_FILE"):
                p.preview_file(str(alias))
            folder_alias = root / "folder-alias"
            folder_alias.symlink_to(root, target_is_directory=True)
            with self.assertRaisesRegex(p.Rejected, "PICTURE_UNAVAILABLE"):
                p.preview_file(str(folder_alias / "warm.png"))
            fifo = root / "fifo"
            os.mkfifo(fifo)
            with self.assertRaisesRegex(p.Rejected, "UNSAFE_FILE"):
                p.preview_file(str(fifo))
            hard = root / "hard.png"
            os.link(actual, hard)
            with self.assertRaisesRegex(p.Rejected, "UNSAFE_FILE"):
                p.preview_file(str(hard))
            hard.unlink()
            with patch.object(p, "MAX_FILE_BYTES", 20):
                with self.assertRaisesRegex(p.Rejected, "INVALID_FILE_SIZE"):
                    p.preview_file(str(actual))

    def test_explicit_mapping_preserves_role_keys_and_base_version(self):
        preview = p.preview_image(self.warm)
        red = role_for(preview, "#E03010")
        neutral = role_for(preview, "#202020")
        for version in (1, 2):
            base = owner.seed_palette(version)
            original = copy.deepcopy(base)
            draft = p.map_color_draft(preview, preview["previewSha256"], base,
                                      {"red": red, "black": neutral})
            self.assertEqual(base, original)
            self.assertEqual(draft["version"], version)
            self.assertEqual((draft["id"], draft["revision"]), (base["id"], base["revision"]))
            self.assertEqual(set(draft["palette"]), set(base["palette"]))
            self.assertEqual(draft["palette"]["red"], "#E03010")
            self.assertEqual(draft["palette"]["black"], "#202020")
            for name in set(base["palette"]) - {"red", "black"}:
                self.assertEqual(draft["palette"][name], base["palette"][name])
            for bad in ({}, {"other-role": red}, {"red": "s99"}):
                with self.assertRaises(p.Rejected):
                    p.map_color_draft(preview, preview["previewSha256"], base, bad)
        tampered = copy.deepcopy(preview)
        tampered["swatches"][0]["color"] = "#112233"
        with self.assertRaisesRegex(p.Rejected, "PREVIEW_CHANGED"):
            p.map_color_draft(tampered, preview["previewSha256"], base, {"red": red})
        cool = p.preview_image(self.cool)
        with self.assertRaisesRegex(p.Rejected, "PREVIEW_CHANGED"):
            p.map_color_draft(cool, preview["previewSha256"], base, {"red": red})

    def test_picture_preview_to_explicit_h2b_profiles_selection_and_rollback(self):
        with tempfile.TemporaryDirectory(prefix="hologram-picture-owner-") as tmp:
            root = Path(tmp) / "store"
            root.mkdir(mode=0o700)
            def request(data):
                result = subprocess.run([sys.executable, "-B", str(SCRIPT),
                                         "--fixture-root", str(root)],
                                        input=owner.encode(data), capture_output=True, timeout=10)
                output = json.loads(result.stdout)
                self.assertEqual(result.returncode, 0, output)
                self.assertTrue(output["ok"], output)
                return output
            state = request({"operation": "initialize"})
            original = request({"operation": "resolve"})
            state_bytes = (root / "state.json").read_bytes()
            def token():
                return {"expectedGeneration": state["state"]["generation"],
                        "expectedStateSha256": state["stateSha256"]}
            def publish(domain, ident, draft):
                nonlocal state
                state = request({"operation": "publish", "domain": domain, "id": ident,
                                 "draft": draft, "expectedRevision": None, **token()})
                return state["published"]
            themes = []
            for name, raw, color in (("warm", self.warm, "#E03010"),
                                     ("cool", self.cool, "#1830E0")):
                preview = p.preview_image(raw)
                before = (root / "state.json").read_bytes()
                mapped = p.derive_color_draft(preview, preview["previewSha256"],
                                                original["palette"], {"red": role_for(preview, color)})
                draft = mapped["draft"]
                receipt = mapped["derivation"]
                self.assertEqual(receipt["draftSha256"], owner.digest(owner.encode(draft)))
                self.assertEqual(receipt["imageSha256"], hashlib.sha256(raw).hexdigest())
                self.assertEqual(receipt["roleMapping"], {"red": role_for(preview, color)})
                self.assertEqual(receipt["wallpaperReference"], preview["wallpaperReference"])
                reviewed = request({"operation": "preview", "domain": "colors", "draft": draft})
                self.assertEqual(reviewed["draft"], draft)
                self.assertEqual((root / "state.json").read_bytes(), before)
                self.assertEqual(request({"operation": "resolve"}), original)
                color_ref = publish("colors", name + "-colors", draft)
                theme = publish("appearance", name + "-appearance",
                                {"version": 1, "id": "draft", "revision": 0,
                                 "sections": {"color": color_ref}})
                themes.append((theme, color_ref, color))
                self.assertEqual(request({"operation": "resolve"}), original)
                record = request({"operation": "open", "ref": color_ref})["document"]
                self.assertEqual(set(record), {"version", "id", "revision", "palette"})
                self.assertNotIn("wallpaperReference", record)
            self.assertNotEqual((root / "state.json").read_bytes(), state_bytes)
            for theme, color_ref, color in themes:
                state = request({"operation": "select", "ref": theme, **token()})
                resolved = request({"operation": "resolve"})
                self.assertEqual(resolved["appearanceRef"], theme)
                self.assertEqual(resolved["colorRef"], color_ref)
                self.assertEqual(resolved["palette"]["palette"]["red"], color)
            state = request({"operation": "rollback", **token()})
            restored = request({"operation": "resolve"})
            self.assertEqual(restored["appearanceRef"], themes[0][0])
            self.assertEqual(restored["palette"]["palette"]["red"], themes[0][2])
            original_ref = original["appearanceRef"]
            state = request({"operation": "select", "ref": original_ref, **token()})
            self.assertEqual(request({"operation": "resolve"}), original)


if __name__ == "__main__":
    unittest.main(verbosity=2)
