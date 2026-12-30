#!/usr/bin/env python3
"""Exact owner reference and native-format color recipe roundtrip, no apply."""
import copy
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_archive as archive
import profile_store_candidate as owner
import consumer_preview_contract as common
import terminal_consumer_preview as adapter


def parse_kitty(text):
    rows={}
    for line in text.splitlines():
        if not line or line.startswith("#"):continue
        match=re.fullmatch(r"([a-z0-9_]+) (#[0-9A-F]{6})",line)
        assert match,line
        key,value=match.groups();assert key not in rows
        rows[key]=value
    return rows


def parse_zellij(text):
    lines=[line for line in text.splitlines() if not line.startswith("//")]
    assert lines[:2]==["themes {","    post_apollo_review {"] and lines[-2:]==["    }","}"]
    rows={}
    for line in lines[2:-2]:
        match=re.fullmatch(r'        ([a-z]+) "(#[0-9A-F]{6})"',line)
        assert match,line
        key,value=match.groups();assert key not in rows
        rows["themes.post_apollo_review."+key]=value
    return rows


def parse_btop(text):
    rows={}
    for line in text.splitlines():
        if not line or line.startswith("#"):continue
        match=re.fullmatch(r'theme\[([a-z0-9_]+)\]="((?:#[0-9A-F]{6})?)"',line)
        assert match,line
        key,value=match.groups();assert key not in rows
        rows["theme."+key]=value
    return rows


