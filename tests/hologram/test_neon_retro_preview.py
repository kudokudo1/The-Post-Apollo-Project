#!/usr/bin/env python3
"""Source-pinned palette-only GTK consumer projection (no display)."""
import json,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import neon_retro_preview as adapter

class NeonRetroPreviewTest(unittest.TestCase):
    def setUp(self):
        self.palette=json.loads((ROOT/"services/hologram/OriginalPaletteV1.json").read_text())["palette"]
    def test_distinct_exact_token_maps(self):
        for target in adapter.TARGETS:
            rows,css=adapter.project(self.palette,target)
            self.assertTrue(rows);self.assertTrue(css.startswith("/*"))
            for row in rows:
                self.assertEqual(row["value"],self.palette[row["role"]])
                self.assertIn("@define-color "+row["property"]+" "+row["value"]+";",css)
            self.assertNotIn("@import",css);self.assertNotIn("url(",css)
            self.assertTrue(all(source["revision"]==adapter.SOURCE_REVISION for source in adapter.sources(target)))
        light,_=adapter.project(self.palette,"gtk3-light")
        dark,_=adapter.project(self.palette,"gtk3-dark")
        gtk4,_=adapter.project(self.palette,"gtk4")
        self.assertNotEqual(light,dark)
        self.assertEqual(dict((r["property"],r["value"]) for r in gtk4),
            {"rice_bg":"#1B0623","rice_cyan":"#55CFCA","rice_orange":"#ED981A","rice_magenta":"#C74EC7",
             "rice_white":"#DCF3FA","rice_red":"#D16041","rice_green":"#9ECE6A"})
    def test_shared_envelope_verified_factory(self):
        import profile_store_candidate as owner
        ref=owner.loadout_contract.factory_ref(owner)
        document=owner.loadout_contract.factory_document(owner)
        import hashlib
        for target in adapter.TARGETS:
            result=adapter.preview(document,ref,target)
            self.assertEqual(result["sourceRef"],ref)
            self.assertEqual(result["targetFamily"],target)
            self.assertFalse(result["canApply"]);self.assertFalse(result["activeEligible"])
            for a in result["artifacts"]:
                self.assertEqual(hashlib.sha256(a["text"].encode()).hexdigest(),a["sha256"])
            self.assertEqual(result["kind"],"hologram-consumer-preview")
        with self.assertRaises(ValueError):adapter.preview(document,dict(ref,sha256="0"*64),"gtk4")
    def test_refusals(self):
        for palette in ({},dict(self.palette,cyan="red;@import url(test)"),dict(self.palette,rose="#123456"),
                        dict(self.palette,orange="#aabbcc"),dict(self.palette,black="#AABBCCDD")):
            with self.assertRaises(ValueError):adapter.project(palette,"gtk4")
        with self.assertRaises(ValueError):adapter.project(self.palette,"gtk2")
    def test_edit_actual_mapping_preserves_other_tokens(self):
        before,css=adapter.project(self.palette,"gtk3-dark")
        changed=dict(self.palette,cyan="#1234AB")
        after,draft=adapter.project(changed,"gtk3-dark")
        self.assertEqual([a["property"] for a,b in zip(after,before) if a!=b],
            [r["property"] for r in before if r["role"]=="cyan"])
        self.assertNotEqual(css,draft)
        self.assertIn("button label { color: @button_fg_color; }",draft)
        self.assertNotIn("border-radius:",draft)

if __name__=="__main__":unittest.main()
