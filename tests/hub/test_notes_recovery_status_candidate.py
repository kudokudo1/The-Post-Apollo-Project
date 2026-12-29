#!/usr/bin/env python3
"""Actual disposable owner/backup/lineage observations; no live data."""
import copy
import json
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import json_writer_authority as gate
import offline_branch_candidate as b
import record_storage_candidate as records
import record_history_candidate as h
import record_lineage_candidate as l
import recovery_status_candidate as recovery


PRIVATE_TITLE = "Fixture-private-title-308"
PRIVATE_BODY = "Fixture-private-body-601 🌲"
PRIVATE_BRANCH = "Fixture-offline-private-759"
NOTEBOOK = "fixture-notebook-private-706"
DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": PRIVATE_TITLE, "body": PRIVATE_BODY,
                  "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                  "folderId": None, "favorite": True, "tags": ["fixture"], "links": []}]}


def text(doc):
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def files(root):
    return {str(p.relative_to(root)): p.read_bytes() for p in root.rglob("*") if p.is_file()}


class RecoveryProjection(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="notes-recovery-fixture-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.owner_root = self.root / "owner"
        self.owner_root.mkdir(mode=0o700)
        self.attempt = self.root / "attempt"
        self.attempt.mkdir(mode=0o700)

    @staticmethod
    def no_authority(status):
        assert status["owner"] == "notes"
        assert status["version"] == 1
        assert status["statusOnly"] is True and status["localEvidenceOnly"] is True
        for key in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                    "liveWriteReady", "canCapture", "canDecrypt", "canPreview",
                    "canClear", "canRestore", "canWriteNotes"):
            assert status[key] is False, key
        assert status["offsiteStatus"] == "NOT_ENROLLED"
        assert status["keyringStatus"] == "NOT_INSPECTED_BY_NOTES"

    def redacted(self, value, *forbidden):
        self.no_authority(value)
        encoded = json.dumps(value, ensure_ascii=False)
        for secret in (PRIVATE_TITLE, PRIVATE_BODY, PRIVATE_BRANCH, NOTEBOOK,
                       str(self.root), '"n1"', "fixture-branch-private", *forbidden):
            self.assertNotIn(secret, encoded)
        self.assertTrue(all(type(v) in (str, bool, int) for v in value.values()))

    def create_json(self):
        self.assertEqual(gate.load(self.owner_root)["sourceHash"], "ABSENT")
        return gate.save(self.owner_root, "ABSENT", text(DOC))["sourceHash"]

    def update_json(self, expected):
        newer = copy.deepcopy(DOC)
        newer["notes"][0]["revision"] = 2
        newer["notes"][0]["updatedAtMs"] = 2
        newer["notes"][0]["body"] = PRIVATE_BODY + " changed"
        return gate.save(self.owner_root, expected, text(newer))["sourceHash"]

    def test_uninitialized_busy_and_locked_owner_never_initialize_or_retry(self):
        original = files(self.root)
        with patch.object(gate.migration, "inspect") as untouched:
            no_owner = recovery.observe_json_recovery(self.owner_root, "ABSENT", self.attempt)
            self.assertEqual(no_owner["sourceStatus"], "JSON_AUTHORITY_NOT_INITIALIZED")
            self.assertEqual(no_owner["backupStatus"], "NOT_INSPECTED")
            untouched.assert_not_called()
        self.assertEqual(files(self.root), original)
        self.redacted(no_owner)
        reviewed = self.create_json()
        before = files(self.root)
        with gate.ownership(self.owner_root):
            busy = recovery.observe_json_recovery(self.owner_root, reviewed, self.attempt)
        self.assertEqual(busy["sourceStatus"], "JSON_OWNER_BUSY")
        self.assertEqual(files(self.root), before)
        self.redacted(busy, reviewed)
        gate.freeze_json(self.owner_root, reviewed)
        frozen = files(self.root)
        locked = recovery.observe_json_recovery(self.owner_root, reviewed, self.attempt)
        self.assertEqual(locked["sourceStatus"], "JSON_AUTHORITY_REVIEW_REQUIRED")
        self.assertEqual(locked["backupStatus"], "NOT_INSPECTED")
        self.assertEqual(files(self.root), frozen)
        self.redacted(locked, reviewed)

    def test_verified_local_backup_exact_source_no_mutation_or_plaintext(self):
        reviewed = self.create_json()
        raw = (self.owner_root / gate.SOURCE).read_bytes()
        verified = gate.migration.rehearsal(self.attempt, raw)
        self.assertEqual(verified["sourceSha256"], reviewed)
        before = files(self.root)
        result = recovery.observe_json_recovery(self.owner_root, reviewed, self.attempt)
        self.assertEqual(result["sourceStatus"], "JSON_REVIEWED_SOURCE")
        self.assertEqual(result["backupStatus"], "LOCAL_BACKUP_MATCHES_REVIEWED_SOURCE")
        self.assertEqual(result["candidateStatus"], "VERIFIED_CANDIDATE_NOT_ACTIVE")
        self.assertEqual(result["lineageStatus"], "NOT_INSPECTED")
        self.assertEqual(files(self.root), before)
        self.redacted(result, reviewed, records.digest(DOC))
        # A status-only fresh process must also show no source/receipt data.
        snippet = """
import json, pathlib, sys
sys.path.insert(0,sys.argv[1])
import recovery_status_candidate as r
print(json.dumps(r.observe_json_recovery(pathlib.Path(sys.argv[2]),
                                         sys.argv[3],pathlib.Path(sys.argv[4]))))
"""
        reopened = json.loads(subprocess.check_output([
            sys.executable, "-B", "-c", snippet, str(ROOT / "scripts/notes"),
            str(self.owner_root), reviewed, str(self.attempt)], text=True))
        self.assertEqual(reopened, result)
        self.assertEqual(files(self.root), before)
        self.redacted(reopened, reviewed)

    def test_older_backup_and_intervening_writer_are_distinct_holds(self):
        old = self.create_json()
        raw = (self.owner_root / gate.SOURCE).read_bytes()
        gate.migration.rehearsal(self.attempt, raw)
        inspected = gate.migration.inspect

        def intervening(path):
            # The status observer must release the existing writer lock during
            # independent backup inspection, then recheck the exact source.
            self.update_json(old)
            return inspected(path)

        with patch.object(gate.migration, "inspect", side_effect=intervening):
            changed = recovery.observe_json_recovery(self.owner_root, old, self.attempt)
        self.assertEqual(changed["sourceStatus"], "SOURCE_CHANGED")
        self.assertEqual(changed["backupStatus"], "NOT_INSPECTED")
        self.redacted(changed, old)
        current = gate.load(self.owner_root)["sourceHash"]
        before = files(self.root)
        self.assertNotEqual(current, old)
        stale = recovery.observe_json_recovery(self.owner_root, current, self.attempt)
        self.assertEqual(stale["sourceStatus"], "JSON_REVIEWED_SOURCE")
        self.assertEqual(stale["backupStatus"], "LOCAL_BACKUP_STALE")
        self.assertEqual(stale["candidateStatus"], "VERIFIED_OLDER_CANDIDATE_NOT_ACTIVE")
        self.assertEqual(files(self.root), before)
        self.redacted(stale, old, current)
        self.assertEqual((self.attempt / "backup.json").read_bytes(), raw)

    def test_partial_backup_receipt_is_not_matching_current_source(self):
        reviewed = self.create_json()
        raw = (self.owner_root / gate.SOURCE).read_bytes()

        def interrupt(phase):
            if phase == "BACKUP_VERIFIED":
                raise RuntimeError("fixture interruption")

        with self.assertRaisesRegex(RuntimeError, "fixture interruption"):
            gate.migration.rehearsal(self.attempt, raw, interrupt)
        before = files(self.root)
        result = recovery.observe_json_recovery(self.owner_root, reviewed, self.attempt)
        self.assertEqual(result["backupStatus"], "LOCAL_BACKUP_VERIFIED_UNBOUND")
        self.assertEqual(result["candidateStatus"], "RECOVERY_REVIEW")
        self.assertEqual(files(self.root), before)
        self.redacted(result, reviewed)
        (self.attempt / "backup.json").write_bytes(b"malformed fixture")
        before = files(self.root)
        bad = recovery.observe_json_recovery(self.owner_root, reviewed, self.attempt)
        self.assertEqual(bad["backupStatus"], "LOCAL_BACKUP_UNVERIFIED")
        self.assertEqual(bad["candidateStatus"], "RECOVERY_REVIEW")
        self.assertEqual(files(self.root), before)
        self.redacted(bad, reviewed)

    def test_exact_empty_source_and_invalid_receipt_do_not_inspect_backup(self):
        self.assertEqual(gate.load(self.owner_root)["sourceHash"], "ABSENT")
        before = files(self.root)
        for expected, state in (("ABSENT", "JSON_SOURCE_EMPTY"),
                                ("untrusted secret", "SOURCE_REVIEW_REQUIRED"),
                                ("f" * 64, "SOURCE_CHANGED")):
            with patch.object(gate.migration, "inspect") as untouched:
                result = recovery.observe_json_recovery(self.owner_root, expected, self.attempt)
                untouched.assert_not_called()
            self.assertEqual(result["sourceStatus"], state)
            self.assertEqual(result["backupStatus"], "NOT_INSPECTED")
            self.redacted(result, expected)
        self.assertEqual(files(self.root), before)

    def setup_candidate(self):
        path = self.root / "disposable.db"
        with sqlite3.connect(path) as con:
            records.rehearse_import(con, DOC)
            h.initialize(con)
            l.initialize(con, NOTEBOOK)
            tip = l.enroll(con, NOTEBOOK, "n1", 1)
            row = records.note_detail(con, "n1")
            base = b.Projection(NOTEBOOK, "n1", 1, records.digest(row),
                                row["title"], row["body"])
            draft = b.start_branch(base, "fixture-branch-private", base.title, PRIVATE_BRANCH)
            h.create_composition(con, "Fixture composition")
            h.replace_references(con, "c1", 1, [
                {"slotId": "r1", "noteId": "n1", "pinnedRevision": None},
                {"slotId": "r2", "noteId": "n1", "pinnedRevision": 1}])
            cp = h.capture_composition(con, "c1", 2, {"r1": 1, "r2": 1})
        con.close()
        return path, tip, draft, cp

    def read_candidate(self, path, tip, draft, cp, *, raw=None, digest=None,
                       checkpoint_digest=None):
        packed, reviewed = b.pack_branch(draft)
        with sqlite3.connect(path.as_uri() + "?mode=ro", uri=True) as con:
            con.execute("PRAGMA query_only=ON")
            result = recovery.observe_candidate_recovery(
                con, NOTEBOOK, tip, packed if raw is None else raw,
                reviewed if digest is None else digest,
                checkpoint_id=cp["checkpointId"],
                reviewed_checkpoint_sha256=(cp["manifestSha256"] if checkpoint_digest is None
                                            else checkpoint_digest))
        con.close()
        self.redacted(result, reviewed, cp["manifestSha256"], tip.sha256)
        return result

    def test_witnessed_branch_conflict_and_checkpoint_status_read_only(self):
        path, base_tip, draft, cp = self.setup_candidate()
        with sqlite3.connect(path) as con:
            tip = l.owner_edit(con, NOTEBOOK, base_tip, "Fixture remote title",
                               PRIVATE_BODY, 2)
        con.close()
        before = files(self.root)
        result = self.read_candidate(path, tip, draft, cp)
        self.assertEqual(result["sourceStatus"], "NOT_INSPECTED")
        self.assertEqual(result["candidateStatus"], "CANDIDATE_NOT_ACTIVE")
        self.assertEqual(result["lineageStatus"], "LOCAL_LINEAGE_VERIFIED")
        self.assertEqual(result["branchStatus"], "LOCAL_BRANCH_EXPLICIT_REVIEW_REQUIRED")
        self.assertEqual(result["compositionStatus"], "LOCAL_COMPOSITION_VERIFIED")
        self.assertEqual(files(self.root), before)
        stale = self.read_candidate(path, base_tip, draft, cp)
        self.assertEqual(stale["lineageStatus"], "LINEAGE_REVIEW_REQUIRED")
        self.assertEqual(stale["branchStatus"], "BRANCH_HELD")
        self.assertEqual(stale["compositionStatus"], "NOT_INSPECTED")
        self.assertEqual(files(self.root), before)
        bad_envelope = self.read_candidate(path, tip, draft, cp, raw=b"bad")
        self.assertEqual(bad_envelope["branchStatus"], "BRANCH_RECEIPT_REVIEW_REQUIRED")
        bad_checkpoint = self.read_candidate(path, tip, draft, cp, checkpoint_digest="0" * 64)
        self.assertEqual(bad_checkpoint["compositionStatus"], "COMPOSITION_REVIEW_REQUIRED")
        self.assertEqual(files(self.root), before)
        with sqlite3.connect(path) as con:
            conflicting_tip = l.owner_edit(con, NOTEBOOK, tip, "Fixture remote title",
                                           "Fixture competing body", 3)
        con.close()
        before = files(self.root)
        conflict = self.read_candidate(path, conflicting_tip, draft, cp)
        self.assertEqual(conflict["branchStatus"], "LOCAL_BRANCH_CONFLICT_PRESERVED")
        self.assertEqual(conflict["compositionStatus"], "LOCAL_COMPOSITION_VERIFIED")
        self.assertEqual(files(self.root), before)

    def test_query_only_requirement_and_converged_branch_no_action(self):
        path, tip, draft, cp = self.setup_candidate()
        raw, digest = b.pack_branch(draft)
        with sqlite3.connect(path) as con:
            denied = recovery.observe_candidate_recovery(con, NOTEBOOK, tip, raw, digest)
            self.assertEqual(denied["candidateStatus"], "QUERY_ONLY_CANDIDATE_REQUIRED")
            self.redacted(denied, digest)
            reviewed = l.review(con, NOTEBOOK, draft, tip)
            tip = l.apply_review(con, NOTEBOOK, draft, tip, reviewed, 2)
        con.close()
        before = files(self.root)
        converged = self.read_candidate(path, tip, draft, cp)
        self.assertEqual(converged["branchStatus"], "LOCAL_BRANCH_ALREADY_CONVERGED")
        self.assertEqual(converged["lineageStatus"], "LOCAL_LINEAGE_VERIFIED")
        self.assertEqual(files(self.root), before)


if __name__ == "__main__":
    unittest.main(verbosity=2)
