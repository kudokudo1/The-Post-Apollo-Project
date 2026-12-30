#!/usr/bin/env python3
"""Read-only exact generation recovery comparison through canonical owner CLI."""
import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/notes"))
import json_writer_authority as owner
import pc_destination_enrollment as enrollment
import pc_backup_history as history
import local_backup_destination_review as destination

def note(n,body,folder=None,rev=1):
    return {"id":"n"+str(n),"title":"Synthetic "+str(n),"body":body,"revision":rev,
            "createdAtMs":1,"updatedAtMs":rev,"folderId":folder,"favorite":False,"tags":[],"links":[]}
def folder(n):
    return {"id":"f"+str(n),"name":"Synthetic folder "+str(n),"parentId":None,"revision":1}
def svg(color):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="'+color+'"/></svg>').encode()

class RecoveryPreview(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name).resolve()
        self.notes=self.root/"owner";self.notes.mkdir(mode=0o700)
        self.pc=self.root/"pc";self.pc.mkdir(mode=0o700)
        initial={"version":4,"nextId":4,"nextFolderId":3,"folders":[folder(1),folder(2)],
                 "notes":[note(1,"first","f1"),note(2,"second","f2"),note(3,"unchanged","f1")]}
        self.h=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(initial))["sourceHash"]
        self.a=owner.import_attachment_candidate(self.notes,self.h,"svg",svg("#ff0000"))["ref"]
        initial["notes"][0].update(body="Private synthetic old "+self.a,revision=2,updatedAtMs=2)
        self.h=owner.save(self.notes,self.h,json.dumps(initial))["sourceHash"]
        self.initial=initial
        p=enrollment.prepare(self.notes,self.h,destination.review_directory(self.notes,str(self.pc),0),owner)
        self.enrolled=enrollment.enroll(self.notes,self.h,{**p,"confirmed":True},owner)["receiptSha256"]
        self.first=self.capture()
    def capture(self):
        p=history.prepare(self.notes,self.h,self.enrolled,owner)
        return history.capture(self.notes,self.h,{**p,"confirmed":True},owner)
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def selection(self,r=None):
        r=r or self.first
        return {"generation":r["generation"],"receiptSha256":r["receiptSha256"],"enrollmentReceiptSha256":self.enrolled}
    def preview(self,selection=None,expected=None):
        frame={"id":"1","op":"pc_recovery_preview","expected":expected or self.h,"source":selection or self.selection()}
        before=self.files()
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        self.assertEqual(before,self.files())
        data=json.loads(child.stdout)["data"]
        self.assertFalse(data["canRestore"] or data["canWrite"] or data["canDelete"])
        self.assertNotIn("Private synthetic",child.stdout)
        self.assertNotIn(self.a,child.stdout)
        self.assertNotIn(str(self.pc),child.stdout)
        return data
    def test_exact_initial_then_historical_with_assets(self):
        r=self.preview();self.assertEqual(r["status"],"VERIFIED_PREVIEW")
        self.assertTrue(r["comparison"]["snapshotExact"])
        b=owner.import_attachment_candidate(self.notes,self.h,"svg",svg("#00ff00"))["ref"]
        changed={"version":4,"nextId":5,"nextFolderId":4,"folders":[folder(1),folder(3)],
                 "notes":[self.initial["notes"][2],note(1,"Private synthetic changed "+b,"f1",3),note(4,"new","f3")]}
        self.h=owner.save(self.notes,self.h,json.dumps(changed))["sourceHash"]
        r=self.preview()
        self.assertEqual(r["status"],"VERIFIED_PREVIEW")
        c=r["comparison"]
        self.assertEqual(c["notes"],{"current":3,"backup":3,"currentOnly":1,"backupOnly":1,"changed":1,"same":1})
        self.assertEqual(c["folders"],{"current":2,"backup":2,"currentOnly":1,"backupOnly":1,"changed":0,"same":1})
        self.assertEqual(c["assets"],{"current":2,"backup":1,"currentOnly":1,"backupOnly":0,"changed":0,"same":1})
        self.assertFalse(c["sourceExact"] or c["assetInventoryExact"] or c["snapshotExact"])
        self.assertTrue(c["ownerPolicyExact"] and c["allocationChanged"] and c["noteOrderChanged"])
        self.assertEqual(c["currentReferences"],1);self.assertEqual(c["backupReferences"],1)
        self.assertGreater(c["currentAssetBytes"],c["backupAssetBytes"])
        newer=self.capture()
        self.assertTrue(self.preview(self.selection(newer))["comparison"]["snapshotExact"])
        self.assertFalse(self.preview()["comparison"]["snapshotExact"])
    def test_wrong_receipt_and_stale_source_hold(self):
        for k,v in (("receiptSha256","0"*64),("enrollmentReceiptSha256","0"*64),("generation","g-000000000099-"+"a"*32)):
            r=self.preview({**self.selection(),k:v})
            self.assertEqual(r["status"],"HOLD");self.assertIsNone(r["comparison"])
        self.assertEqual(self.preview(expected="0"*64)["status"],"HOLD")
    def test_corrupted_selected_artifact_hold(self):
        path=self.pc/self.first["generation"]/history.SNAPSHOT
        path.write_bytes(path.read_bytes()[:-1]+b" ")
        self.assertEqual(self.preview()["status"],"HOLD")
    def test_corrupt_current_asset_hold(self):
        (self.notes/"assets"/self.a[6:]).write_bytes(b"damaged")
        self.assertEqual(self.preview()["status"],"HOLD")
    def test_substituted_directory_hold(self):
        held=self.root/"held";self.pc.rename(held);self.pc.mkdir(mode=0o700)
        marker=self.pc/enrollment.MARKER
        marker.write_bytes((held/enrollment.MARKER).read_bytes());marker.chmod(0o600)
        self.assertEqual(self.preview()["status"],"HOLD")
    def test_wrong_owner_receipt_hold(self):
        path=self.notes/history.REGISTRY/(self.first["generation"]+".receipt")
        path.write_bytes(path.read_bytes()[:-1]+b" ")
        self.assertEqual(self.preview()["status"],"HOLD")

if __name__=="__main__":unittest.main()
