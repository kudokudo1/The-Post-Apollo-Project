#!/usr/bin/env python3
"""Multiple independently parked Markdown drafts, with a real disposable Notes owner.

This is a candidate-level rehearsal, not a branch database or synchronization
implementation. The witnessed-lineage candidate proves actual owner ancestry
against a fixture caller's independently retained tip. This is not a production
trust root, durable branch index, custody or permission mechanism.
"""
from pathlib import Path
from dataclasses import asdict
import json
import subprocess
import sqlite3
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import offline_branch_candidate as branches
import record_storage_candidate as owner
import record_history_candidate as history
import record_lineage_candidate as lineage

NOTEBOOK = "fixture-notebook"


class ConcurrentBranches(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "disposable-notebook.sqlite"
        self.con = sqlite3.connect(self.path)
        self.addCleanup(lambda: self.con.close())
        owner.rehearse_import(self.con, {
            "version": 4, "nextId": 3, "nextFolderId": 1, "folders": [],
            "notes": [
                {"id": "n1", "title": "Original", "body": "Original body\n",
                 "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                 "folderId": None, "favorite": True, "tags": ["fixture"], "links": ["n2"]},
                {"id": "n2", "title": "Neighbor", "body": "Unchanged",
                 "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                 "folderId": None, "favorite": False, "tags": [], "links": []},
            ]})
        history.initialize(self.con)
        lineage.initialize(self.con, NOTEBOOK)
        self.tip = lineage.enroll(self.con, NOTEBOOK, "n1", 1)
        self.base = self.current()
        self.neighbor = owner.note_detail(self.con, "n2")
        self.receipts = {}
        self.receipt_path = Path(self.temp.name) / "reviewed.json"
        self.persist_receipt()
        self.composition = history.create_composition(self.con, "Research view")["id"]
        history.replace_references(self.con, self.composition, 1, [
            {"slotId": "r1", "noteId": "n1", "pinnedRevision": None},
            {"slotId": "r2", "noteId": "n1", "pinnedRevision": 1},
        ])
        self.first_checkpoint = history.capture_composition(
            self.con, self.composition, 2, {"r1": 1, "r2": 1})

    @staticmethod
    def project(row):
        return branches.Projection(NOTEBOOK, row["id"], row["revision"],
                                   owner.digest(row), row["title"], row["body"])

    def current(self):
        return self.project(owner.note_detail(self.con, "n1"))

    def verified_base(self):
        record = history.read_note_version(self.con, "n1", 1)
        self.assertEqual(record["snapshotSha256"], self.base.owner_record_sha256)
        obtained = self.project(record["note"])
        self.assertEqual(obtained, self.base)
        return obtained

    def persist_receipt(self):
        self.receipt_path.write_text(json.dumps({
            "tip": asdict(self.tip), "branches": self.receipts}, sort_keys=True),
            encoding="utf-8")

    def plan(self, draft):
        return lineage.review(self.con, NOTEBOOK, draft, self.tip)

    def commit_review(self, draft, plan):
        # Explicit fixture action only; no automation or auto-retry.
        self.assertEqual(plan, self.plan(draft))
        previous = self.tip
        self.tip = lineage.apply_review(self.con, NOTEBOOK, draft, previous,
                                        plan, previous.revision + 1)
        self.assertEqual(self.tip.revision, previous.revision + 1)
        self.assertNotEqual(self.tip.sha256, previous.sha256)
        version = history.read_note_version(self.con, "n1", self.tip.revision)
        self.assertEqual(self.project(version["note"]), self.current())
        self.persist_receipt()

    def refuse_review(self, draft, review, reason, tip=None):
        before = owner.reconstruct(self.con)
        with self.assertRaisesRegex((owner.Rejected, branches.Rejected), reason):
            lineage.apply_review(self.con, NOTEBOOK, draft, self.tip if tip is None else tip,
                                 review, self.tip.revision + 1)
        self.assertEqual(owner.reconstruct(self.con), before)

    def park(self, draft):
        self.assertNotIn(draft.branch_id, self.receipts)
        payload, digest = branches.pack_branch(draft)
        (Path(self.temp.name) / (draft.branch_id + ".bin")).write_bytes(payload)
        self.receipts[draft.branch_id] = digest
        self.persist_receipt()
        return draft

    def restore(self, branch_id):
        payload = (Path(self.temp.name) / (branch_id + ".bin")).read_bytes()
        draft = branches.unpack_branch(payload, reviewed_sha256=self.receipts[branch_id])
        self.assertEqual(draft.branch_id, branch_id)
        self.assertEqual(draft.base, self.verified_base())
        return draft

    def restart_database(self):
        previous_tip = self.tip
        self.con.close()
        # Fresh read-only process eagerly recovers every separately hashed
        # parked branch using the reviewed tip; no synthesized witness.
        snippet = """
import json, pathlib, sqlite3, sys
sys.path.insert(0, sys.argv[1])
import offline_branch_candidate as b
import record_lineage_candidate as l
import record_history_candidate as h
p=pathlib.Path(sys.argv[3])
receipt=json.loads(p.read_text(encoding="utf-8"))
tip=l.Tip(**receipt["tip"])
out={}
with sqlite3.connect(pathlib.Path(sys.argv[2]).as_uri()+"?mode=ro", uri=True) as con:
    for name,digest in receipt["branches"].items():
        draft=b.unpack_branch((p.parent/(name+".bin")).read_bytes(),reviewed_sha256=digest)
        assert draft.branch_id==name
        plan=l.review(con,tip.notebook,draft,tip)
        out[name]={"sha256":draft.sha256,"sequence":draft.sequence,
                   "status":plan.status,"conflicts":list(plan.conflicts),
                   "content":plan.proposed_content,
                   "current":plan.reviewed_current_sha256}
    refs=h.resolve_composition(con,"c1")["references"]
    print(json.dumps({"tip":receipt["tip"],"branches":out,
                      "resolved":[r["resolvedRevision"] for r in refs],
                      "checkpoint":h.read_composition_checkpoint(con,1)}))
"""
        observed = json.loads(subprocess.check_output([
            sys.executable, "-B", "-c", snippet, str(ROOT / "scripts/notes"),
            str(self.path), str(self.receipt_path)], text=True))
        self.con = sqlite3.connect(self.path)
        persisted = json.loads(self.receipt_path.read_text(encoding="utf-8"))
        self.tip = lineage.Tip(**persisted["tip"])
        self.receipts = persisted["branches"]
        self.assertEqual(self.tip, previous_tip)
        self.assertEqual(observed["tip"], asdict(self.tip))
        self.assertEqual(observed["resolved"], [self.tip.revision, 1])
        self.assertEqual(observed["checkpoint"], self.first_checkpoint)
        for ident, digest in self.receipts.items():
            draft = self.restore(ident)
            plan = self.plan(draft)
            self.assertEqual(observed["branches"][ident], {
                "sha256": digest, "sequence": draft.sequence,
                "status": plan.status, "conflicts": list(plan.conflicts),
                "content": list(plan.proposed_content) if plan.proposed_content is not None else None,
                "current": plan.reviewed_current_sha256})
        self.assertEqual(self.con.execute("PRAGMA integrity_check").fetchone(), ("ok",))
        self.assertEqual(self.con.execute("PRAGMA foreign_key_check").fetchall(), [])
        self.assertEqual(self.current().revision, self.tip.revision)

    def assert_view(self, live_rev):
        view = history.resolve_composition(self.con, self.composition)
        actual = {r["slotId"]: r["resolvedRevision"] for r in view["references"]}
        self.assertEqual(actual, {"r1": live_rev, "r2": 1})
        titles = {r["slotId"]: r["title"] for r in view["references"]}
        self.assertEqual(titles, {"r1": self.current().title, "r2": self.base.title})
        self.assertEqual(history.read_composition_checkpoint(
            self.con, self.first_checkpoint["checkpointId"]), self.first_checkpoint)

    def test_three_branches_disjoint_and_conflicting_across_database_restart(self):
        title = self.park(branches.start_branch(self.base, "branch-title", "Title edit", self.base.body))
        body = self.park(branches.start_branch(self.base, "branch-body", self.base.title, "Body edit 🌲\r\n"))
        conflict = branches.start_branch(self.base, "branch-conflict", self.base.title, "Initial competing edit")
        conflict = self.park(branches.edit_branch(conflict, conflict.sha256, self.base.title, "Other body edit"))
        title_before, body_before, conflict_before = (branches.pack_branch(x) for x in (title, body, conflict))
        initial_body_review = self.plan(body)
        initial_conflict_review = self.plan(conflict)
        self.assertEqual(initial_body_review.status, "REVIEW")
        self.assertEqual(initial_conflict_review.status, "REVIEW")
        self.refuse_review(conflict, initial_body_review, "REVIEW_CHANGED")
        initial_tip = self.tip
        self.commit_review(title, self.plan(title))
        self.assert_view(2)
        self.restart_database()
        title, body, conflict = (self.restore(x) for x in ("branch-title", "branch-body", "branch-conflict"))
        self.assertEqual([x.sequence for x in (title, body, conflict)], [1, 1, 2])
        # Earlier review cannot overwrite the first client's accepted title.
        self.refuse_review(body, initial_body_review, "REVIEWED_TIP_MISMATCH", tip=initial_tip)
        self.refuse_review(body, initial_body_review, "REVIEW_CHANGED")
        with self.assertRaisesRegex(owner.Rejected, "STALE_REVISION"):
            owner.edit_note(self.con, "n1", initial_body_review.current.revision,
                            *initial_body_review.proposed_content, 3)
        self.assertEqual(self.current().content, ("Title edit", self.base.body))
        # The disjoint edit is planned anew against the observed latest owner.
        reviewed_body = self.plan(body)
        self.assertEqual(reviewed_body.proposed_content, ("Title edit", body.body))
        # A partial owner/history/lineage write must roll back together.
        before = owner.reconstruct(self.con)
        before_tip = self.tip
        before_receipt = self.receipt_path.read_bytes()
        before_history = history.note_history(self.con, "n1")
        before_edges = self.con.execute("SELECT * FROM lineage_candidate_edges ORDER BY revision").fetchall()
        self.con.execute("""CREATE TEMP TRIGGER fail_merge_edge BEFORE INSERT ON lineage_candidate_edges
            WHEN NEW.revision=3 BEGIN SELECT RAISE(ABORT,'fixture interrupted merge'); END""")
        with self.assertRaisesRegex(sqlite3.IntegrityError, "fixture interrupted merge"):
            self.commit_review(body, reviewed_body)
        self.assertEqual(owner.reconstruct(self.con), before)
        self.assertEqual(self.tip, before_tip)
        self.assertEqual(self.receipt_path.read_bytes(), before_receipt)
        self.assertEqual(history.note_history(self.con, "n1"), before_history)
        with self.assertRaisesRegex(owner.Rejected, "VERSION_NOT_CAPTURED"):
            history.read_note_version(self.con, "n1", 3)
        self.assertEqual(self.con.execute("SELECT * FROM lineage_candidate_edges ORDER BY revision").fetchall(),
                         before_edges)
        self.assert_view(2)
        self.restart_database()  # TEMP trigger retires; the pending draft survives.
        body = self.restore("branch-body")
        # Explicit re-review after the failure; candidate does not retry.
        self.assertEqual(self.plan(body), reviewed_body)
        self.commit_review(body, self.plan(body))
        self.assert_view(3)
        with self.assertRaisesRegex(owner.Rejected, "STALE_SOURCE_REVISIONS"):
            history.capture_composition(self.con, self.composition, 2, {"r1": 2, "r2": 1})
        latest_checkpoint = history.capture_composition(
            self.con, self.composition, 2, {"r1": 3, "r2": 1})
        self.assertNotEqual(latest_checkpoint["manifestSha256"], self.first_checkpoint["manifestSha256"])
        self.restart_database()
        conflict = self.restore("branch-conflict")
        self.refuse_review(conflict, initial_conflict_review, "REVIEW_CHANGED")
        current = self.current()
        outcome = self.plan(conflict)
        self.assertEqual((outcome.status, outcome.conflicts, outcome.proposed_content),
                         ("CONFLICT", ("body",), None))
        self.assertEqual(outcome.branch, conflict)
        self.assertEqual(outcome.branch.base, self.base)
        self.assertEqual(outcome.current, current)
        self.assertEqual(outcome.current.content, ("Title edit", body.body))
        self.assertEqual(outcome.branch.body, "Other body edit")
        self.refuse_review(conflict, outcome, "REVIEW_REQUIRED")
        self.assertEqual(self.current(), current)
        self.assert_view(3)
        self.assertEqual(history.read_composition_checkpoint(
            self.con, latest_checkpoint["checkpointId"]), latest_checkpoint)
        self.assertEqual([branches.pack_branch(self.restore(i)) for i in
                          ("branch-title", "branch-body", "branch-conflict")],
                         [title_before, body_before, conflict_before])
        self.assertEqual(owner.note_detail(self.con, "n2"), self.neighbor)
        row = owner.note_detail(self.con, "n1")
        self.assertEqual((row["favorite"], row["tags"], row["links"]), (True, ["fixture"], ["n2"]))

    def test_two_distinct_equal_drafts_never_alias_or_rewrite_owner(self):
        first = self.park(branches.start_branch(self.base, "same-a", "Shared title", self.base.body))
        second = self.park(branches.start_branch(self.base, "same-b", "Shared title", self.base.body))
        self.assertNotEqual(first.sha256, second.sha256)
        original_review = self.plan(first)
        self.refuse_review(second, original_review, "REVIEW_CHANGED")
        with self.assertRaisesRegex(branches.Rejected, "RECOVERY_DIGEST_MISMATCH"):
            branches.unpack_branch(branches.pack_branch(first)[0],
                                   reviewed_sha256=self.receipts[second.branch_id])
        self.commit_review(first, original_review)
        self.restart_database()
        second = self.restore("same-b")
        current = self.current()
        no_change = self.plan(second)
        self.assertEqual(no_change.status, "NO_CHANGE")
        self.assertIsNone(no_change.proposed_content)
        self.refuse_review(second, no_change, "REVIEW_REQUIRED")
        self.assertEqual(self.current(), current)
        self.assertEqual(self.current().revision, 2)
        self.assert_view(2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
