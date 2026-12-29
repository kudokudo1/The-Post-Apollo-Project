#!/usr/bin/env python3
"""Pinned data-only catalog and actual H2b derived draft/save/switch rehearsal."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/theme_catalog_candidate.py"
OWNER=ROOT/"scripts/hologram/profile_store_candidate.py"
sys.path.insert(0,str(SCRIPT.parent))
import profile_store_candidate as p
import theme_catalog_candidate as c


class CatalogTests(unittest.TestCase):
    def invoke(self,request,script=SCRIPT,root=None):
        command=[sys.executable,"-B",str(script)]
        if root is not None:
            command+=["--fixture-root",str(root)]
        raw=request if type(request) is bytes else p.encode(request)
        result=subprocess.run(command,input=raw,capture_output=True,timeout=8)
        self.assertIn(result.returncode,(0,2),result.stderr)
        answer=json.loads(result.stdout)
        self.assertEqual(answer["ok"],result.returncode==0)
        return answer

    def okay(self,request,script=SCRIPT,root=None):
        answer=self.invoke(request,script,root)
        self.assertTrue(answer["ok"],answer)
        return answer

    def bad(self,request,reason,script=SCRIPT,root=None):
        answer=self.invoke(request,script,root)
        self.assertFalse(answer["ok"],answer)
        self.assertEqual(answer["reason"],reason)

    def entry(self,ident):
        return self.okay({"operation":"inspect","id":ident})

    def derived_request(self,entry,target,mapping):
        return {"operation":"derive","id":entry["entry"]["id"],"targetId":target,
                "mapping":mapping,"expectedCatalogSha256":entry["catalogSha256"],
                "expectedEntrySha256":entry["entrySha256"]}

    def test_pinned_data_and_licensing(self):
        browse=self.okay({"operation":"browse"})
        self.assertEqual([e["id"] for e in browse["entries"]],
            ["dracula-oss","catppuccin-latte","catppuccin-frappe","catppuccin-macchiato",
             "catppuccin-mocha","base16-rose-pine"])
        self.assertEqual([e["swatchCount"] for e in browse["entries"]],[12,26,26,26,26,16])
        dracula=self.entry("dracula-oss")
        self.assertEqual(dracula["entry"]["swatches"]["Background"],"#282a36")
        self.assertEqual(dracula["entry"]["swatches"]["Cyan"],"#8be9fd")
        self.assertEqual(dracula["entry"]["swatches"]["Red"],"#ff5555")
        self.assertEqual(dracula["provenance"][0]["commit"],"f7dd2bb6a8a35637a398e8a8a3a0bab5174aa18d")
        self.assertIn("Copyright (c) 2023 Dracula Theme",dracula["provenance"][0]["noticeText"])
        expected={"latte":("#eff1f5","#04a5e5"),"frappe":("#303446","#99d1db"),
                  "macchiato":("#24273a","#91d7e3"),"mocha":("#1e1e2e","#89dceb")}
        for flavor,(base,sky) in expected.items():
            result=self.entry("catppuccin-"+flavor)
            self.assertEqual(result["entry"]["swatches"]["base"],base)
            self.assertEqual(result["entry"]["swatches"]["sky"],sky)
            self.assertEqual(result["entry"]["release"],"1.8.0")
            self.assertEqual(result["provenance"][0]["commit"],"07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd")
            self.assertIn("Copyright (c) 2021 Catppuccin",result["provenance"][0]["noticeText"])
        rose=self.entry("base16-rose-pine")
        self.assertEqual(rose["entry"]["author"],"Emilia Dunfelt")
        self.assertEqual(rose["entry"]["swatches"]["base0B"],"#31748f")
        self.assertEqual([r["commit"] for r in rose["provenance"]],
            ["6f92e2d42f1ecff784a7a7b2e1dc9da00a97b8b6","9fc04dce8b5c264f6fdc95dd65a2dc738f0c0547"])
        for result in (dracula,rose):
            for origin in result["provenance"]:
                self.assertEqual(p.digest(origin["noticeText"].encode("utf-8")),origin["noticeSha256"])
                self.assertIn("Permission is hereby granted",origin["noticeText"])
                self.assertIn("THE SOFTWARE IS PROVIDED",origin["noticeText"])
                self.assertIn(origin["commit"],origin["sourceUrl"])
        self.assertIn("Copyright (c) 2021 Emilia Dunfelt",rose["provenance"][1]["noticeText"])

    def test_explicit_conversion_inherits_unmapped_roles(self):
        entry=self.entry("dracula-oss")
        self.assertEqual(entry["artistReviewRoles"],["red","yellow","green","omnitrix"])
        self.assertTrue(entry["surfaceCandidatesAreNotSemanticAssignments"])
        self.assertNotIn("red",entry["entry"]["roleCandidates"])
        req=self.derived_request(entry,"my-dracula",{"cyan":"Cyan","purple":"Purple"})
        expected=p.seed_palette(2)["palette"].copy()
        expected.update(cyan="#8BE9FD",purple="#BD93F9")
        first=self.okay(req)
        self.assertEqual(first["draft"]["palette"],expected)
        self.assertEqual(first["derivation"]["draftSha256"],p.digest(p.encode(first["draft"])))
        self.assertEqual(first["derivation"]["catalogName"],"Dracula")
        self.assertEqual(first["review"][0]["role"],"red")
        self.assertTrue(first["review"][0]["inherited"])
        self.assertEqual(p.normalize_color(first["draft"]),first["draft"])
        # Explicit user mapping can choose a protected semantic role, but
        # the adapter never supplies that assignment unasked.
        req["mapping"]={"red":"Red"}
        explicit=self.okay(req)
        self.assertEqual(explicit["draft"]["palette"]["red"],"#FF5555")
        self.assertFalse(explicit["review"][0]["inherited"])
        self.assertEqual(self.entry("dracula-oss"),entry)

    def test_strict_malformed_raw_requests(self):
        entry=self.entry("catppuccin-mocha")
        req=self.derived_request(entry,"mine",{"cyan":"sky"})
        for bad,reason in [
            ({**req,"mapping":{}},"INVALID_MAPPING"),
            ({**req,"mapping":{"unknown":"sky"}},"INVALID_MAPPING"),
            ({**req,"mapping":{"cyan":"#ffffff"}},"INVALID_MAPPING"),
            ({**req,"mapping":{"cyan":"url(file:/etc/passwd)"}},"INVALID_MAPPING"),
            ({**req,"mapping":{"cyan":["sky"]}},"INVALID_MAPPING"),
            ({**req,"targetId":"../outside"},"INVALID_TARGET_ID"),
            ({**req,"targetId":p.ORIGINAL},"INVALID_TARGET_ID"),
            ({**req,"expectedCatalogSha256":"f"*64},"CATALOG_REVIEW_CHANGED"),
            ({**req,"expectedEntrySha256":"f"*64},"CATALOG_REVIEW_CHANGED"),
            ({**req,"command":"exec"},"INVALID_REQUEST"),
            ({"operation":"inspect","id":"../theme"},"INVALID_CATALOG_ID"),
            ({"operation":"select","id":"catppuccin-mocha"},"UNKNOWN_OPERATION"),
            (b'{"operation":"browse","operation":"derive"}',"DUPLICATE_JSON_KEY"),
            (b" "*(c.MAX_REQUEST+1),"INVALID_JSON_SIZE")]:
            self.bad(bad,reason)

    def test_bounded_source_parser_refuses_injected_content(self):
        good=(c.CATALOG/"catalog-v1.json").read_bytes()
        parsed=c.parse_catalog(good)
        for mutate,reason in [
            (lambda d:d["entries"][0]["swatches"].update(Cyan="url(file:x)"),"INVALID_SWATCHES"),
            (lambda d:d["entries"][0]["roleCandidates"].update(red=["Red"]),"INVALID_PROPOSAL"),
            (lambda d:d["entries"][0]["surfaceCandidates"].update(background=["missing"]),"INVALID_PROPOSAL"),
            (lambda d:d["sources"]["dracula"].update(path="../LICENSE"),"INVALID_SOURCE"),
            (lambda d:d["licenses"]["dracula"].update(file="../../LICENSE"),"INVALID_NOTICE"),
            (lambda d:d["entries"][0].update(exec="sh"),"INVALID_ENTRY"),
            (lambda d:d["entries"].append(d["entries"][0]),"INVALID_ENTRY")]:
            changed=copy.deepcopy(parsed);mutate(changed)
            with self.assertRaisesRegex(p.Rejected,reason):
                c.parse_catalog(p.encode(changed))
        with self.assertRaisesRegex(p.Rejected,"DUPLICATE_JSON_KEY"):
            c.parse_catalog(b'{"version":1,"version":1}')
        with self.assertRaisesRegex(p.Rejected,"INVALID_JSON_SIZE"):
            c.parse_catalog(b" "*(c.MAX_CATALOG+1))

    def test_two_catalog_conversions_preview_publish_swap_restore(self):
        with tempfile.TemporaryDirectory(prefix="catalog-h2b-") as d:
            root=Path(d)/"store";root.mkdir(mode=0o700)
            def op(request):return self.okay(request,OWNER,root)
            state=op({"operation":"initialize"})
            original=state["state"]["activeAppearance"]
            def token():return {"expectedGeneration":state["state"]["generation"],
                               "expectedStateSha256":state["stateSha256"]}
            def publish(domain,ident,draft):
                nonlocal state
                state=op({"operation":"publish","domain":domain,"id":ident,"draft":draft,
                         "expectedRevision":None,**token()})
                return state["published"]
            themes=[]
            for ident,target,swatches in [
                ("dracula-oss","mine-dracula",{"cyan":"Cyan","purple":"Purple"}),
                ("catppuccin-mocha","mine-mocha",{"cyan":"sky","purple":"mauve"})]:
                entry=self.entry(ident)
                previous=(root/"state.json").read_bytes()
                derived=self.okay(self.derived_request(entry,target,swatches))
                preview=op({"operation":"preview","domain":"colors","draft":derived["draft"]})
                self.assertEqual(preview["draft"],derived["draft"])
                self.assertEqual((root/"state.json").read_bytes(),previous)
                color=publish("colors",target,derived["draft"])
                theme=publish("appearance",target,{"version":1,"id":target,"revision":0,
                                                    "sections":{"color":color}})
                themes.append((theme,derived["draft"]["palette"]["cyan"]))
                # Derived receipt is separate; no metadata corruption in H2b.
                self.assertEqual(op({"operation":"open","ref":color})["document"]["palette"],derived["draft"]["palette"])
                self.assertEqual(op({"operation":"resolve"})["appearanceRef"],original)
            for theme,cyan in themes:
                state=op({"operation":"select","ref":theme,**token()})
                self.assertEqual(op({"operation":"resolve"})["palette"]["palette"]["cyan"],cyan)
            state=op({"operation":"rollback",**token()})
            self.assertEqual(op({"operation":"resolve"})["appearanceRef"],themes[0][0])
            state=op({"operation":"select","ref":original,**token()})
            self.assertEqual(op({"operation":"resolve"})["palette"],p.seed_palette(2))


if __name__=="__main__":
    unittest.main(verbosity=2)
