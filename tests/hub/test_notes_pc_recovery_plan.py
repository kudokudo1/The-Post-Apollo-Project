#!/usr/bin/env python3
"""Deterministic inert plan from exact audited generation; synthetic only."""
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
DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic private","body":"Synthetic private first","revision":1,
     "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}

class RecoveryPlan(unittest.TestCase):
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
        self.first=self.capture()
        self.edit()
        self.second=self.capture()
        self.audit=self.call("pc_history_audit",{"enrollmentReceiptSha256":self.enrolled,"anchor":None,"nextSequence":1})
        self.assertEqual([r["status"] for r in self.audit["results"]],["VERIFIED","VERIFIED"])
    def edit(self):
        current=copy.deepcopy(DOC);current["notes"][0].update(body="Synthetic private second",revision=2,updatedAtMs=2)
        self.h=owner.save(self.notes,self.h,json.dumps(current))["sourceHash"]
    def capture(self):
        p=history.prepare(self.notes,self.h,self.enrolled,owner)
        return history.capture(self.notes,self.h,{**p,"confirmed":True},owner)
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def call(self,op,selection,expected=None):
        frame={"id":"1","op":op,"expected":expected or self.h,"source":selection}
        before=self.files()
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        self.assertEqual(before,self.files())
        data=json.loads(child.stdout)["data"]
        self.assertNotIn("Synthetic private",child.stdout)
        self.assertNotIn(self.asset,child.stdout);self.assertNotIn(str(self.pc),child.stdout)
        return data
    def selection(self,r=None):
        r=r or self.first
        return {"generation":r["generation"],"receiptSha256":r["receiptSha256"],
                "enrollmentReceiptSha256":self.enrolled,"auditAnchor":self.audit["anchor"]}
    def plan(self,selection=None,expected=None):
        r=self.call("pc_recovery_plan",selection or self.selection(),expected)
        self.assertFalse(r["canRestore"] or r["canWrite"] or r["canDelete"])
        return r
    def test_deterministic_exact_detached_recipe(self):
        r=self.plan();self.assertEqual(r["status"],"VERIFIED_PLAN")
        p=r["plan"]
        self.assertEqual(r,self.plan())
        self.assertEqual(owner.digest(enrollment.encode(p)),r["planSha256"])
        self.assertEqual(p["mode"],"DETACHED_REVIEW_ONLY")
        self.assertTrue(p["preserveCurrent"] and p["preserveHistory"] and p["requiresNewApproval"])
        self.assertFalse(p["targetSelected"])
        self.assertEqual(p["current"]["sourceHash"],self.h)
        self.assertEqual(p["receiptSha256"],self.first["receiptSha256"])
        self.assertEqual(p["auditAnchor"],self.audit["anchor"])
        self.assertEqual(p["comparison"]["notes"]["changed"],1)
        self.assertEqual(p["comparison"]["assets"]["backup"],1)
        self.assertNotEqual(p["current"]["snapshotSha256"],p["retained"]["snapshotSha256"])
        self.assertEqual(p["retained"]["snapshotSha256"],owner.digest((self.pc/self.first["generation"]/history.SNAPSHOT).read_bytes()))
        exact=self.plan(self.selection(self.second))
        self.assertTrue(exact["plan"]["comparison"]["snapshotExact"])
        self.assertNotEqual(exact["planSha256"],r["planSha256"])
    def test_wrong_anchor_selected_receipt_or_current_source_hold(self):
        selection=self.selection()
        for altered in ({**selection,"auditAnchor":{"count":2,"headReceiptSha256":"0"*64}},
                        {**selection,"receiptSha256":"0"*64},{**selection,"enrollmentReceiptSha256":"0"*64},
                        {**selection,"auditAnchor":{"count":True,"headReceiptSha256":self.audit["anchor"]["headReceiptSha256"]}}):
            r=self.plan(altered);self.assertEqual(r["status"],"HOLD");self.assertIsNone(r["plan"])
        self.assertEqual(self.plan(expected="0"*64)["status"],"HOLD")
    def test_new_generation_invalidates_audit_anchor(self):
        self.capture()
        self.assertEqual(self.plan()["status"],"HOLD")
    def test_corrupt_archived_after_audit_hold(self):
        f=self.pc/self.first["generation"]/history.SNAPSHOT
        f.write_bytes(f.read_bytes()[:-1]+b" ")
        self.assertEqual(self.plan()["status"],"HOLD")
    def test_changed_current_assets_changes_plan_without_source_change(self):
        first=self.plan()
        svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="#00ff00"/></svg>'
        owner.import_attachment_candidate(self.notes,self.h,"svg",svg)
        next_plan=self.plan()
        self.assertEqual(next_plan["status"],"VERIFIED_PLAN")
        self.assertNotEqual(first["planSha256"],next_plan["planSha256"])
        self.assertEqual(first["plan"]["current"]["sourceHash"],next_plan["plan"]["current"]["sourceHash"])
        self.assertEqual(next_plan["plan"]["comparison"]["assets"]["currentOnly"],1)
    def test_custody_damage_hold(self):
        (self.pc/enrollment.MARKER).write_bytes(b"damaged")
        self.assertEqual(self.plan()["status"],"HOLD")
if __name__=="__main__":unittest.main()
