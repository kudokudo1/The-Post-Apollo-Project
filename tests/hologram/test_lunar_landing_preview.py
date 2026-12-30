"""Exact immutable desktop Loadout -> actual browser portable v1 recipe."""
import copy
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/hologram"))
import profile_store_candidate as owner
import consumer_preview_contract as contract
import lunar_landing_preview as lunar


class LunarLandingProjection(unittest.TestCase):
    def check_document(self, doc, ref):
        before = copy.deepcopy(doc)
        receipt = lunar.preview(doc, ref)
        self.assertEqual(receipt["sourceRef"], ref)
        self.assertEqual(receipt["targetFamily"], "lunar-landing")
        self.assertEqual(receipt["coverage"], "palette-only")
        self.assertFalse(receipt["canApply"])
        self.assertFalse(receipt["activeEligible"])
        self.assertTrue(receipt["reviewRequired"])
        self.assertEqual(doc, before)
        artifact = receipt["artifacts"][0]
        self.assertEqual(artifact["sha256"], hashlib.sha256(artifact["text"].encode()).hexdigest())
        raw = json.loads(artifact["text"])
        self.assertEqual(set(raw), {"version", "id", "revision", "palette"})
        self.assertEqual(raw["version"], 1)
        self.assertEqual(raw["id"], ref["id"])
        self.assertEqual(raw["revision"], ref["revision"])
        self.assertEqual(raw["palette"], {r: contract.palette_for(doc, ref)[r] for r in lunar.ROLES})
        self.assertNotIn("rose", raw["palette"])
        self.assertEqual(len(receipt["semanticMappings"]), 12)
        self.assertTrue(any("rose" in omission for omission in receipt["omissions"]))
        # In the cross-repository witness, use the actual pinned Browser
        # parser, not a copy of its policy. The ordinary desktop test remains
        # offline and validates the exact strict transport shape.
        source = os.environ.get("LUNAR_LANDING_PORTABLE_POLICY")
        if source:
            path = Path(source)
            blob = b"blob " + str(path.stat().st_size).encode() + b"\0" + path.read_bytes()
            self.assertEqual(hashlib.sha1(blob).hexdigest(), lunar.BASE_SOURCES[0]["blobSha"])
            spec = importlib.util.spec_from_file_location("browser_portable", path)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            self.assertEqual(mod.normalize(raw), raw)
        return artifact["text"]

    def test_factory_and_reviewed_neon_retro(self):
        factory = owner.loadout_contract.factory_document(owner)
        self.check_document(factory, owner.loadout_contract.factory_ref(owner))
        for entry in owner.factory_catalog.entries(owner):
            ref = entry["ref"]
            doc = owner.factory_catalog.resolve(ref, owner)["document"]
            if ref["version"] == 4:
                self.check_document(doc, ref)

    def test_resolved_source_and_reject_digest_drift(self):
        bundle = json.loads((ROOT / "services/hologram/loadouts/factory-loadout-neon-retro-r1.json").read_text())
        doc, ref = bundle["source"]["sourceDocument"], bundle["source"]["sourceRef"]
        text = self.check_document(doc, ref)
        altered = copy.deepcopy(doc)
        altered["palette"]["cyan"] = "#123456"
        with self.assertRaises(owner.Rejected):
            lunar.preview(altered, ref)
        with self.assertRaises(owner.Rejected):
            lunar.preview(doc, ref, "terminal")
        self.assertEqual(text, lunar.preview(doc, ref)["artifacts"][0]["text"])

        # Actual canonical v2 edit produces the exact synthetic portable
        # recipe exercised by the browser's own native C/GTK owner tests.
        palette = copy.deepcopy(doc["palette"])
        palette["cyan"] = "#123456"
        changed = owner.loadout_contract.apply_edit(
            doc, ref, {"palette": palette, "headings": []}, owner)
        changed["id"] = "synthetic-loadout"
        changed["revision"] = 7
        changed_ref = owner.reference(owner.LOADOUT_DOMAIN, changed)
        portable = self.check_document(changed, changed_ref)
        self.assertEqual(json.loads(portable)["palette"]["cyan"], "#123456")
        fixture = os.environ.get("LUNAR_LANDING_PORTABLE_FIXTURE")
        if fixture:
            self.assertEqual(portable, Path(fixture).read_text().rstrip("\n"))

if __name__ == "__main__":
    unittest.main()
