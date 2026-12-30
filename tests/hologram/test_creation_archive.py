#!/usr/bin/env python3
"""Hologram runtime archive adapter, isolated disposable XDG roots only."""
import copy
import os
from pathlib import Path
import sys
import json
import subprocess
import fcntl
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
    def test_missing_factory_does_not_hide_existing_user_archive(self):
        original=archive.run(self.request())
        with patch.object(owner.look_contract,"SEED",Path(self.temp.name)/"missing-factory.json"):
            snapshot=self.read()
            self.assertEqual(snapshot["factoryStatus"],"unavailable")
            self.assertEqual(snapshot["factoryLoadouts"],[])
            self.assertEqual(snapshot["userStatus"],"ready")
            self.assertEqual(snapshot["user"][0]["ref"],original["published"])
            new=archive.run(self.request(id="another-preset"))
            self.assertEqual(new["snapshot"]["userStatus"],"ready")
            self.assertEqual(len(new["snapshot"]["user"]),2)
        self.assertEqual(self.read()["factoryStatus"],"ready")
        self.assertTrue(any(row["id"]=="original-post-apollo-loadout" for row in self.read()["factoryLoadouts"]))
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
    def lock_only(self):
        self.path.mkdir(parents=True,mode=0o700)
        lock=self.path/"owner.lock"
        fd=os.open(lock,os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600);os.close(fd)
        return lock
    def test_interrupted_bootstrap_lock_only_explicit_save_restart(self):
        lock=self.lock_only();inode=lock.stat().st_ino
        before=self.read()
        self.assertEqual((before["userStatus"],before["archiveReason"],before["archiveReceipt"]),
                         ("empty","BOOTSTRAP_PENDING",None))
        self.assertEqual(list(self.path.iterdir()),[lock])
        with lock.open("r+b") as held:
            fcntl.flock(held,fcntl.LOCK_EX|fcntl.LOCK_NB)
            self.assertEqual(self.read()["archiveReason"],"OWNER_BUSY")
        self.assertEqual(list(self.path.iterdir()),[lock])
        with self.assertRaises(owner.Rejected):archive.run(self.request(id="../escape"))
        self.assertEqual(list(self.path.iterdir()),[lock])
        request=self.request()
        result=json.loads(subprocess.check_output([sys.executable,"-B",str(ROOT/"scripts/hologram/creation_archive.py")],
                          input=json.dumps(request)+"\n",text=True))
        self.assertTrue(result["ok"])
        self.assertEqual(lock.stat().st_ino,inode)
        reopened=json.loads(subprocess.check_output([sys.executable,"-B",str(ROOT/"scripts/hologram/creation_archive.py")],
                           input='{"operation":"read"}\n',text=True))["snapshot"]
        self.assertEqual(reopened["userStatus"],"ready")
        self.assertEqual(reopened["user"][0]["document"]["palette"],self.draft["palette"])
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(request)
    def test_empty_known_mkdir_prefix_can_resume_but_existing_damage_cannot(self):
        self.lock_only()
        (self.path/"profiles/colors").mkdir(parents=True,mode=0o700)
        (self.path/"profiles").chmod(0o700)
        self.assertEqual(self.read()["archiveReason"],"BOOTSTRAP_PENDING")
        result=archive.run(self.request())
        state=self.path/"state.json";raw=state.read_bytes()
        ref=result["published"]
        package=self.path/"profiles/colors"/ref["id"]/owner.package_name(ref)
        package.unlink() # disposable fixture: missing admitted package
        self.assertEqual(self.read()["archiveReason"],"MISSING_PACKAGE")
        self.assertEqual(self.read()["userStatus"],"unavailable")
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(self.request())
        self.assertEqual(state.read_bytes(),raw);self.assertFalse(package.exists())
    def test_unknown_entries_and_orphan_files_never_admitted(self):
        lock=self.lock_only()
        marker=self.path/"unexpected"
        marker.write_bytes(b"keep")
        self.assertEqual(self.read()["userStatus"],"unavailable")
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(self.request())
        self.assertEqual(marker.read_bytes(),b"keep");self.assertFalse((self.path/"state.json").exists())
        marker.unlink()
        profile=self.path/"profiles/colors"
        profile.mkdir(parents=True,mode=0o700);profile.parent.chmod(0o700)
        orphan=profile/"orphan.json";orphan.write_bytes(b"keep")
        self.assertEqual(self.read()["userStatus"],"unavailable")
        with self.assertRaisesRegex(owner.Rejected,"STALE_STATE"):archive.run(self.request())
        self.assertEqual(orphan.read_bytes(),b"keep");self.assertFalse((self.path/"state.json").exists())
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
