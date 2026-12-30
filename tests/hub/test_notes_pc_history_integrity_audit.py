#!/usr/bin/env python3
"""Bounded actual archived-byte audit via canonical owner, synthetic only."""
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
DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic private","body":"Synthetic private contents","revision":1,
     "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}
class Audit(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name).resolve()
        self.notes=self.root/"owner";self.notes.mkdir(mode=0o700)
        self.pc=self.root/"pc";self.pc.mkdir(mode=0o700)
        self.h=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(DOC))["sourceHash"]
        svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="#ff0000"/></svg>'
        self.asset=owner.import_attachment_candidate(self.notes,self.h,"svg",svg)["ref"]
        p=enrollment.prepare(self.notes,self.h,destination.review_directory(self.notes,str(self.pc),0),owner)
        self.enrolled=enrollment.enroll(self.notes,self.h,{**p,"confirmed":True},owner)["receiptSha256"]
    def capture(self,n=1):
        rows=[]
        for _ in range(n):
            p=history.prepare(self.notes,self.h,self.enrolled,owner)
            rows.append(history.capture(self.notes,self.h,{**p,"confirmed":True},owner))
        return rows
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def audit(self,anchor=None,first=1,enrolled=None):
        frame={"id":"1","op":"pc_history_audit","expected":self.h,"source":{
            "enrollmentReceiptSha256":enrolled or self.enrolled,"anchor":anchor,"nextSequence":first}}
        before=self.files()
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        self.assertEqual(before,self.files())
        data=json.loads(child.stdout)["data"]
        self.assertFalse(data["canRestore"] or data["canWrite"] or data["canDelete"])
        self.assertNotIn("Synthetic private",child.stdout)
        self.assertNotIn(self.asset,child.stdout);self.assertNotIn(str(self.pc),child.stdout)
        return data
    def test_empty(self):
        r=self.audit();self.assertEqual(r["status"],"EMPTY")
        self.assertEqual(r["anchor"],{"count":0,"headReceiptSha256":"ABSENT"})
        self.assertEqual(r["results"],[]);self.assertIsNone(r["nextSequence"])
    def test_bounded_three_batches_and_exact_corruption(self):
        rows=self.capture(5)
        for index in (1,3):
            f=self.pc/rows[index]["generation"]/history.SNAPSHOT
            f.write_bytes(f.read_bytes()[:-1]+b" ")
        r=self.audit()
        self.assertEqual(r["status"],"BATCH");self.assertEqual(r["anchor"]["count"],5)
        self.assertEqual(r["nextSequence"],3)
        self.assertEqual([(x["sequence"],x["status"]) for x in r["results"]],[(1,"VERIFIED"),(2,"FAILED")])
        # Independent owner processes resume exact anchor; no previous
        # body, filename, hidden write or automatic continuation.
        t=self.audit(r["anchor"],r["nextSequence"])
        self.assertEqual(t["anchor"],r["anchor"]);self.assertEqual(t["nextSequence"],5)
        self.assertEqual([(x["sequence"],x["status"]) for x in t["results"]],[(3,"VERIFIED"),(4,"FAILED")])
        z=self.audit(t["anchor"],t["nextSequence"])
        self.assertEqual(z["nextSequence"],None)
        self.assertEqual([(x["sequence"],x["status"]) for x in z["results"]],[(5,"VERIFIED")])
        self.assertEqual(z["results"][0]["receiptSha256"],rows[-1]["receiptSha256"])
    def test_anchor_changed_by_new_generation(self):
        self.capture(3);r=self.audit();self.capture(1)
        self.assertEqual(self.audit(r["anchor"],r["nextSequence"])["status"],"HOLD")
        self.assertEqual(self.audit()["anchor"]["count"],4)
    def test_bad_metadata_and_wrong_custody_hold(self):
        rows=self.capture(3)
        self.assertEqual(self.audit(enrolled="0"*64)["status"],"HOLD")
        f=self.notes/history.REGISTRY/(rows[1]["generation"]+".receipt")
        f.write_bytes(f.read_bytes()[:-1]+b" ")
        r=self.audit();self.assertEqual(r["status"],"HOLD");self.assertEqual(r["results"],[])
    def test_inner_asset_invalid_even_with_matching_outer_fixture_receipt(self):
        row=self.capture()[0];g=row["generation"]
        path=self.pc/g/history.SNAPSHOT
        snap=json.loads(path.read_bytes())
        name=self.asset[6:];snap["assets"][name]="YQ=="
        raw=enrollment.encode(snap)
        # Synthetic tamper oracle: make exact outer bytes/hash/receipt agree
        # while the inner content-addressed asset is wrong. Production writer
        # cannot create this; the audit must independently reject inner bytes.
        path.write_bytes(raw)
        attempt=self.notes/history.REGISTRY/(g+".attempt")
        p=json.loads(attempt.read_bytes())
        p.update(snapshotSha256=owner.digest(raw),snapshotBytes=len(raw))
        attempt.write_bytes(enrollment.encode(p))
        receipt=self.notes/history.REGISTRY/(g+".receipt")
        receipt.write_bytes(history._receipt(p,enrollment))
        r=self.audit();self.assertEqual(r["status"],"BATCH")
        self.assertEqual(r["results"][0]["status"],"FAILED")
    def test_marker_substitution_hold(self):
        self.capture()
        (self.pc/enrollment.MARKER).write_bytes(b"damaged")
        self.assertEqual(self.audit()["status"],"HOLD")
    def test_current_notebook_body_not_read(self):
        self.capture()
        (self.notes/owner.SOURCE).write_bytes(b"invalid current fixture")
        self.assertEqual(self.audit()["results"][0]["status"],"VERIFIED")
if __name__=="__main__":unittest.main()
