#!/usr/bin/env python3
"""Multiple independently parked Markdown drafts, with a real disposable Notes owner.

This is a candidate-level rehearsal, not a branch database or synchronization
implementation. The test holds exact observed owner transitions; production
ancestry must come from the owner (the separate witnessed-lineage candidate).
"""
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import offline_branch_candidate as branches
import record_storage_candidate as owner
import record_history_candidate as history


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
        self.base = self.capture()
        self.neighbor = owner.note_detail(self.con, "n2")
        self.observed = [self.base]
        self.receipts = {}
        self.composition = history.create_composition(self.con, "Research view")["id"]
        history.replace_references(self.con, self.composition, 1, [
            {"slotId": "r1", "noteId": "n1", "pinnedRevision": None},
            {"slotId": "r2", "noteId": "n1", "pinnedRevision": 1},
        ])
        self.first_checkpoint = history.capture_composition(
            self.con, self.composition, 2, {"r1": 1, "r2": 1})

    @staticmethod
    def project(row):
        return branches.Projection("fixture-notebook", row["id"], row["revision"],
                                   owner.digest(row), row["title"], row["body"])

    def current(self):
        return self.project(owner.note_detail(self.con, "n1"))

    def capture(self):
        current = self.current()
        version = history.capture_note_version(self.con, "n1", current.revision)
        self.assertEqual(version["snapshotSha256"], current.owner_record_sha256)
        self.assertEqual(self.project(version["note"]), current)
        return current

    def verified_base(self):
        record = history.read_note_version(self.con, "n1", 1)
        self.assertEqual(record["snapshotSha256"], self.base.owner_record_sha256)
        obtained = self.project(record["note"])
        self.assertEqual(obtained, self.base)
        return obtained

    def witness(self):
        # Fixture-only observed sequential owner commits are deliberately
        # retained outside the database. History snapshots alone do not prove
        # ancestry, and a revision increase is not accepted as such.
        self.assertEqual(self.current(), self.observed[-1])
        self.assertEqual(self.verified_base(), self.observed[0])
        for index, observed in enumerate(self.observed):
            self.assertEqual(observed.revision, index + 1)
            version = history.read_note_version(self.con, "n1", index + 1)
            self.assertEqual(self.project(version["note"]), observed)
        return branches.OwnerAncestryEvidence(self.base.sha256, self.observed[-1].sha256)

    def plan(self, draft):
        return branches.plan_reconciliation(draft, self.current(),
                   verified_base=self.verified_base(), ancestry=self.witness())

    def commit_review(self, draft, plan):
        # Explicit fixture action only; no automation or auto-retry.
        self.assertTrue(branches.review_matches(plan, draft, self.current(),
                        verified_base=self.verified_base(), ancestry=self.witness()))
        self.assertEqual(owner.edit_note(self.con, "n1", plan.current.revision,
                         *plan.proposed_content, plan.current.revision + 1),
                         {"id": "n1", "revision": plan.current.revision + 1})
        self.observed.append(self.capture())

    def park(self, draft):
        self.assertNotIn(draft.branch_id, self.receipts)
        payload, digest = branches.pack_branch(draft)
        (Path(self.temp.name) / (draft.branch_id + ".bin")).write_bytes(payload)
        self.receipts[draft.branch_id] = digest
        return draft

    def restore(self, branch_id):
        payload = (Path(self.temp.name) / (branch_id + ".bin")).read_bytes()
        draft = branches.unpack_branch(payload, reviewed_sha256=self.receipts[branch_id])
        self.assertEqual(draft.branch_id, branch_id)
        self.assertEqual(draft.base, self.verified_base())
        return draft

    def restart_database(self):
        self.con.close()
        self.con = sqlite3.connect(self.path)
        self.assertEqual(self.con.execute("PRAGMA integrity_check").fetchone(), ("ok",))
        self.assertEqual(self.current(), self.observed[-1])

    def assert_view(self, live_rev):
        view = history.resolve_composition(self.con, self.composition)
        actual = {r["slotId"]: r["resolvedRevision"] for r in view["references"]}
        self.assertEqual(actual, {"r1": live_rev, "r2": 1})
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
        self.assertFalse(branches.review_matches(initial_body_review, conflict, self.current(),
                        verified_base=self.base, ancestry=self.witness()))
        self.commit_review(title, self.plan(title))
        self.assert_view(2)
        self.restart_database()
        title, body, conflict = (self.restore(x) for x in ("branch-title", "branch-body", "branch-conflict"))
        self.assertEqual([x.sequence for x in (title, body, conflict)], [1, 1, 2])
        # Earlier review cannot overwrite the first client's accepted title.
        self.assertFalse(branches.review_matches(initial_body_review, body, self.current(),
                        verified_base=self.base, ancestry=self.witness()))
        with self.assertRaisesRegex(owner.Rejected, "STALE_REVISION"):
            owner.edit_note(self.con, "n1", initial_body_review.current.revision,
                            *initial_body_review.proposed_content, 3)
        self.assertEqual(self.current().content, ("Title edit", self.base.body))
        # The disjoint edit is planned anew against the observed latest owner.
        reviewed_body = self.plan(body)
        self.assertEqual(reviewed_body.proposed_content, ("Title edit", body.body))
        self.commit_review(body, reviewed_body)
        self.assert_view(3)
        with self.assertRaisesRegex(owner.Rejected, "STALE_SOURCE_REVISIONS"):
            history.capture_composition(self.con, self.composition, 2, {"r1": 2, "r2": 1})
        latest_checkpoint = history.capture_composition(
            self.con, self.composition, 2, {"r1": 3, "r2": 1})
        self.assertNotEqual(latest_checkpoint["manifestSha256"], self.first_checkpoint["manifestSha256"])
        self.restart_database()
        conflict = self.restore("branch-conflict")
        self.assertFalse(branches.review_matches(initial_conflict_review, conflict, self.current(),
                        verified_base=self.base, ancestry=self.witness()))
        current = self.current()
        outcome = self.plan(conflict)
        self.assertEqual((outcome.status, outcome.conflicts, outcome.proposed_content),
                         ("CONFLICT", ("body",), None))
        self.assertEqual(outcome.branch, conflict)
        self.assertEqual(outcome.branch.base, self.base)
        self.assertEqual(outcome.current, current)
        self.assertEqual(outcome.current.content, ("Title edit", body.body))
        self.assertEqual(outcome.branch.body, "Other body edit")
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
        self.assertFalse(branches.review_matches(original_review, second, self.base,
                        verified_base=self.base, ancestry=self.witness()))
        with self.assertRaisesRegex(branches.Rejected, "RECOVERY_DIGEST_MISMATCH"):
            branches.unpack_branch(branches.pack_branch(first)[0],
                                   reviewed_sha256=self.receipts[second.branch_id])
        self.commit_review(first, original_review)
        self.restart_database()
        second = self.restore("same-b")
        current = self.current()
        self.assertEqual(self.plan(second).status, "NO_CHANGE")
        self.assertIsNone(self.plan(second).proposed_content)
        self.assertEqual(self.current(), current)
        self.assertEqual(self.current().revision, 2)
        self.assert_view(2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
