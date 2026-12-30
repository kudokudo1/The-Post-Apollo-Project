#!/usr/bin/env python3
"""Actual enrolled history: two exact generations and original-attempt HOLD."""
import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/notes"))
import json_writer_authority as owner
import pc_destination_enrollment as enrollment
import pc_backup_history as history
import local_backup_destination_review as destination
DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic","body":"First","revision":1,"createdAtMs":1,
     "updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}
class History(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory(dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name).resolve()
        self.notes=self.root/"owner";self.notes.mkdir(mode=0o700)
        self.pc=self.root/"pc";self.pc.mkdir(mode=0o700)
        self.h=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(DOC))["sourceHash"]
        p=enrollment.prepare(self.notes,self.h,destination.review_directory(self.notes,str(self.pc),0),owner)
        self.enrolled=enrollment.enroll(self.notes,self.h,{**p,"confirmed":True},owner)["receiptSha256"]
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def prepare(self):
        before=self.files()
        p=history.prepare(self.notes,self.h,self.enrolled,owner)
        self.assertEqual(before,self.files())
        return {**p,"confirmed":True}
    def inspect(self,g=None):
        frame={"id":"1","op":"pc_history_status","expected":self.h,"source":g}
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        return json.loads(child.stdout)["data"]
    def edit(self):
        doc=copy.deepcopy(DOC);doc["notes"][0].update(body="Second",revision=2,updatedAtMs=2)
        self.h=owner.save(self.notes,self.h,json.dumps(doc))["sourceHash"]
    def test_two_generations_previous_and_restart(self):
        self.assertEqual(self.inspect()["status"],"EMPTY")
        before=self.files();first=self.prepare()
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,{**first,"confirmed":False},owner)
        self.assertEqual(before,self.files())
        x=history.capture(self.notes,self.h,first,owner)
        self.assertEqual(x["receiptSha256"],first["expectedReceiptSha256"])
        self.assertEqual(x["sequence"],1)
        saved=self.files()
        self.edit()
        second=self.prepare()
        self.assertEqual(second["plan"]["previousReceiptSha256"],x["receiptSha256"])
        y=history.capture(self.notes,self.h,second,owner)
        self.assertEqual(y["sequence"],2)
        self.assertEqual(self.inspect(1),{**x,"count":2})
        self.assertEqual(self.inspect(2),y)
        self.assertEqual(self.inspect(),y)
        after=self.files()
        self.assertEqual({k:after[k] for k in saved if k!="owner/"+owner.SOURCE},{k:v for k,v in saved.items() if k!="owner/"+owner.SOURCE})
        self.assertNotEqual(first["plan"]["snapshotSha256"],second["plan"]["snapshotSha256"])
        for p in (first["plan"],second["plan"]):
            artifact=self.pc/p["generation"]/history.SNAPSHOT
            self.assertEqual(artifact.stat().st_mode&0o777,0o600)
            self.assertEqual(owner.digest(artifact.read_bytes()),p["snapshotSha256"])
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,second,owner)
        self.assertFalse(y["canRestore"] or y["canDelete"])
    def test_stale_source(self):
        p=self.prepare();self.edit();before=self.files()
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,p,owner)
        self.assertEqual(self.files(),before)
        self.assertEqual(self.inspect()["status"],"EMPTY")
    def test_replaced_destination(self):
        p=self.prepare();held=self.root/"held";self.pc.rename(held);self.pc.mkdir(mode=0o700)
        replacement=self.pc/enrollment.MARKER
        replacement.write_bytes((held/enrollment.MARKER).read_bytes());replacement.chmod(0o600)
        before=self.files()
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,p,owner)
        self.assertEqual(self.files(),before)
        self.assertEqual(self.inspect()["status"],"HOLD")
    def test_space_rejection_before_original(self):
        p=self.prepare();before=self.files()
        real=owner.sibling
        def sibling(name):
            module=real(name)
            if name=="local_backup_destination_review":
                old=module.verify_directory_fd
                def insufficient(path,fd,needed):
                    if needed>0:raise owner.Rejected("DESTINATION_SPACE_INSUFFICIENT")
                    return old(path,fd,needed)
                module.verify_directory_fd=insufficient
            return module
        with patch.object(owner,"sibling",side_effect=sibling):
            with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,p,owner)
        self.assertEqual(self.files(),before)
        self.assertEqual(self.inspect()["status"],"EMPTY")
    def interrupt(self,phase):
        p=self.prepare()
        def stop(at):
            if at==phase:raise RuntimeError("synthetic loss")
        with self.assertRaises(RuntimeError):history.capture(self.notes,self.h,p,owner,stop)
        before=self.files()
        self.assertEqual(self.inspect()["status"],"HOLD")
        with self.assertRaises(owner.Rejected):history.prepare(self.notes,self.h,self.enrolled,owner)
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,p,owner)
        self.assertEqual(self.files(),before)
        self.assertTrue((self.notes/history.REGISTRY/(p["plan"]["generation"]+".attempt")).is_file())
        self.assertFalse((self.notes/history.REGISTRY/(p["plan"]["generation"]+".receipt")).exists())
    def test_interrupted_attempt(self):self.interrupt("attempt")
    def test_interrupted_artifact(self):self.interrupt("artifact")
    def test_interrupted_readback(self):self.interrupt("readback")
    def test_receipt_committed_lost_response(self):
        p=self.prepare()
        def stop(at):
            if at=="receipt":raise RuntimeError("lost response")
        with self.assertRaises(RuntimeError):history.capture(self.notes,self.h,p,owner,stop)
        r=self.inspect()
        self.assertEqual(r["receiptSha256"],p["expectedReceiptSha256"])
        with self.assertRaises(owner.Rejected):history.capture(self.notes,self.h,p,owner)
    def test_changed_artifact_hold(self):
        p=self.prepare();history.capture(self.notes,self.h,p,owner)
        (self.pc/p["plan"]["generation"]/history.SNAPSHOT).write_bytes(b"damaged")
        before=self.files()
        self.assertEqual(self.inspect()["status"],"HOLD")
        with self.assertRaises(owner.Rejected):history.prepare(self.notes,self.h,self.enrolled,owner)
        self.assertEqual(before,self.files())

if __name__=="__main__":unittest.main()
