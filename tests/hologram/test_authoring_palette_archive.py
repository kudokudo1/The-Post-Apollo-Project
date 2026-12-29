#!/usr/bin/env python3
"""Exact, active-ineligible authoring revisions under the existing Hologram owner."""
import copy
import hashlib
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_archive as archive
import profile_store_candidate as owner
import theme_catalog_candidate as bundled

class Authoring(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.base=Path(self.temp.name)/"data";self.base.mkdir()
        self.env=patch.dict(os.environ,{"XDG_DATA_HOME":str(self.base)});self.env.start()
        self.path=self.base/"post-apollo"/"hologram"
        self.semantic=owner.seed_palette(2);self.semantic["id"]="creation-station-draft"
        self.doc={"version":1,"id":"creation-station-draft","revision":0,"semanticDraft":self.semantic,
                  "source":{"kind":"original","name":"Original Post Apollo","receipt":None},
                  "swatches":[{"id":"custom-7","hex":"#123456","label":"My color"},{"id":"custom-3","hex":"#ABCDEF"}],
                  "nextCustomSwatch":8}
    def tearDown(self):
        self.env.stop();self.temp.cleanup()
    def read(self):
        return archive.run({"operation":"read"})["snapshot"]
    def save(self,doc=None,target="draft-preset",source=None,expected="current"):
        return archive.run({"operation":"save-authoring","id":target,"draft":doc or self.doc,
                            "sourceRef":source,"expected":self.read()["archiveReceipt"] if expected=="current" else expected})
    def test_explicit_upgrade_preserves_format1_and_active_seed(self):
        # Canonical first Save creates the old format unchanged.
        canonical=archive.run({"operation":"save","id":"eligible","draft":self.semantic,"sourceKind":"original",
                               "sourceRef":None,"extraCount":0,"expected":None})
        state_file=self.path/"state.json"
        before=state_file.read_bytes()
        self.assertEqual(owner.parse(before,owner.MAX_STATE)["format"],1)
        receipt=self.read()["archiveReceipt"];self.assertEqual(state_file.read_bytes(),before)
        invalid=copy.deepcopy(self.doc);invalid["swatches"][1]["id"]="custom-7"
        with self.assertRaisesRegex(owner.Rejected,"INVALID_AUTHORING_SWATCHES"):self.save(invalid)
        self.assertEqual(state_file.read_bytes(),before)
        first=self.save()
        state=owner.run(str(self.path),{"operation":"state"})["state"]
        self.assertEqual(state["format"],2)
        self.assertEqual(state["profiles"]["colors"]["eligible"],[canonical["published"]])
        self.assertEqual(state["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
        self.assertEqual(state["previousAppearance"],None)
        self.assertEqual(first["document"]["swatches"],self.doc["swatches"])
        self.assertEqual(first["document"]["source"],self.doc["source"])
        self.assertEqual(first["document"]["nextCustomSwatch"],8)
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):self.save(expected=receipt)
        with self.assertRaisesRegex(owner.Rejected,"PRESET_EXISTS"):self.save(target="eligible")
        with self.assertRaisesRegex(owner.Rejected,"PRESET_EXISTS"):self.save()
        changed=copy.deepcopy(first["document"]);changed["swatches"][0]["hex"]="#FFFFFF"
        second=self.save(changed,source=first["published"])
        self.assertEqual(second["published"]["revision"],2)
        self.assertEqual(owner.run(str(self.path),{"operation":"open","ref":first["published"]})["document"],first["document"])
        with self.assertRaisesRegex(owner.Rejected,"STALE_SOURCE"):self.save(changed,target="copy",source=first["published"])
        copy_result=self.save(second["document"],target="copy",source=second["published"])
        self.assertEqual(copy_result["document"]["swatches"],second["document"]["swatches"])
        self.assertTrue(all(not entry["activeEligible"] for entry in self.read()["user"] if entry["kind"]=="authoring"))
        # Authoring cannot enter appearance's explicit colors ref slot.
        current=owner.run(str(self.path),{"operation":"state"})
        appearance={"version":1,"id":"bad","revision":0,"sections":{"color":second["published"]}}
        with self.assertRaisesRegex(owner.Rejected,"INVALID_COLOR_REFERENCE"):
            owner.run(str(self.path),{"operation":"publish","domain":"appearance","id":"bad","expectedRevision":None,
                "draft":appearance,"expectedGeneration":current["state"]["generation"],"expectedStateSha256":current["stateSha256"]})
        # canonical colors remain independently writable after format2.
        new=archive.run({"operation":"save","id":"eligible2","draft":self.semantic,"sourceKind":"original",
                        "sourceRef":None,"extraCount":0,"expected":self.read()["archiveReceipt"]})
        self.assertEqual(new["published"]["domain"],"colors")
        self.assertEqual(owner.run(str(self.path),{"operation":"state"})["state"]["format"],2)
    def test_added_swatches_keep_verified_source_and_exact_edited_ink(self):
        source=archive.run({"operation":"save","id":"source","draft":self.semantic,"sourceKind":"original",
                           "sourceRef":None,"extraCount":0,"expected":None})
        pinned=bundled.run({"operation":"inspect","id":"dracula-oss"})
        first_color=list(pinned["entry"]["swatches"].values())[0].upper()
        doc=copy.deepcopy(self.doc)
        doc["swatches"][0]["origin"]={"kind":"bundled","catalogId":"dracula-oss","catalogSha256":pinned["catalogSha256"],
            "entrySha256":pinned["entrySha256"],"swatchId":"source-0","hex":first_color}
        doc["swatches"][1]["label"]="Red";doc["swatches"][1]["origin"]={"kind":"user","ref":source["published"],
            "swatchId":"red","hex":self.semantic["palette"]["red"]}
        invalid=copy.deepcopy(doc);invalid["swatches"][0]["origin"]["hex"]="#FFFFFF"
        state_before=(self.path/"state.json").read_bytes()
        with self.assertRaisesRegex(owner.Rejected,"SWATCH_SOURCE_CHANGED"):self.save(invalid,target="invalid")
        self.assertEqual((self.path/"state.json").read_bytes(),state_before)
        saved=self.save(doc)
        self.assertEqual(saved["document"]["swatches"],doc["swatches"])
        updated=copy.deepcopy(saved["document"]);updated["swatches"][0]["hex"]="#FEDCBA"
        updated["swatches"].append({"id":"custom-8","hex":"#ABCDEF","label":"Copied","origin":{
            "kind":"authoring","ref":saved["published"],"swatchId":"custom-7","hex":"#123456"}})
        updated["nextCustomSwatch"]=9
        revised=self.save(updated,source=saved["published"])
        self.assertEqual(revised["document"]["swatches"],updated["swatches"])
        corrupted=copy.deepcopy(revised["document"]);del corrupted["swatches"][0]["origin"]
        with self.assertRaisesRegex(owner.Rejected,"SWATCH_ORIGIN_CHANGED"):self.save(corrupted,source=revised["published"])
        self.assertEqual(owner.run(str(self.path),{"operation":"open","ref":revised["published"]})["document"],revised["document"])

    def test_authoring_first_save_resumes_only_lock(self):
        self.path.mkdir(parents=True,mode=0o700)
        fd=os.open(self.path/"owner.lock",os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
        self.assertEqual(self.read()["archiveReason"],"BOOTSTRAP_PENDING")
        result=self.save()
        self.assertEqual(result["document"]["swatches"],self.doc["swatches"])
        self.assertEqual(self.read()["userStatus"],"ready")
    def test_exact_bundled_provenance_and_picture_reference(self):
        selected=bundled.run({"operation":"inspect","id":"dracula-oss"})
        receipt={"catalogId":"dracula-oss","catalogSha256":selected["catalogSha256"],"entrySha256":selected["entrySha256"],
                 "provenance":selected["provenance"]}
        doc=copy.deepcopy(self.doc);doc["source"]={"kind":"bundled","name":"Dracula","receipt":receipt}
        doc["swatches"]=[{"id":f"source-{i}","label":name,"hex":hex_.upper()}
                         for i,(name,hex_) in enumerate(selected["entry"]["swatches"].items())]
        doc["swatches"][0]["hex"]="#123456"
        doc["nextCustomSwatch"]=1
        result=self.save(doc,target="dracula-edit")
        self.assertEqual(result["document"]["source"]["receipt"],receipt)
        self.assertEqual(result["document"]["swatches"],doc["swatches"])
        altered=copy.deepcopy(doc);altered["source"]["receipt"]["entrySha256"]="a"*64
        with self.assertRaisesRegex(owner.Rejected,"CATALOG_SOURCE_CHANGED"):self.save(altered,target="bad")
        picture=copy.deepcopy(self.doc);picture["source"]={"kind":"picture","name":"Local Picture","receipt":{
            "kind":"hologram-picture-color-source-v1","generator":{"id":"local-rgb-histogram","version":1,"decoder":"Pillow","decoderVersion":"11.0"},
            "source":{"imageSha256":hashlib.sha256(b"synthetic image digest fixture").hexdigest(),"format":"PNG","width":4,"height":4,
                      "sampleWidth":4,"sampleHeight":4,"visibleSamples":16},"previewSha256":"b"*64}}
        picture["swatches"]=[{"id":"picture-s01","label":"PICTURE 1","hex":"#987654"}];picture["nextCustomSwatch"]=1
        saved=self.save(picture,target="picture-edit")
        self.assertEqual(saved["document"]["source"],picture["source"])
        bad=copy.deepcopy(picture);bad["source"]["receipt"]["path"]="/private/image"
        with self.assertRaisesRegex(owner.Rejected,"INVALID_PICTURE_RECEIPT"):self.save(bad,target="unsafe")
        self.assertEqual(owner.run(str(self.path),{"operation":"resolve"})["palette"],owner.seed_palette(2))

if __name__=="__main__":unittest.main()
