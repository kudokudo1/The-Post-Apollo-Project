#!/usr/bin/env python3
"""Real SQLite witnessed ancestry across restart; synthetic fixture only."""
import json
import pathlib
import sqlite3
import sys
import subprocess
import tempfile
import unittest
from dataclasses import asdict, replace

ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/notes"))
import offline_branch_candidate as b
import record_storage_candidate as r
import record_history_candidate as h
import record_lineage_candidate as l


class LineageTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path=pathlib.Path(self.tmp.name)/"notes.db"
        self.con=sqlite3.connect(self.path)
        self.addCleanup(lambda:self.con.close())
        r.rehearse_import(self.con,{"version":4,"nextId":2,"nextFolderId":1,"folders":[],
            "notes":[{"id":"n1","title":"Original","body":"base","revision":1,
                "createdAtMs":1,"updatedAtMs":1,"folderId":None,"favorite":False,
                "tags":[],"links":[]}]})
        h.initialize(self.con)
        l.initialize(self.con,"notebook")
        self.tip=l.enroll(self.con,"notebook","n1",1)
        n=r.note_detail(self.con,"n1")
        base=b.Projection("notebook","n1",1,r.digest(n),n["title"],n["body"])
        self.draft=b.start_branch(base,"branch1","Original","local 🌲")

    def review(self,tip=None,draft=None):
        return l.review(self.con,"notebook",draft or self.draft,tip or self.tip)

    def advance(self,title="Remote"):
        self.tip=l.owner_edit(self.con,"notebook",self.tip,title,"base",self.tip.revision+1)

    def test_restart_recovery_and_exact_composite(self):
        raw,digest=b.pack_branch(self.draft)
        h.create_composition(self.con,"Research")
        h.replace_references(self.con,"c1",1,[
            {"slotId":"r1","noteId":"n1","pinnedRevision":None},
            {"slotId":"r2","noteId":"n1","pinnedRevision":1}])
        checkpoint=h.capture_composition(self.con,"c1",2,{"r1":1,"r2":1})
        self.advance()
        self.advance("Remote two")
        # Detach branch bytes and reviewed receipts to fixture-only files
        # independent of the database. A fresh process proves it can recover
        # the plan without in-memory ancestry evidence or a writer.
        envelope=self.path.with_name("branch.bin")
        receipt=self.path.with_name("reviewed.json")
        envelope.write_bytes(raw)
        receipt.write_text(json.dumps({"tip":asdict(self.tip),"branchSha256":digest}))
        self.con.close()
        snippet = """
import json, pathlib, sqlite3, sys
sys.path.insert(0, sys.argv[1])
import offline_branch_candidate as b
import record_lineage_candidate as l
receipt=json.loads(pathlib.Path(sys.argv[4]).read_text())
draft=b.unpack_branch(pathlib.Path(sys.argv[3]).read_bytes(),reviewed_sha256=receipt["branchSha256"])
with sqlite3.connect(pathlib.Path(sys.argv[2]).as_uri()+"?mode=ro",uri=True) as con:
    plan=l.review(con,"notebook",draft,l.Tip(**receipt["tip"]))
    print(json.dumps({"status":plan.status,"content":plan.proposed_content}))
"""
        observed=json.loads(subprocess.check_output([
            sys.executable,"-B","-c",snippet,str(ROOT/"scripts/notes"),
            str(self.path),str(envelope),str(receipt)],text=True))
        self.assertEqual(observed,{"status":"REVIEW","content":["Remote two","local 🌲"]})
        self.con=sqlite3.connect(self.path)
        persisted=json.loads(receipt.read_text())
        self.tip=l.Tip(**persisted["tip"])
        self.draft=b.unpack_branch(envelope.read_bytes(),reviewed_sha256=persisted["branchSha256"])
        review=self.review()
        self.assertEqual(review.proposed_content,("Remote two","local 🌲"))
        self.tip=l.apply_review(self.con,"notebook",self.draft,self.tip,review,4)
        self.assertEqual(self.tip.revision,4)
        self.assertEqual(self.review().status,"NO_CHANGE")
        self.assertEqual(h.read_composition_checkpoint(self.con,1),checkpoint)
        self.assertEqual([x["resolvedRevision"] for x in h.resolve_composition(
            self.con,"c1")["references"]],[4,1])
        self.assertEqual(self.con.execute("PRAGMA integrity_check").fetchone()[0],"ok")
        self.assertEqual(self.con.execute("PRAGMA foreign_key_check").fetchall(),[])
        self.assertEqual(b.pack_branch(self.draft),(raw,digest))

    def test_old_restore_and_stale_tip_refuse(self):
        old=self.tip
        backup=sqlite3.connect(":memory:")
        self.addCleanup(backup.close)
        self.con.backup(backup)
        self.advance()
        with self.assertRaisesRegex(r.Rejected,"REVIEWED_TIP_MISMATCH"):
            self.review(old)
        with self.assertRaisesRegex(r.Rejected,"REVIEWED_TIP_MISMATCH"):
            l.review(backup,"notebook",self.draft,self.tip)
        with self.assertRaisesRegex(r.Rejected,"REVIEWED_TIP_REQUIRED"):
            self.review(replace(self.tip,notebook="other"))
        with self.assertRaisesRegex(r.Rejected,"NOTEBOOK_SCOPE_MISMATCH"):
            l.review(self.con,"foreign",self.draft,self.tip)

    def test_unwitnessed_mutation_remains_gap_even_when_captured(self):
        self.advance()
        r.set_metadata(self.con,"n1",2,["metadata"],True,3)
        h.capture_note_version(self.con,"n1",3)
        with self.assertRaisesRegex(r.Rejected,"UNWITNESSED_OWNER_CHANGE"):
            self.review()
        with self.assertRaisesRegex(r.Rejected,"UNWITNESSED_OWNER_CHANGE"):
            l.owner_edit(self.con,"notebook",self.tip,"new","new",4)
        with self.assertRaisesRegex(r.Rejected,"LINEAGE_ALREADY_ENROLLED"):
            l.enroll(self.con,"notebook","n1",3)

    def test_stale_review_to_newer_tip_and_same_field_conflict(self):
        prior=self.review()
        self.advance()
        with self.assertRaisesRegex(b.Rejected,"REVIEW_CHANGED"):
            l.apply_review(self.con,"notebook",self.draft,self.tip,prior,3)
        self.tip=l.owner_edit(self.con,"notebook",self.tip,"Remote","remote body",3)
        conflict=self.review()
        self.assertEqual(conflict.conflicts,("body",))
        with self.assertRaisesRegex(b.Rejected,"REVIEW_REQUIRED"):
            l.apply_review(self.con,"notebook",self.draft,self.tip,conflict,4)

    def test_corrupt_edge_and_atomic_rollback(self):
        original=r.reconstruct(self.con)
        self.con.execute("""CREATE TEMP TRIGGER fail_edge BEFORE INSERT ON lineage_candidate_edges
            WHEN NEW.revision=2 BEGIN SELECT RAISE(ABORT,'injected'); END""")
        with self.assertRaises(sqlite3.IntegrityError):
            self.advance()
        self.assertEqual(r.reconstruct(self.con),original)
        self.assertEqual(len(h.note_history(self.con,"n1")["items"]),1)
        self.assertEqual(self.con.execute("SELECT count(*) FROM lineage_candidate_edges").fetchone()[0],1)
        self.con.execute("DROP TRIGGER fail_edge")
        self.advance()
        with self.assertRaises(sqlite3.IntegrityError):
            self.con.execute("DELETE FROM lineage_candidate_edges")
        self.con.rollback()
        self.con.execute("DROP TRIGGER lineage_candidate_immutable_edges_update")
        self.con.execute("UPDATE lineage_candidate_edges SET snapshot_sha=? WHERE revision=1",("f"*64,))
        self.con.commit()
        with self.assertRaisesRegex(r.Rejected,"LINEAGE_INTEGRITY_FAILED"):
            self.review()

    def test_bound_and_base_not_in_lineage(self):
        self.advance()
        other=replace(self.draft.base,revision=2)
        draft=b.start_branch(other,"unverified","Original","unverified")
        self.assertEqual(self.review(draft=draft).reason,"BASE_NOT_VERIFIED")
        future=replace(self.draft.base,revision=3)
        draft=b.start_branch(future,"future","Original","future")
        self.assertEqual(self.review(draft=draft).reason,"BASE_NOT_IN_LINEAGE")
        previous=l.MAX_CHAIN
        try:
            l.MAX_CHAIN=2
            with self.assertRaisesRegex(r.Rejected,"LINEAGE_CAPACITY"):
                self.advance("too many")
            self.assertEqual(self.review().status,"REVIEW")
        finally:
            l.MAX_CHAIN=previous


if __name__=="__main__":
    unittest.main(verbosity=2)
