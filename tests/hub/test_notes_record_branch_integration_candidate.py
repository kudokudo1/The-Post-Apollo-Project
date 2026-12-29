#!/usr/bin/env python3
"""Joint fixture across owner, detached branch/recovery, and composite history."""
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import offline_branch_candidate as b
import record_history_candidate as h
import record_storage_candidate as r
import record_branch_integration_candidate as j


class JointTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name) / "joint.db"
        self.con = sqlite3.connect(self.path)
        self.addCleanup(lambda: self.con.close())
        r.rehearse_import(self.con, {
            "version": 4, "nextId": 3, "nextFolderId": 2,
            "folders": [{"id":"f1","name":"Project","parentId":None,"revision":1}],
            "notes": [
                {"id":"n1","title":"First","body":"base","revision":1,
                 "createdAtMs":1,"updatedAtMs":1,"folderId":"f1","favorite":False,
                 "tags":["kept"],"links":["n2"]},
                {"id":"n2","title":"Neighbor","body":"untouched","revision":1,
                 "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,
                 "tags":[],"links":[]}]})
        h.initialize(self.con)
        self.base = self.projection()
        self.branch = b.start_branch(self.base,"offline","First","local 🌲")
        self.other = r.note_detail(self.con, "n2")

    def projection(self):
        n = r.note_detail(self.con, "n1")
        return b.Projection("fixture-notebook", n["id"], n["revision"],
                            r.digest(n), n["title"], n["body"])

    def witness(self):
        # Fixture owns and observes the actual sequential owner edits.
        # Do not infer this evidence from an increasing revision in the adapter.
        return b.OwnerAncestryEvidence(self.base.sha256, self.projection().sha256)

    def review(self, witness=None):
        return j.review(self.con, "fixture-notebook", self.branch, ancestry=witness)

    def capture(self):
        return h.capture_note_version(self.con,"n1",1)

    def composite(self):
        h.create_composition(self.con,"Work")
        h.replace_references(self.con,"c1",1,[
            {"slotId":"r1","noteId":"n1","pinnedRevision":None},
            {"slotId":"r2","noteId":"n1","pinnedRevision":1},
            {"slotId":"r3","noteId":"n2","pinnedRevision":None}])
        return h.capture_composition(self.con,"c1",2,{"r1":1,"r2":1,"r3":1})

    def test_recovery_merge_and_composite_history(self):
        before=self.capture()
        old_checkpoint=self.composite()
        raw, sha=b.pack_branch(self.branch)
        r.edit_note(self.con,"n1",1,"Remote title","base",2)
        r.set_metadata(self.con,"n1",2,["remote","kept"],True,3)
        self.con.close()
        self.con=sqlite3.connect(self.path)
        self.branch=b.unpack_branch(raw, reviewed_sha256=sha)
        self.assertEqual(self.review().reason,"ANCESTRY_NOT_VERIFIED")
        witness=self.witness()
        review=self.review(witness)
        self.assertEqual(review.proposed_content,("Remote title","local 🌲"))
        r.set_metadata(self.con,"n1",3,["newer"],True,4)
        with self.assertRaisesRegex(b.Rejected,"REVIEW_CHANGED"):
            j.apply_review(self.con,"fixture-notebook",self.branch,review,5,ancestry=witness)
        witness=self.witness()
        review=self.review(witness)
        result=j.apply_review(self.con,"fixture-notebook",self.branch,review,5,ancestry=witness)
        self.assertEqual(result["revision"],5)
        after=r.note_detail(self.con,"n1")
        self.assertEqual((after["title"],after["body"],after["folderId"],after["tags"],
                          after["favorite"],after["links"]),
                         ("Remote title","local 🌲","f1",["newer"],True,["n2"]))
        self.assertEqual(r.note_detail(self.con,"n2"),self.other)
        self.assertEqual(result["snapshotSha256"],r.digest(after))
        self.assertEqual(h.read_note_version(self.con,"n1",1),before)
        self.assertEqual(h.read_composition_checkpoint(self.con,1),old_checkpoint)
        self.assertEqual([x["resolvedRevision"] for x in h.resolve_composition(
            self.con,"c1")["references"]],[5,1,1])
        new_checkpoint=h.capture_composition(self.con,"c1",2,{"r1":5,"r2":1,"r3":1})
        self.assertNotEqual(new_checkpoint["manifestSha256"],old_checkpoint["manifestSha256"])
        self.assertEqual(len(h.backlinks(self.con,"n1")["items"][0]["references"]),2)
        self.assertEqual(self.review(self.witness()).status,"NO_CHANGE")
        self.assertEqual(b.pack_branch(self.branch),(raw,sha))
        self.assertEqual(self.con.execute("PRAGMA integrity_check").fetchone()[0],"ok")
        self.assertEqual(self.con.execute("PRAGMA foreign_key_check").fetchall(),[])

    def test_no_verified_base_cross_scope_conflict_and_missing(self):
        self.assertEqual(self.review().reason,"BASE_NOT_VERIFIED")
        self.capture()
        self.assertEqual(j.review(self.con,"other-notebook",self.branch).reason,
                         "DOCUMENT_IDENTITY_MISMATCH")
        self.assertEqual(self.review().status,"REVIEW")
        r.edit_note(self.con,"n1",1,"First","remote",2)
        conflict=self.review(self.witness())
        self.assertEqual(conflict.status,"CONFLICT")
        self.assertEqual(conflict.conflicts,("body",))
        with self.assertRaisesRegex(b.Rejected,"REVIEW_REQUIRED"):
            j.apply_review(self.con,"fixture-notebook",self.branch,conflict,3)
        r.set_links(self.con,"n1",2,[],3)
        r.delete_note(self.con,"n1",3,True)
        self.assertEqual(self.review().reason,"CURRENT_DOCUMENT_UNAVAILABLE")

    def test_rollback_owner_edit_and_pre_post_capture(self):
        self.capture()
        r.edit_note(self.con,"n1",1,"Remote title","base",2)
        witness=self.witness()
        review=self.review(witness)
        original=r.reconstruct(self.con)
        self.con.execute("""CREATE TEMP TRIGGER reject_after BEFORE INSERT ON
            history_candidate_versions WHEN NEW.revision=3
            BEGIN SELECT RAISE(ABORT,'injected'); END""")
        with self.assertRaises(sqlite3.IntegrityError):
            j.apply_review(self.con,"fixture-notebook",self.branch,review,3,ancestry=witness)
        self.assertEqual(r.reconstruct(self.con),original)
        self.assertEqual([item["revision"] for item in h.note_history(
            self.con,"n1")["items"]],[1])
        self.assertEqual(self.con.execute("SELECT count(*) FROM history_candidate_bodies").fetchone()[0],1)
        self.con.execute("DROP TRIGGER reject_after")
        self.assertEqual(j.apply_review(self.con,"fixture-notebook",self.branch,review,3,
                                       ancestry=witness)["revision"],3)

    def test_same_revision_record_digest_not_just_content(self):
        self.capture()
        review=self.review()
        # Fault injection only: a same-revision metadata mutation bypassing owner.
        self.con.execute("UPDATE notes SET favorite=1 WHERE id='n1'")
        self.con.commit()
        self.assertEqual(self.review().reason,"SAME_REVISION_CHANGED")
        with self.assertRaisesRegex(b.Rejected,"REVIEW_CHANGED"):
            j.apply_review(self.con,"fixture-notebook",self.branch,review,2)
        # Corrupt historical body must refuse, not silently accept detached base.
        self.con.execute("DROP TRIGGER history_candidate_immutable_bodies_update")
        self.con.execute("UPDATE history_candidate_bodies SET body='corrupt'")
        self.con.commit()
        with self.assertRaisesRegex(r.Rejected,"CHECKPOINT_INTEGRITY_FAILED"):
            self.review()


if __name__ == "__main__":
    unittest.main(verbosity=2)
