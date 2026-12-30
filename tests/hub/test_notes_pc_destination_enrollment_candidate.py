#!/usr/bin/env python3
"""Developer-only actual Notes/destination custody and interruption tests."""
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
import general_local_backup_candidate as capture
import json_writer_authority as owner
import local_backup_destination_review as destination
import pc_destination_enrollment_candidate as enrollment

DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic notebook","body":"Synthetic note","revision":1,
     "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}
NB="nb-"+"a"*32
DEST="dest-"+"b"*32


class Enrollment(unittest.TestCase):
    def setUp(self):
        # Actual persistent local filesystem (not CI tmpfs).
        temp=tempfile.TemporaryDirectory(prefix="notes-enrollment-",dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(temp.cleanup)
        self.root=Path(temp.name).resolve()
        self.notes=self.root/capture.OWNER_DIRECTORY
        self.pc=self.root/capture.PC_DIRECTORY
        self.notes.mkdir(mode=0o700);self.pc.mkdir(mode=0o700)
        self.h=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(DOC))["sourceHash"]
        capture.enroll_notebook(self.root,self.h,NB)
        self.review=capture.review(self.root,self.h)
        self.directory=destination.review_directory(self.notes,str(self.pc),self.review.snapshot_bytes)
        self.marker=self.pc/enrollment.MARKER
        self.receipt=self.notes/enrollment.RECEIPT

    def files(self):
        return {str(p.relative_to(self.root)):p.read_bytes()
                for p in self.root.rglob("*") if p.is_file() and not p.is_symlink()}

    def plan(self):
        before=self.files()
        value=enrollment.prepare(self.root,NB,DEST,self.review,self.directory)
        self.assertEqual(before,self.files())
        return value

    def enroll(self,plan,**kwargs):
        return enrollment.enroll(self.root,plan,enrollment.plan_digest(plan),confirmed=True,**kwargs)

    def inspect(self,plan,expected=None):
        return enrollment.inspect(self.root,NB,DEST,expected or enrollment.expected_receipt_sha256(plan))

    def assert_no_grant(self,report):
        self.assertFalse(report["canCapture"]);self.assertFalse(report["canRestore"]);self.assertFalse(report["canDelete"])
        self.assertEqual(report["retention"],enrollment.RETENTION)

    def edit(self):
        updated=copy.deepcopy(DOC)
        updated["notes"][0].update(body="edited synthetic note",revision=2,updatedAtMs=2)
        return owner.save(self.notes,self.h,json.dumps(updated))["sourceHash"]

    def test_exact_plan_and_explicit_commit_restart(self):
        plan=self.plan()
        before=self.files()
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_CONFIRMATION_REQUIRED"):
            enrollment.enroll(self.root,plan,enrollment.plan_digest(plan))
        self.assertEqual(before,self.files())
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_PLAN_CHANGED"):
            enrollment.enroll(self.root,plan,"0"*64,confirmed=True)
        self.assertEqual(before,self.files())
        expected=enrollment.expected_receipt_sha256(plan)
        self.assertEqual(self.enroll(plan),expected)
        after=self.files()
        self.assertEqual(set(after)-set(before),{str(self.marker.relative_to(self.root)),str(self.receipt.relative_to(self.root))})
        self.assertEqual({k:after[k] for k in before},before)
        self.assertEqual(self.marker.stat().st_mode&0o777,0o600)
        self.assertEqual(self.receipt.stat().st_mode&0o777,0o600)
        self.assertNotIn(str(self.pc).encode(),self.marker.read_bytes())
        self.assertNotIn(b"Synthetic note",self.marker.read_bytes())
        report=self.inspect(plan)
        self.assertEqual(report["status"],"ENROLLMENT_RECEIPT_AND_MARKER_VERIFIED")
        self.assertTrue(report["ownerReceiptVerified"] and report["destinationMarkerVerified"])
        self.assert_no_grant(report)
        # Fresh process, exact retained receipt digest; no memory or target
        # scan supplies authority. Ordinary Notes edits remain allowed.
        self.edit()
        cmd=[sys.executable,"-B","-c",
             "import sys,json;from pathlib import Path;sys.path.insert(0,sys.argv[1]);import pc_destination_enrollment_candidate as e; print(json.dumps(e.inspect(Path(sys.argv[2]),sys.argv[3],sys.argv[4],sys.argv[5])))",
             str(ROOT/"scripts/notes"),str(self.root),NB,DEST,expected]
        fresh=json.loads(subprocess.check_output(cmd,text=True,timeout=10))
        self.assertEqual(fresh,report)
        marker_bytes=self.marker.read_bytes();receipt_bytes=self.receipt.read_bytes()
        self.assertEqual(self.marker.read_bytes(),marker_bytes)
        self.assertEqual(self.receipt.read_bytes(),receipt_bytes)
        self.assertFalse((self.pc/capture.SNAPSHOT).exists())

    def test_orphan_marker_held_not_adopted_or_deleted(self):
        plan=self.plan()
        before=self.files()
        def fail(phase):
            if phase=="after_marker": raise RuntimeError("interruption")
        with self.assertRaisesRegex(RuntimeError,"interruption"):self.enroll(plan,checkpoint=fail)
        self.assertTrue(self.marker.exists());self.assertFalse(self.receipt.exists())
        held=self.files()
        self.assertEqual({k:held[k] for k in before},before)
        self.assertEqual(self.inspect(plan)["status"],"OWNER_RECEIPT_UNCONFIRMED")
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_MARKER_HELD"):self.enroll(plan)
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_MARKER_HELD"):self.plan()
        self.assertEqual(held,self.files())

    def test_post_commit_uncertainty_exact_receipt_resolves(self):
        plan=self.plan()
        def fail(phase):
            if phase=="after_receipt": raise RuntimeError("reply lost")
        with self.assertRaisesRegex(RuntimeError,"reply lost"):self.enroll(plan,checkpoint=fail)
        after=self.files()
        self.assertEqual(self.inspect(plan)["status"],"ENROLLMENT_RECEIPT_AND_MARKER_VERIFIED")
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_ALREADY_ENROLLED"):self.enroll(plan)
        self.assertEqual(after,self.files())
        self.assertEqual(self.inspect(plan,"0"*64)["status"],"OWNER_RECEIPT_UNCONFIRMED")

    def test_replacement_before_and_during_enrollment(self):
        plan=self.plan()
        old=self.root/"old-pc"
        self.pc.rename(old);self.pc.mkdir(mode=0o700)
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_REVIEW_CHANGED"):self.enroll(plan)
        self.assertFalse(self.marker.exists() or self.receipt.exists())
        self.pc.rmdir();old.rename(self.pc)
        plan=self.plan()
        def replace(phase):
            if phase=="after_marker":
                self.pc.rename(old);self.pc.mkdir(mode=0o700)
        with self.assertRaises(ValueError):self.enroll(plan,checkpoint=replace)
        self.assertTrue((old/enrollment.MARKER).exists())
        self.assertFalse(self.marker.exists() or self.receipt.exists())

    def test_stale_source_and_foreign_notebook_refuse(self):
        plan=self.plan()
        with self.assertRaisesRegex(owner.Rejected,"BACKUP_NOTEBOOK_MISMATCH"):
            enrollment.prepare(self.root,"nb-"+"c"*32,DEST,self.review,self.directory)
        self.edit()
        before=self.files()
        with self.assertRaisesRegex(owner.Rejected,"SOURCE_CHANGED"):self.enroll(plan)
        self.assertEqual(before,self.files())
        self.assertFalse(self.marker.exists() or self.receipt.exists())

    def test_destination_unavailable_or_tampered_independent_receipt(self):
        plan=self.plan();self.enroll(plan)
        receipt=self.receipt.read_bytes();marker=self.marker.read_bytes()
        old=self.root/"offline-pc";self.pc.rename(old)
        report=self.inspect(plan)
        self.assertTrue(report["ownerReceiptVerified"]);self.assertFalse(report["destinationMarkerVerified"])
        self.assert_no_grant(report)
        old.rename(self.pc)
        self.marker.write_bytes(b"tampered synthetic marker")
        report=self.inspect(plan)
        self.assertTrue(report["ownerReceiptVerified"]);self.assertFalse(report["destinationMarkerVerified"])
        self.assertEqual(self.receipt.read_bytes(),receipt)
        self.marker.write_bytes(marker)
        self.assertEqual(self.inspect(plan)["status"],"ENROLLMENT_RECEIPT_AND_MARKER_VERIFIED")
        self.receipt.write_bytes(b"tampered synthetic receipt")
        self.assertEqual(self.inspect(plan)["status"],"OWNER_RECEIPT_UNCONFIRMED")

    def test_fixed_fixture_role_and_existing_reserved_marker_refusal(self):
        other=self.root/"other";other.mkdir(mode=0o700)
        reviewed=destination.review_directory(self.notes,str(other),self.review.snapshot_bytes)
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_FIXTURE_ROLE_REQUIRED"):
            enrollment.prepare(self.root,NB,DEST,self.review,reviewed)
        self.marker.symlink_to(other,target_is_directory=True)
        before=self.files()
        with self.assertRaisesRegex(owner.Rejected,"DESTINATION_MARKER_HELD"):self.plan()
        self.assertTrue(self.marker.is_symlink())
        self.assertEqual(before,self.files())
        self.assertFalse(self.receipt.exists())

    def test_existing_capture_owner_retains_both_generations_and_custody(self):
        # Existing disposable writer remains sole capture implementation.
        # This is compatibility, not a newly released capture authority.
        plan=self.plan();self.enroll(plan)
        marker=self.marker.read_bytes();receipt=self.receipt.read_bytes()
        first="g-"+"1"*32;second="g-"+"2"*32
        first_hash=capture.capture(self.root,first,self.review,notebook=NB)
        first_bytes=(self.pc/first/capture.SNAPSHOT).read_bytes()
        next_hash=self.edit();new_review=capture.review(self.root,next_hash)
        second_hash=capture.capture(self.root,second,new_review,notebook=NB)
        self.assertNotEqual(first_hash,second_hash)
        self.assertEqual(capture.inspect(self.root,first,first_hash,notebook=NB)["pcLocalStatus"],"COMMITTED_EXACT_READBACK")
        self.assertEqual(capture.inspect(self.root,second,second_hash,notebook=NB)["pcLocalStatus"],"COMMITTED_EXACT_READBACK")
        self.assertEqual((self.pc/first/capture.SNAPSHOT).read_bytes(),first_bytes)
        self.assertEqual(self.marker.read_bytes(),marker)
        self.assertEqual(self.receipt.read_bytes(),receipt)
        self.assertEqual(self.inspect(plan)["status"],"ENROLLMENT_RECEIPT_AND_MARKER_VERIFIED")
        before=self.files()
        with self.assertRaisesRegex(owner.Rejected,"BACKUP_GENERATION_ALREADY_EXISTS"):
            capture.capture(self.root,first,new_review,notebook=NB)
        self.assertEqual(before,self.files())

    def test_before_marker_failure_no_artifact(self):
        plan=self.plan();before=self.files()
        def fail(phase):
            if phase=="before_marker":raise RuntimeError("before write")
        with self.assertRaisesRegex(RuntimeError,"before write"):self.enroll(plan,checkpoint=fail)
        self.assertEqual(before,self.files())
        self.assertFalse(self.marker.exists() or self.receipt.exists())


if __name__=="__main__":
    unittest.main()
