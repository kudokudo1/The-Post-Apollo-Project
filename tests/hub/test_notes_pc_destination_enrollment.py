#!/usr/bin/env python3
"""Actual canonical enrollment: exact consent, failure and restart custody."""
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
import pc_destination_enrollment as e
import local_backup_destination_review as d

DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic","body":"Synthetic only","revision":1,
     "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}

class Enrollment(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name).resolve()
        self.notes=self.root/"owner";self.notes.mkdir(mode=0o700)
        self.pc=self.root/"pc";self.pc.mkdir(mode=0o700)
        self.hash=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(DOC))["sourceHash"]
        self.directory=d.review_directory(self.notes,str(self.pc),0)
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def plan(self):
        before=self.files()
        p=e.prepare(self.notes,self.hash,self.directory,owner)
        self.assertEqual(before,self.files())
        return {**p,"confirmed":True}
    def report(self):
        frame={"id":"1","op":"pc_enrollment_status","expected":self.hash,"source":None}
        reply=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        return json.loads(reply.stdout)["data"]
    def test_success_immutable_status_after_note_edit(self):
        p=self.plan()
        before=self.files()
        for bad in ({**p,"confirmed":False},{**p,"planSha256":"0"*64}):
            with self.assertRaises(owner.Rejected):e.enroll(self.notes,self.hash,bad,owner)
        self.assertEqual(before,self.files())
        self.assertEqual(e.enroll(self.notes,self.hash,p,owner)["status"],"ENROLLED")
        after=self.files()
        self.assertEqual(set(after)-set(before),{"owner/"+e.ATTEMPT,"owner/"+e.RECEIPT,"pc/"+e.MARKER})
        self.assertEqual({k:after[k] for k in before},before)
        for f in (self.notes/e.ATTEMPT,self.notes/e.RECEIPT,self.pc/e.MARKER):
            self.assertEqual(f.stat().st_mode&0o777,0o600)
        self.assertNotIn(b"Synthetic",after["pc/"+e.MARKER])
        self.assertNotIn(str(self.pc).encode(),after["pc/"+e.MARKER])
        with self.assertRaises(owner.Rejected):e.enroll(self.notes,self.hash,p,owner)
        new=copy.deepcopy(DOC);new["notes"][0].update(body="New synthetic",revision=2,updatedAtMs=2)
        self.hash=owner.save(self.notes,self.hash,json.dumps(new))["sourceHash"]
        report=self.report()
        self.assertEqual(report["status"],"ENROLLED")
        self.assertFalse(any(report[k] for k in ("canCapture","canRestore","canDelete")))
        self.assertEqual(report["receiptSha256"],owner.digest(after["owner/"+e.RECEIPT]))
    def test_stale_scope_and_directory(self):
        p=self.plan()
        held=self.root/"held";self.pc.rename(held);self.pc.mkdir(mode=0o700)
        with self.assertRaises(owner.Rejected):e.enroll(self.notes,self.hash,p,owner)
        self.assertEqual(self.report()["status"],"NOT_ENROLLED")
        self.assertFalse(list(self.pc.iterdir()))
        self.directory=d.review_directory(self.notes,str(self.pc),0);p=self.plan()
        changed=copy.deepcopy(DOC);changed["notes"][0].update(body="Changed",revision=2,updatedAtMs=2)
        owner.save(self.notes,self.hash,json.dumps(changed))
        with self.assertRaises(owner.Rejected):e.enroll(self.notes,self.hash,p,owner)
        self.assertEqual(self.report()["status"],"NOT_ENROLLED")
    def interrupted(self,phase):
        p=self.plan()
        def checkpoint(at):
            if at==phase:raise RuntimeError("synthetic interruption")
        with self.assertRaises(RuntimeError):e.enroll(self.notes,self.hash,p,owner,checkpoint)
        before=self.files()
        self.assertEqual(self.report()["status"],"HOLD")
        with self.assertRaises(owner.Rejected):e.enroll(self.notes,self.hash,p,owner)
        with self.assertRaises(owner.Rejected):e.prepare(self.notes,self.hash,self.directory,owner)
        self.assertEqual(before,self.files())
        self.assertTrue((self.notes/e.ATTEMPT).is_file())
        self.assertFalse((self.notes/e.RECEIPT).exists())
        self.assertEqual((self.pc/e.MARKER).exists(),phase=="marker")
    def test_interrupted_after_original_attempt(self):self.interrupted("attempt")
    def test_interrupted_after_external_marker(self):self.interrupted("marker")
    def test_existing_marker_is_not_adopted(self):
        (self.pc/e.MARKER).write_bytes(b"other owner")
        before=self.files()
        with self.assertRaises(owner.Rejected):self.plan()
        self.assertEqual(self.report()["status"],"NOT_ENROLLED")
        self.assertEqual(self.files(),before)
    def test_replaced_enrolled_directory_is_hold(self):
        p=self.plan();e.enroll(self.notes,self.hash,p,owner)
        held=self.root/"held";self.pc.rename(held);self.pc.mkdir(mode=0o700)
        (self.pc/e.MARKER).write_bytes((held/e.MARKER).read_bytes())
        os.chmod(self.pc/e.MARKER,0o600)
        self.assertEqual(self.report()["status"],"HOLD")
        self.assertFalse((self.pc/"snapshot.json").exists())

if __name__=="__main__":unittest.main()
