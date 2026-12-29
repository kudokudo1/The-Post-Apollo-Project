#!/usr/bin/env python3
"""Hologram runtime archive adapter, isolated disposable XDG roots only."""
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

class ArchiveTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.base=Path(self.temp.name)/"data";self.base.mkdir()
        self.env=patch.dict(os.environ,{"XDG_DATA_HOME":str(self.base)})
        self.env.start()
        self.path=self.base/"post-apollo"/"hologram"
        self.draft=owner.seed_palette(2)
        self.draft["id"]="creation-station-draft"
        self.draft["palette"]["blue"]="#123456"
    def tearDown(self):
        self.env.stop();self.temp.cleanup()
    def read(self):
        return archive.run({"operation":"read"})["snapshot"]
    def request(self,**changes):
        return {"operation":"save","id":"new-preset","draft":self.draft,
                "sourceKind":"original","sourceRef":None,"extraCount":0,
                "expected":self.read()["archiveReceipt"],**changes}
    def test_read_no_creation_and_invalid_refusal(self):
        self.assertEqual(self.read()["userStatus"],"empty")
        for changes in ({"sourceKind":"bundled"},{"sourceKind":"picture"},{"extraCount":1},
                        {"id":"../escape"},{"id":owner.ORIGINAL}):
            with self.assertRaises(owner.Rejected):archive.run(self.request(**changes))
            self.assertFalse(self.path.exists())
    def test_save_as_revision_and_stale_rejection(self):
        before=self.request()
        one=archive.run(before)
        self.assertEqual(one["document"]["palette"],self.draft["palette"])
        self.assertEqual(one["published"]["revision"],1)
        self.assertEqual(self.read()["user"][0]["document"],one["document"])
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(before)
        with self.assertRaisesRegex(owner.Rejected,"PRESET_EXISTS"):archive.run(self.request())
        stale=self.request(sourceKind="user",sourceRef=one["published"],draft=one["document"])
        changed=copy.deepcopy(one["document"]);changed["palette"]["red"]="#654321"
        two=archive.run(self.request(sourceKind="user",sourceRef=one["published"],draft=changed))
        self.assertEqual(two["published"]["revision"],2)
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(stale)
        with self.assertRaisesRegex(owner.Rejected,"STALE_SOURCE"):
            archive.run(self.request(id="copy",sourceKind="user",sourceRef=one["published"],draft=changed))
        copied=archive.run(self.request(id="copy",sourceKind="user",sourceRef=two["published"],draft=two["document"]))
        self.assertEqual(copied["document"]["palette"],two["document"]["palette"])
        self.assertEqual(copied["published"]["revision"],1)
        state=owner.run(str(self.path),{"operation":"state"})["state"]
        self.assertEqual(state["activeAppearance"],owner.reference("appearance",owner.original_appearance()))
        self.assertIsNone(state["previousAppearance"])
        self.assertEqual(len(self.read()["user"]),2)
    def test_symlink_and_unsafe_existing_root_refused(self):
        outside=Path(self.temp.name)/"outside";outside.mkdir()
        (self.base/"post-apollo").symlink_to(outside,target_is_directory=True)
        self.assertEqual(self.read()["userStatus"],"unavailable")
        with self.assertRaises(OSError):archive.run(self.request())
        self.assertEqual(list(outside.iterdir()),[])
        (self.base/"post-apollo").unlink()
        self.path.mkdir(parents=True,mode=0o700)
        (self.path/"unowned").write_text("marker")
        self.assertEqual(self.read()["userStatus"],"unavailable")
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(self.request())
        self.assertEqual(list(self.path.iterdir()),[self.path/"unowned"])

if __name__=="__main__":unittest.main()
