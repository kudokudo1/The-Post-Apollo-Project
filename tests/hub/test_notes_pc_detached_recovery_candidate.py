#!/usr/bin/env python3
"""Real disposable detached materialization, exact bytes/atomic cancel."""
import base64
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
import pc_detached_recovery_candidate as candidate
import local_backup_destination_review as destination
DOC={"version":4,"nextId":2,"nextFolderId":1,"folders":[],
     "notes":[{"id":"n1","title":"Synthetic only","body":"Synthetic original","revision":1,
     "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,"tags":[],"links":[]}]}

class Detached(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="notes-detached-fixture-",dir=os.environ.get("PA_NOTES_DESTINATION_TEST_ROOT",str(ROOT)))
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name).resolve()
        self.notes=self.root/candidate.OWNER_ROLE;self.notes.mkdir(mode=0o700)
        self.pc=self.root/candidate.BACKUP_ROLE;self.pc.mkdir(mode=0o700)
        self.target=self.root/candidate.TARGET_ROLE;self.target.mkdir(mode=0o700)
        self.h=owner.save(self.notes,owner.load(self.notes)["sourceHash"],json.dumps(DOC))["sourceHash"]
        self.svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="#ff0000"/></svg>'
        self.asset=owner.import_attachment_candidate(self.notes,self.h,"svg",self.svg)["ref"]
        first=copy.deepcopy(DOC);first["notes"][0].update(body="Synthetic original "+self.asset,revision=2,updatedAtMs=2)
        self.h=owner.save(self.notes,self.h,json.dumps(first))["sourceHash"]
        p=enrollment.prepare(self.notes,self.h,destination.review_directory(self.notes,str(self.pc),0),owner)
        self.enrolled=enrollment.enroll(self.notes,self.h,{**p,"confirmed":True},owner)["receiptSha256"]
        p=history.prepare(self.notes,self.h,self.enrolled,owner)
        self.g=history.capture(self.notes,self.h,{**p,"confirmed":True},owner)
        changed=copy.deepcopy(first);changed["notes"][0].update(body="Synthetic current",revision=3,updatedAtMs=3)
        self.h=owner.save(self.notes,self.h,json.dumps(changed))["sourceHash"]
        audit=self.call("pc_history_audit",{"enrollmentReceiptSha256":self.enrolled,"anchor":None,"nextSequence":1})
        self.selection={"generation":self.g["generation"],"receiptSha256":self.g["receiptSha256"],
            "enrollmentReceiptSha256":self.enrolled,"auditAnchor":audit["anchor"]}
        self.plan=self.call("pc_recovery_plan",self.selection)
        self.assertEqual(self.plan["status"],"VERIFIED_PLAN")
    def files(self):
        return {str(f.relative_to(self.root)):f.read_bytes() for f in self.root.rglob("*") if f.is_file() and not f.is_symlink()}
    def call(self,op,source):
        frame={"id":"1","op":op,"expected":self.h,"source":source}
        before=self.files()
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True,check=True)
        self.assertEqual(before,self.files())
        data=json.loads(child.stdout)["data"]
        return data
    def review(self,path=None,digest=None):
        return self.call("pc_recovery_target_review",{"selection":self.selection,
            "planSha256":digest or self.plan["planSha256"],"path":str(path or self.target)})
    def request(self):
        r=self.review();self.assertEqual(r["status"],"VERIFIED_TARGET")
        self.assertFalse(r["canMaterialize"] or r["canWrite"] or r["canRestore"] or r["canDelete"])
        self.assertEqual(owner.digest(enrollment.encode(r["target"])),r["targetSha256"])
        return {"selection":self.selection,"planSha256":self.plan["planSha256"],
            "target":r["target"],"targetSha256":r["targetSha256"],
            "expectedCandidateReceiptSha256":r["expectedCandidateReceiptSha256"],"confirmed":True}
    def test_exact_materialized_candidate_no_active_owner_or_overwrite(self):
        req=self.request();before=self.files()
        self.assertEqual(candidate.materialize(self.root,self.h,{**req,"confirmed":False},owner)["status"],"HOLD")
        self.assertEqual(before,self.files())
        r=candidate.materialize(self.root,self.h,req,owner)
        self.assertEqual(r["status"],"VERIFIED_DETACHED_CANDIDATE",r)
        final=self.target/req["target"]["candidateName"]
        self.assertEqual({x.name for x in final.iterdir()},{candidate.SOURCE,candidate.POLICY,candidate.ASSETS,candidate.MANIFEST})
        self.assertFalse((final/owner.OWNER).exists() or (final/owner.LOCK).exists() or (final/owner.SOURCE).exists())
        saved=(self.pc/self.g["generation"]/history.SNAPSHOT).read_bytes()
        snap=json.loads(saved)
        self.assertEqual((final/candidate.SOURCE).read_bytes(),base64.b64decode(snap["source"]))
        self.assertEqual((final/candidate.POLICY).read_bytes(),base64.b64decode(snap["owner"]))
        self.assertEqual((final/candidate.ASSETS/self.asset[6:]).read_bytes(),self.svg)
        self.assertEqual(owner.digest((final/candidate.MANIFEST).read_bytes()),r["candidateReceiptSha256"])
        after=self.files();self.assertEqual({k:after[k] for k in before},before)
        self.assertEqual(self.review()["status"],"EXISTING_TARGET")
        self.assertEqual(candidate.materialize(self.root,self.h,req,owner)["status"],"HOLD")
        self.assertEqual(self.files(),after)
    def test_target_traversal_symlink_and_overlap(self):
        link=self.root/"redirect";link.symlink_to(self.target,target_is_directory=True)
        for path in (self.notes,self.pc,self.root,link,str(self.target)+"/../recovery-target"):
            self.assertEqual(self.review(path)["status"],"HOLD",path)
        self.assertEqual(self.review(digest="0"*64)["status"],"HOLD")
        self.assertFalse(list(self.target.iterdir()))
    def test_wrong_target_receipt_and_substitution(self):
        req=self.request();before=self.files()
        self.assertEqual(candidate.materialize(self.root,self.h,{**req,"targetSha256":"0"*64},owner)["status"],"HOLD")
        self.assertEqual(self.files(),before)
        held=self.root/"held";self.target.rename(held);self.target.mkdir(mode=0o700)
        self.assertEqual(candidate.materialize(self.root,self.h,req,owner)["status"],"HOLD")
        self.assertFalse(list(self.target.iterdir()) or list(held.iterdir()))
    def test_cancel_during_asset_and_before_publish_cleans_stage(self):
        for phase in ("asset","before_publish"):
            req=self.request();before=self.files();cancel=[False]
            def check(at):
                if at==phase:cancel[0]=True
            r=candidate.materialize(self.root,self.h,req,owner,cancelled=lambda:cancel[0],checkpoint=check)
            self.assertEqual(r["status"],"CANCELLED",r)
            self.assertEqual(self.files(),before)
            self.assertFalse(list(self.target.iterdir()))
    def test_atomic_no_replace_race_preserves_existing_empty_final(self):
        req=self.request();before=self.files();final=self.target/req["target"]["candidateName"]
        def check(phase):
            if phase=="before_publish":final.mkdir(mode=0o700)
        r=candidate.materialize(self.root,self.h,req,owner,checkpoint=check)
        self.assertEqual(r["status"],"HOLD",r)
        self.assertEqual(self.files(),before)
        self.assertEqual(list(self.target.iterdir()),[final])
        self.assertFalse(list(final.iterdir()))
    def test_changed_source_or_archived_receipt_refuses(self):
        req=self.request()
        changed=copy.deepcopy(DOC);changed["notes"][0].update(body="Synthetic later",revision=4,updatedAtMs=4)
        owner.save(self.notes,self.h,json.dumps(changed))
        self.assertEqual(candidate.materialize(self.root,self.h,req,owner)["status"],"HOLD")
        self.assertFalse(list(self.target.iterdir()))
    def status(self,req):
        r=self.call("pc_recovery_candidate_status",{"target":req["target"],"targetSha256":req["targetSha256"],
              "expectedCandidateReceiptSha256":req["expectedCandidateReceiptSha256"]})
        self.assertFalse(any(r[k] for k in ("canMaterialize","canImport","canRestore","canDelete","canWrite")))
        return r
    def acknowledge(self,req,confirmed=True):
        source={k:v for k,v in req.items() if k!="confirmed"}
        source["acknowledged"]=confirmed
        r=self.call("pc_recovery_copy_review",source)
        self.assertFalse(any(r[k] for k in ("canMaterialize","canImport","canRestore","canDelete","canWrite")))
        return r
    def test_exact_inert_copy_review_and_missing_candidate(self):
        req=self.request();before=self.files()
        self.assertEqual(self.status(req)["status"],"NOT_PRESENT")
        self.assertEqual(self.acknowledge(req,False)["status"],"HOLD")
        self.assertEqual(self.acknowledge({**req,"expectedCandidateReceiptSha256":"0"*64})["status"],"HOLD")
        r=self.acknowledge(req);self.assertEqual(r["status"],"REVIEW_ACKNOWLEDGED")
        self.assertTrue(r["review"]["requiresSeparateApproval"])
        self.assertEqual(owner.digest(enrollment.encode(r["review"])),r["reviewSha256"])
        self.assertEqual(self.acknowledge(req),r)
        self.assertEqual(before,self.files());self.assertFalse(list(self.target.iterdir()))
    def test_independent_candidate_verification_after_original_unavailable(self):
        req=self.request()
        saved=candidate.materialize(self.root,self.h,req,owner)
        self.assertEqual(saved["candidateReceiptSha256"],req["expectedCandidateReceiptSha256"])
        existing=self.review()
        self.assertEqual(existing["status"],"EXISTING_TARGET")
        self.assertEqual(existing["targetSha256"],req["targetSha256"])
        self.assertEqual(self.acknowledge(req)["status"],"HOLD")
        first=self.status(req);self.assertEqual(first["status"],"VERIFIED_IMPORT_REVIEW")
        self.assertEqual(first["summary"]["notes"],1)
        self.assertEqual(first["summary"]["assets"],1)
        self.assertEqual(first["summary"]["assetBytes"],len(self.svg))
        self.assertEqual(first["candidateReceiptSha256"],req["expectedCandidateReceiptSha256"])
        self.pc.rename(self.root/"unavailable-backup")
        (self.notes/owner.SOURCE).write_bytes(b"unavailable current fixture")
        self.assertEqual(self.status(req),first)
    def test_candidate_corruption_wrong_receipt_and_substituted_target_hold(self):
        req=self.request();candidate.materialize(self.root,self.h,req,owner)
        self.assertEqual(self.status({**req,"expectedCandidateReceiptSha256":"0"*64})["status"],"HOLD")
        final=self.target/req["target"]["candidateName"]
        f=final/candidate.ASSETS/self.asset[6:]
        f.write_bytes(b"damaged")
        self.assertEqual(self.status(req)["status"],"HOLD")
        held=self.root/"held";self.target.rename(held);self.target.mkdir(mode=0o700)
        self.assertEqual(self.status(req)["status"],"HOLD")
    def test_empty_existing_candidate_no_overwrite_or_import_claim(self):
        req=self.request();(self.target/req["target"]["candidateName"]).mkdir(mode=0o700)
        self.assertEqual(self.review()["status"],"EXISTING_TARGET")
        self.assertEqual(self.acknowledge(req)["status"],"HOLD")
        self.assertEqual(self.status(req)["status"],"HOLD")
    def test_no_production_materialize_operation(self):
        req=self.request()
        frame={"id":"1","op":"pc_detached_recovery_materialize","expected":self.h,"source":req}
        child=subprocess.run([sys.executable,"-I","-B",str(ROOT/"scripts/notes/json_writer_authority.py"),str(self.notes)],
          input=json.dumps(frame)+"\n",text=True,capture_output=True)
        self.assertNotEqual(child.returncode,0)
        self.assertFalse(list(self.target.iterdir()))
if __name__=="__main__":unittest.main()
