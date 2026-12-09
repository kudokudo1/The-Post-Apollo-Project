"""W1 candidate source validation. No Qt, network, or runtime activation."""
import json
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "BUILD/assets/weather/w1-candidates"
NS = "{http://www.w3.org/2000/svg}"
LOCAL_URL = re.compile(r"url\(\s*#([\w.-]+)\s*\)")

class ArtworkCandidates(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.registry = json.loads((ASSETS / "registry.json").read_text(encoding="utf-8"))

    def test_inventory(self):
        entries = self.registry["entries"]
        self.assertEqual(self.registry["schemaVersion"], 1)
        self.assertEqual(len(entries), 59)
        self.assertEqual(len({e["id"] for e in entries}), len(entries))
        self.assertEqual(len({e["file"] for e in entries}), len(entries))
        self.assertEqual({e["file"] for e in entries}, {p.name for p in ASSETS.glob("*.svg")})
        self.assertIs(self.registry["defaultRuntimeEligible"], False)
        for e in entries:
            with self.subTest(asset=e["id"]):
                self.assertRegex(e["id"], r"^[a-z0-9-]+$")
                self.assertEqual(e["file"], e["id"] + ".svg")
                self.assertEqual(e["status"], "candidate")
                self.assertIs(e["runtimeEligible"], False)
                self.assertEqual(e["nativeRender"], "pending")
                self.assertEqual(e["visualParity"], "pending")

    def test_svg_documents(self):
        for e in self.registry["entries"]:
            with self.subTest(asset=e["id"]):
                raw = (ASSETS / e["file"]).read_text(encoding="utf-8")
                self.assertNotRegex(raw, r"<!DOCTYPE|<!ENTITY|NaN|Infinity|undefined")
                root = ET.fromstring(raw)
                self.assertEqual(root.tag, NS + "svg")
                self.assertEqual(root.get("viewBox"), self.registry["viewBox"])
                elements = list(root.iter())
                ids = [el.get("id") for el in elements if el.get("id") is not None]
                self.assertEqual(len(ids), len(set(ids)), "duplicate XML IDs")
                stars = [el for el in elements if el.get("fill") == "#ffffff" and el.get("opacity") is not None]
                self.assertEqual(len(stars), self.registry["expectedStarCount"])
                tags = {el.tag for el in elements}
                for tag, requirement in [("text", "font-glyph-parity"), ("mask", "svg-mask"), ("clipPath", "svg-clip")]:
                    self.assertEqual(NS + tag in tags, requirement in e["requirements"])
                if "explicit-liquid-geometry" in e["requirements"]:
                    liquid = [el for el in elements if el.get("id") == "liquid-fill"]
                    self.assertEqual(len(liquid), 1)
                    self.assertEqual(liquid[0].tag, NS + "path")
                    self.assertTrue(liquid[0].get("d", "").strip().upper().endswith("Z"))
                    self.assertNotIn("clip-path", liquid[0].attrib)
                    self.assertNotIn(NS + "clipPath", tags)
                if "explicit-horizon-geometry" in e["requirements"]:
                    self.assertNotIn(NS + "clipPath", tags)
                    groups = [el for el in elements if el.get("id") == "horizon-celestial"]
                    self.assertEqual(len(groups), 1)
                    shapes = list(groups[0])
                    self.assertTrue(all(el.tag == NS + "path" and el.get("d", "").strip().endswith("Z") for el in shapes))
                    self.assertEqual(len(shapes), {"sunrise-preview": 31, "sunset-preview": 19, "moonrise-preview": 3, "moonset-preview": 3}[e["id"]])
                    self.assertTrue(all("clip-path" not in el.attrib for el in elements))
                if "original-outline-parity" in e["requirements"]:
                    self.assertNotIn(NS + "text", tags)
                    outlines = [el for el in elements if el.get("id", "").startswith("original-glyph-")]
                    self.assertEqual(len(outlines), 2 if e["id"] == "hurricane" else 1)
                    for outline in outlines:
                        self.assertEqual(outline.tag, NS + "path")
                        self.assertIn("Q", outline.get("d", ""))
                        self.assertTrue(outline.get("d", "").endswith("Z"))
                if "explicit-cloud-occlusion" in e["requirements"]:
                    self.assertNotIn(NS + "mask", tags)
                    self.assertTrue(all("mask" not in el.attrib for el in elements))
                    rear = {el.get("id"): el for el in elements
                            if el.get("id", "").startswith("rear-")}
                    count = {"cloud-2": 1, "cloud-3": 2}[e["id"]]
                    self.assertEqual(set(rear), {f"rear-{i}-{kind}" for i in range(count)
                                                 for kind in ("fill", "outline")})
                    for name, el in rear.items():
                        self.assertEqual(el.tag, NS + "path")
                        self.assertRegex(el.get("d", ""), r"^M[-0-9. LMZ]+Z$")
                        self.assertNotIn("stroke", el.attrib)
                        self.assertEqual(el.get("fill-rule"), "nonzero")
                        self.assertEqual(el.get("fill"), "#100b19" if name.endswith("-fill") else "#ffe45c")
                        self.assertEqual(el.get("opacity"), ".75" if name.endswith("-fill") else None)
                for el in elements:
                    self.assertTrue(el.tag.startswith(NS))
                    self.assertNotIn(el.tag, {NS + "script", NS + "foreignObject", NS + "image"})
                    for key, value in el.attrib.items():
                        self.assertFalse(key.split("}")[-1].lower().startswith("on"))
                        if key.split("}")[-1] == "href":
                            self.assertTrue(value.startswith("#") and value[1:] in ids)
                        for match in re.finditer(r"url\([^)]*\)", value):
                            ref = LOCAL_URL.fullmatch(match.group())
                            self.assertIsNotNone(ref, "non-local SVG URL")
                            self.assertIn(ref.group(1), ids, "missing local SVG target")

if __name__ == "__main__":
    unittest.main(verbosity=2)