class ConsumerPreview(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="terminal-consumer-preview-")
        self.addCleanup(tmp.cleanup)
        self.data=Path(tmp.name)/"data";self.data.mkdir()
        self.env=patch.dict(os.environ,{"XDG_DATA_HOME":str(self.data)})
        self.env.start();self.addCleanup(self.env.stop)
        self.store=self.data/"post-apollo"/"hologram"
        self.factory=owner.loadout_contract.factory_document(owner)
        self.factory_ref=owner.reference(owner.LOADOUT_DOMAIN,self.factory)

    def files(self):
        return {str(p.relative_to(self.data)):p.read_bytes() for p in self.data.rglob("*") if p.is_file()}

    def save_starter(self,source,shared,name="Synthetic terminal palette"):
        expected=archive.run({"operation":"read"})["snapshot"]["archiveReceipt"]
        return archive.run({"operation":"save-loadout-starter","displayName":name,
            "sourceRef":source,"sharedLook":shared,"expected":expected})

    def assert_recipe(self,result,doc,ref,target):
        self.assertEqual(result["kind"],"hologram-consumer-preview")
        self.assertEqual(result["sourceRef"],ref)
        self.assertEqual(result["targetFamily"],target)
        self.assertEqual(result["coverage"],"palette-only")
        self.assertFalse(result["canApply"] or result["activeEligible"])
        self.assertTrue(result["reviewRequired"])
        self.assertEqual(len(result["artifacts"]),1)
        art=result["artifacts"][0]
        self.assertEqual(art["sha256"],hashlib.sha256(art["text"].encode()).hexdigest())
        self.assertNotIn("include ",art["text"])
        self.assertNotIn("shell ",art["text"])
        self.assertNotIn("font_size ",art["text"])
        parsed={"pretty-kitty":parse_kitty,"zellij":parse_zellij,"btop":parse_btop}[target](art["text"])
        palette=common.palette_for(doc,ref)
        expected={row["property"]:row["value"] for row in result["semanticMappings"]}
        self.assertEqual({k:v for k,v in parsed.items() if v},expected)
        self.assertTrue(all(row["value"]==palette[row["role"]] for row in result["semanticMappings"]))
        return parsed

    def test_builtin_original_exact_read_and_native_grammar_roundtrip(self):
        self.assertFalse(self.store.exists())
        for target in adapter.TARGETS:
            result=adapter.read_preview(str(self.store),self.factory_ref,target)
            parsed=self.assert_recipe(result,self.factory,self.factory_ref,target)
            if target=="pretty-kitty":
                self.assertEqual(parsed["background"],"#1B0623")
                self.assertEqual(parsed["color1"],"#D16041")
                self.assertFalse(any(f"color{i}" in parsed for i in range(8,16)))
            if target=="zellij":
                self.assertEqual(parsed["themes.post_apollo_review.red"],"#D16041")
                self.assertNotIn("theme \"post_apollo_review\"",result["artifacts"][0]["text"])
            if target=="btop":
                self.assertEqual(parsed["theme.main_bg"],"")
                self.assertEqual(parsed["theme.cpu_box"],"#ED981A")
                self.assertEqual(parsed["theme.mem_box"],"#C74EC7")
                self.assertEqual(parsed["theme.net_box"],"#55CFCA")
                self.assertEqual({k for k,v in parsed.items() if not v},
                                 {"theme."+key for key in adapter.BTOP_EMPTY})
            self.assertFalse(self.store.exists())

    def test_actual_saved_revision_projects_changed_roles_without_writes(self):
        shared=copy.deepcopy(self.factory["sharedLook"])
        shared["sections"]["color"]["document"]["palette"]["red"]="#A13245"
        shared["sections"]["color"]["document"]["palette"]["orange"]="#DDAA33"
        saved=self.save_starter(self.factory_ref,shared)
        ref=saved["published"];doc=saved["document"]
        before=self.files()
        for target in adapter.TARGETS:
            result=adapter.read_preview(str(self.store),ref,target)
            parsed=self.assert_recipe(result,doc,ref,target)
            key={"pretty-kitty":"color1","zellij":"themes.post_apollo_review.red","btop":"theme.cpu_end"}[target]
            self.assertEqual(parsed[key],"#A13245")
            if target=="btop":self.assertEqual(parsed["theme.cpu_box"],"#DDAA33")
        self.assertEqual(before,self.files())
        state=owner.run(str(self.store),{"operation":"state"})["state"]
        self.assertEqual(state["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
        changed=copy.deepcopy(doc["sharedLook"])
        changed["sections"]["color"]["document"]["palette"]["red"]="#B32244"
        later=self.save_starter(ref,changed)
        self.assertGreater(later["published"]["revision"],ref["revision"])
        before=self.files()
        with self.assertRaisesRegex(owner.Rejected,"STALE_SOURCE"):
            adapter.read_preview(str(self.store),ref,"pretty-kitty")
        self.assertEqual(before,self.files())

    def test_exact_bundled_loadout_and_no_archive_bootstrap(self):
        # Packaged factory v4 selection resolves through existing catalog.
        for row in owner.factory_catalog.entries(owner):
            ref=row["ref"]
            doc=common.open_loadout(str(self.store),ref)
            for target in adapter.TARGETS:
                self.assert_recipe(adapter.read_preview(str(self.store),ref,target),doc,ref,target)
        self.assertFalse(self.store.exists())

    def test_reject_forged_source_unsupported_target_and_artifact_path(self):
        tampered=copy.deepcopy(self.factory)
        tampered["sharedLook"]["sections"]["color"]["document"]["palette"]["red"]="#000000"
        with self.assertRaisesRegex(owner.Rejected,"PROFILE_REFERENCE_CHANGED"):
            adapter.preview(tampered,self.factory_ref,"pretty-kitty")
        with self.assertRaises(owner.Rejected):
            adapter.preview(self.factory,self.factory_ref,"unknown-target")
        with self.assertRaises(owner.Rejected):
            common.artifact("../escape.conf","text/plain","x")
        with self.assertRaises(owner.Rejected):
            common.palette_for({},self.factory_ref)
        self.assertFalse(self.store.exists())

    def test_cli_outputs_only_preview_and_no_implicit_apply(self):
        cmd=[sys.executable,"-B",str(ROOT/"scripts/hologram/terminal_consumer_preview.py"),
             "--store",str(self.store),"--ref",json.dumps(self.factory_ref),"--target","pretty-kitty"]
        result=json.loads(subprocess.check_output(cmd,text=True,timeout=10))
        self.assert_recipe(result,self.factory,self.factory_ref,"pretty-kitty")
        self.assertFalse(self.store.exists())

    def test_low_contrast_never_silently_changes_operator_palette(self):
        shared=copy.deepcopy(self.factory["sharedLook"])
        palette=shared["sections"]["color"]["document"]["palette"]
        palette["white"]=palette["black"]
        saved=self.save_starter(self.factory_ref,shared)
        result=adapter.read_preview(str(self.store),saved["published"],"pretty-kitty")
        parsed=parse_kitty(result["artifacts"][0]["text"])
        self.assertEqual(parsed["foreground"],parsed["background"])
        self.assertTrue(any(v.startswith("contrast-review-required:terminal-text") for v in result["omissions"]))
        self.assertFalse(result["canApply"])


if __name__=="__main__":
    unittest.main()
