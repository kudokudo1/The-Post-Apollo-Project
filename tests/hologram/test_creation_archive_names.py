#!/usr/bin/env python3
"""Named Save metadata, collision-safe IDs and first-run XDG custody."""
import copy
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

class Names(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.base=Path(self.temp.name)/"new"/"data"  # deliberately absent
        self.path=self.base/"post-apollo"/"hologram"
        self.env=patch.dict(os.environ,{"XDG_DATA_HOME":str(self.base)});self.env.start()
        self.draft=owner.seed_palette(2)
        self.draft["id"]="creation-station-draft"
    def tearDown(self):
        self.env.stop();self.temp.cleanup()
    def read(self):
        return archive.run({"operation":"read"})["snapshot"]
    def named(self,title,*,draft=None,source=None):
        return archive.run({"operation":"save","displayName":title,
            "draft":draft or self.draft,"sourceKind":"user" if source else "original",
            "sourceRef":source,"extraCount":0,"expected":self.read()["archiveReceipt"]})
    def test_original_full_name_fresh_base_and_revision(self):
        self.assertEqual(self.read()["userStatus"],"empty");self.assertFalse(self.base.exists())
        for invalid in ("","   ","bad\nname","bad\u2028name","x"*97):
            with self.assertRaisesRegex(owner.Rejected,"INVALID_DISPLAY_NAME"):self.named(invalid)
            self.assertFalse(self.base.exists())
        first=self.named("Original Post Apollo")
        ref=first["published"]
        self.assertEqual(ref["id"],"original-post-apollo-2")
        self.assertEqual(first["displayName"],"Original Post Apollo")
        self.assertEqual(first["document"]["palette"],owner.seed_palette(2)["palette"])
        self.assertEqual(self.read()["user"][0]["name"],"Original Post Apollo")
        state=owner.run(str(self.path),{"operation":"state"})["state"]
        self.assertEqual(state["format"],3)
        self.assertEqual(state["displayNames"][ref["sha256"]],"Original Post Apollo")
        self.assertEqual(state["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
        with self.assertRaisesRegex(owner.Rejected,"NO_CHANGE"):
            self.named("Original Post Apollo",draft=first["document"],source=ref)
        changed=copy.deepcopy(first["document"]);changed["palette"]["blue"]="#123456"
        second=self.named("Original Post Apollo",draft=changed,source=ref)
        self.assertEqual(second["published"]["id"],ref["id"])
        self.assertEqual(second["published"]["revision"],2)
        copied=self.named("Post Apollo v2",draft=second["document"],source=second["published"])
        self.assertEqual(copied["published"]["id"],"post-apollo-v2")
        self.assertEqual(copied["displayName"],"Post Apollo v2")
        state=owner.run(str(self.path),{"operation":"state"})["state"]
        self.assertEqual(state["displayNames"][ref["sha256"]],"Original Post Apollo")
        self.assertEqual(state["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
    def test_slug_collision_and_unicode_preserve_human_name(self):
        one=self.named("My Colors")
        two=self.named("My-Colors")
        self.assertEqual((one["published"]["id"],two["published"]["id"]),("my-colors","my-colors-2"))
        self.assertEqual(two["displayName"],"My-Colors")
        with self.assertRaisesRegex(owner.Rejected,"PRESET_NAME_EXISTS"):self.named("MY COLORS")
        unique=self.named("星の色")
        self.assertEqual(unique["published"]["id"],"preset")
        self.assertEqual(unique["displayName"],"星の色")
        self.assertEqual({e["name"] for e in self.read()["user"]},{"My Colors","My-Colors","星の色"})
    def test_legacy_state_compatibility_and_named_authoring(self):
        legacy=archive.run({"operation":"save","id":"legacy","draft":self.draft,
            "sourceKind":"original","sourceRef":None,"extraCount":0,"expected":None})
        self.assertEqual(owner.run(str(self.path),{"operation":"state"})["state"]["format"],1)
        self.assertEqual(self.read()["user"][0]["name"],"legacy")
        auth={"version":1,"id":"creation-station-draft","revision":0,"semanticDraft":self.draft,
            "source":{"kind":"original","name":"Original Post Apollo","receipt":None},
            "swatches":[{"id":"custom-1","hex":"#123456"}],"nextCustomSwatch":2}
        record=archive.run({"operation":"save-authoring","displayName":"My Custom Art","draft":auth,
            "sourceRef":None,"expected":self.read()["archiveReceipt"]})
        self.assertEqual(record["displayName"],"My Custom Art")
        ref=record["published"]
        self.assertEqual(ref["domain"],"authoring-colors")
        self.assertEqual(owner.run(str(self.path),{"operation":"state"})["state"]["format"],3)
        state=owner.run(str(self.path),{"operation":"state"})
        # Historical exact-ID owner can revise a named profile and inherits its title.
        changed=copy.deepcopy(record["document"]);changed["swatches"][0]["hex"]="#ABCDEF"
        newer=owner.run(str(self.path),{"operation":"publish","domain":owner.AUTHORING_DOMAIN,
            "id":ref["id"],"expectedRevision":1,"draft":changed,
            "expectedGeneration":state["state"]["generation"],"expectedStateSha256":state["stateSha256"]})
        self.assertEqual(owner.display_name(newer["state"],newer["published"]),"My Custom Art")
        self.assertEqual({entry["name"] for entry in self.read()["user"]},{"legacy","My Custom Art"})
        self.assertEqual(owner.run(str(self.path),{"operation":"open","ref":legacy["published"]})["document"],legacy["document"])

if __name__=="__main__":unittest.main()
