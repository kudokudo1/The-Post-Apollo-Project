#!/usr/bin/env python3
"""Detached branch candidate plus existing SQLite owner transaction rehearsal."""
from dataclasses import replace
import hashlib
import json
from pathlib import Path
import sqlite3
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import offline_branch_candidate as b
import record_storage_candidate as owner


def projection(title="Original", body="# Heading\n\nA🌲\n", revision=3, notebook="fixture-a",
               note_id="n1", record_hash=None):
    if record_hash is None:
        record_hash = owner.digest({"id": note_id, "revision": revision, "title": title, "body": body})
    return b.Projection(notebook, note_id, revision, record_hash, title, body)


def ancestry(base, current):
    # Synthetic trusted-owner test witness; no production history is assumed.
    return b.OwnerAncestryEvidence(base.sha256, current.sha256)


class BranchTests(unittest.TestCase):
    def setUp(self):
        self.base = projection()
        self.branch = b.start_branch(self.base, "branch-1", self.base.title, "Offline🌲\r\n")

    def assert_refused(self, reason, fn):
        with self.assertRaises(b.Rejected) as raised:
            fn()
        self.assertEqual(str(raised.exception), reason)

    def plan(self, current, *, base=None, witness=True, branch=None):
        return b.plan_reconciliation(
            self.branch if branch is None else branch, current,
            verified_base=self.base if base is None else base,
            ancestry=ancestry(self.base, current) if witness and current is not None else None)

    def test_first_actual_edit_and_exact_branch_cas(self):
        self.assert_refused("NO_OFFLINE_CHANGE", lambda: b.start_branch(
            self.base, "cached", self.base.title, self.base.body))
        newer = b.edit_branch(self.branch, self.branch.sha256, "New title", "New body")
        self.assertEqual(newer.base, self.base)
        self.assertEqual(newer.branch_id, self.branch.branch_id)
        self.assertEqual(newer.sequence, 2)
        self.assertNotEqual(newer.sha256, self.branch.sha256)
        self.assert_refused("BRANCH_CHANGED", lambda: b.edit_branch(
            newer, self.branch.sha256, "Other", "Other"))
        self.assert_refused("NO_OFFLINE_CHANGE", lambda: b.edit_branch(
            newer, newer.sha256, newer.title, newer.body))

    def test_exact_fast_forward_is_review_not_authority(self):
        plan = self.plan(self.base, witness=False)
        self.assertEqual(plan.status, "REVIEW")
        self.assertEqual(plan.reviewed_current_sha256, self.base.sha256)
        self.assertEqual(plan.proposed_content, self.branch.content)
        self.assertTrue(b.review_matches(plan, self.branch, self.base, verified_base=self.base))
        self.assertEqual(self.branch.base.revision, 3)

    def test_different_fields_merge_without_losing_remote_title(self):
        remote = projection(title="Changed title", revision=4)
        plan = self.plan(remote)
        self.assertEqual(plan.status, "REVIEW")
        self.assertEqual(plan.proposed_content, ("Changed title", self.branch.body))
        self.assertEqual(plan.current, remote)
        self.assertEqual(plan.branch, self.branch)
        # Same body but changed remote metadata/revision is not a stale fast-forward.
        remote_metadata_changed = replace(self.base, revision=4, owner_record_sha256="f" * 64)
        self.assertEqual(self.plan(remote_metadata_changed).proposed_content, self.branch.content)
        self.assertEqual(self.plan(remote_metadata_changed).current.revision, 4)

    def test_concurrent_body_edits_preserve_both_no_merge(self):
        remote = projection(body="Remote edit\n", revision=4)
        plan = self.plan(remote)
        self.assertEqual((plan.status, plan.conflicts, plan.proposed_content),
                         ("CONFLICT", ("body",), None))
        self.assertEqual(plan.branch.body, "Offline🌲\r\n")
        self.assertEqual(plan.current.body, "Remote edit\n")
        self.assertEqual(plan.branch.base.body, "# Heading\n\nA🌲\n")

    def test_concurrent_title_and_body_conflict_no_partial_merge(self):
        branch = b.edit_branch(self.branch, self.branch.sha256, "Local title", "Local body")
        remote = projection(title="Remote title", body="Remote body", revision=4)
        plan = self.plan(remote, branch=branch)
        self.assertEqual(plan.conflicts, ("title", "body"))
        self.assertIsNone(plan.proposed_content)

    def test_equal_results_and_reverted_branch_do_not_rewrite(self):
        remote = projection(body=self.branch.body, revision=4)
        equal = self.plan(remote)
        self.assertEqual(equal.status, "NO_CHANGE")
        self.assertIsNone(equal.proposed_content)
        reverted = b.edit_branch(self.branch, self.branch.sha256, *self.base.content)
        self.assertEqual(self.plan(projection(title="New", revision=4), branch=reverted).status,
                         "NO_CHANGE")

    def test_missing_foreign_and_regressed_identity_hold(self):
        self.assertEqual(self.plan(None).reason, "CURRENT_DOCUMENT_UNAVAILABLE")
        self.assertEqual(self.plan(projection(notebook="fixture-b")).reason, "DOCUMENT_IDENTITY_MISMATCH")
        self.assertEqual(self.plan(projection(note_id="n2")).reason, "DOCUMENT_IDENTITY_MISMATCH")
        self.assertEqual(self.plan(projection(revision=2)).reason, "REVISION_REGRESSED")
        self.assertEqual(self.plan(projection(body="changed")).reason, "SAME_REVISION_CHANGED")
        self.assertEqual(self.plan(replace(self.base, owner_record_sha256="a" * 64)).reason,
                         "SAME_REVISION_CHANGED")

    def test_missing_changed_and_unsupported_history_hold(self):
        remote = projection(revision=4)
        self.assertEqual(b.plan_reconciliation(self.branch, remote, verified_base=None).reason,
                         "BASE_NOT_VERIFIED")
        self.assertEqual(self.plan(remote, base=replace(self.base, owner_record_sha256="a" * 64)).reason,
                         "BASE_NOT_VERIFIED")
        self.assertEqual(self.plan(remote, witness=False).reason, "ANCESTRY_NOT_VERIFIED")
        invalid_witness = ancestry(self.base, projection(revision=5))
        self.assertEqual(b.plan_reconciliation(self.branch, remote, verified_base=self.base,
                         ancestry=invalid_witness).reason, "ANCESTRY_NOT_VERIFIED")

    def test_review_stale_on_branch_or_current_change(self):
        remote = projection(title="Remote title", revision=4)
        plan = self.plan(remote)
        self.assertTrue(b.review_matches(plan, self.branch, remote, verified_base=self.base,
                                        ancestry=ancestry(self.base, remote)))
        newer = b.edit_branch(self.branch, self.branch.sha256, *("Local title", "New draft"))
        self.assertFalse(b.review_matches(plan, newer, remote, verified_base=self.base,
                                         ancestry=ancestry(self.base, remote)))
        newer_remote = replace(remote, revision=5, owner_record_sha256="b" * 64)
        self.assertFalse(b.review_matches(plan, self.branch, newer_remote, verified_base=self.base,
                                         ancestry=ancestry(self.base, newer_remote)))

    def test_versioned_backup_recovery_exact_and_tamper(self):
        branch = b.edit_branch(self.branch, self.branch.sha256, "Title 📝", "a\r\nb\t🌲\n")
        raw, digest = b.pack_branch(branch)
        self.assertEqual(digest, branch.sha256)
        restored = b.unpack_branch(raw, reviewed_sha256=digest)
        self.assertEqual(restored, branch)
        self.assertEqual(b.pack_branch(restored), (raw, digest))
        for bad in (raw[:-1], raw + b" ", raw.replace(b"branch-1", b"branch-2")):
            self.assert_refused("RECOVERY_DIGEST_MISMATCH",
                                lambda bad=bad: b.unpack_branch(bad, reviewed_sha256=digest))
        self.assert_refused("RECOVERY_DIGEST_MISMATCH",
                            lambda: b.unpack_branch(raw, reviewed_sha256=None))

    def test_digest_does_not_override_content_validation(self):
        raw, _ = b.pack_branch(self.branch)
        def load(data):
            return b.unpack_branch(data, reviewed_sha256=hashlib.sha256(data).hexdigest())
        dup = b'{"kind":"notes-markdown-branch-v1","kind":"notes-markdown-branch-v1","branch":{}}'
        self.assert_refused("DUPLICATE_ENVELOPE_FIELD", lambda: load(dup))
        data = json.loads(raw)
        data["kind"] = "future"
        self.assert_refused("UNSUPPORTED_ENVELOPE", lambda: load(json.dumps(data).encode()))
        data["kind"] = "notes-markdown-branch-v1"
        data["branch"]["unexpected"] = True
        self.assert_refused("INVALID_ENVELOPE_FIELDS", lambda: load(json.dumps(data).encode()))
        self.assert_refused("NONCANONICAL_ENVELOPE", lambda: load(raw + b" "))
        self.assert_refused("INVALID_ENVELOPE_JSON", lambda: load(b"\xff"))

    def test_explicit_fork_distinct_lineage_not_an_edit(self):
        self.assert_refused("FORK_REQUIRES_NEW_IDENTITY",
                            lambda: b.propose_fork(self.branch, self.base.notebook, self.base.note_id))
        fork = b.propose_fork(self.branch, self.base.notebook, "n5")
        self.assertEqual((fork.target_note_id, fork.initial_revision), ("n5", 1))
        self.assertEqual(fork.origin, self.base)
        self.assertEqual(fork.origin_branch_sha256, self.branch.sha256)
        self.assertEqual((fork.title, fork.body), self.branch.content)
        self.assertEqual(self.branch.base.note_id, "n1")

    def test_invalid_unicode_ids_bounds_and_type(self):
        for title, body in (("Bad\nTitle", ""), ("Name", "\ud800"),
                            ("Name", "\x00"), ("Name", "😀" * (b.MAX_BODY_UNITS // 2 + 1))):
            self.assert_refused("INVALID_MARKDOWN_CONTENT",
                                lambda title=title, body=body: projection(title=title, body=body, record_hash="a" * 64))
        for bad in ("n0", "n0001", "f1", "n1000000001"):
            self.assert_refused("INVALID_OWNER_PROJECTION", lambda bad=bad: projection(note_id=bad))
        self.assert_refused("INVALID_OWNER_PROJECTION", lambda: projection(revision=True))
        self.assert_refused("OWNER_PROJECTION_REQUIRED", lambda: b.start_branch({}, "b", "T", "B"))

    def test_existing_owner_merge_and_stale_revision_preserve_metadata(self):
        # Use real candidate SQLite APIs; only a disposable in-memory notebook.
        con = sqlite3.connect(":memory:")
        self.addCleanup(con.close)
        owner.rehearse_import(con, {
            "version": 4, "nextId": 3, "nextFolderId": 2,
            "folders": [{"id": "f1", "name": "Project", "parentId": None, "revision": 1}],
            "notes": [
                {"id": "n1", "title": "First", "body": "base", "revision": 1,
                 "createdAtMs": 1, "updatedAtMs": 1, "folderId": "f1",
                 "favorite": False, "tags": ["kept"], "links": ["n2"]},
                {"id": "n2", "title": "Neighbor", "body": "untouched", "revision": 1,
                 "createdAtMs": 1, "updatedAtMs": 1, "folderId": None,
                 "favorite": False, "tags": [], "links": []}
            ]})
        def read():
            row = owner.note_detail(con, "n1")
            return projection(row["title"], row["body"], row["revision"], record_hash=owner.digest(row))
        base = read()
        local = b.start_branch(base, "offline", base.title, "offline 🌲")
        before_other = owner.note_detail(con, "n2")
        owner.edit_note(con, "n1", 1, "Remote title", base.body, 2)
        current = read()
        plan = b.plan_reconciliation(local, current, verified_base=base, ancestry=ancestry(base, current))
        self.assertEqual(plan.status, "REVIEW")
        self.assertEqual(plan.proposed_content, ("Remote title", "offline 🌲"))
        # Planning is pure; owner receives only its normal exact revision + title/body.
        self.assertEqual(read(), current)
        owner.set_metadata(con, "n1", 2, ["newtag"], True, 3)
        newer = read()
        self.assertFalse(b.review_matches(plan, local, newer, verified_base=base,
                                         ancestry=ancestry(base, newer)))
        with self.assertRaisesRegex(owner.Rejected, "STALE_REVISION"):
            owner.edit_note(con, "n1", plan.current.revision, *plan.proposed_content, 4)
        # Explicit human/system re-review in fixture, not an automatic retry.
        later = b.plan_reconciliation(local, newer, verified_base=base, ancestry=ancestry(base, newer))
        self.assertEqual(later.status, "REVIEW")
        self.assertEqual(owner.edit_note(con, "n1", newer.revision, *later.proposed_content, 4),
                         {"id": "n1", "revision": 4})
        row = owner.note_detail(con, "n1")
        self.assertEqual((row["title"], row["body"]), later.proposed_content)
        self.assertEqual((row["tags"], row["favorite"], row["folderId"], row["links"]),
                         (["newtag"], True, "f1", ["n2"]))
        self.assertEqual(owner.note_detail(con, "n2"), before_other)
        self.assertEqual(con.execute("PRAGMA integrity_check").fetchone(), ("ok",))


if __name__ == "__main__":
    unittest.main(verbosity=2)
