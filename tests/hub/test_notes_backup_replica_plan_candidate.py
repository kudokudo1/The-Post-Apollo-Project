#!/usr/bin/env python3
"""Actual disposable PC owner/replica files; simulated NAS bytes only."""
import copy
import json
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import backup_replica_plan_candidate as p
import json_writer_authority as owner
import record_storage_candidate as records
import record_history_candidate as h
import record_lineage_candidate as l
import offline_branch_candidate as b

DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": "Private fixture", "body": "Private body",
                  "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                  "folderId": None, "favorite": False, "tags": [], "links": []}]}
SVG = b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'


class BackupReplica(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="notes-backup-replica-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.local = self.root / "pc"
        self.current = self.root / "notes"
        self.candidate = self.root / "candidate"
        for path in (self.local, self.current, self.candidate):
            path.mkdir(mode=0o700)
        self.sha = owner.load(self.current)["sourceHash"]
        self.sha = owner.save(self.current, self.sha, json.dumps(DOC))["sourceHash"]
        self.ref = owner.import_attachment_candidate(self.current, self.sha, "svg", SVG)["ref"]
        doc = copy.deepcopy(DOC)
        doc["notes"][0]["body"] += "\n![photo](" + self.ref + ")"
        doc["notes"][0]["revision"] = 2
        doc["notes"][0]["updatedAtMs"] = 2
        self.sha = owner.save(self.current, self.sha, json.dumps(doc))["sourceHash"]
        self.receipt = owner.prepare_attachment_backup_candidate(self.current, self.sha)
        self.snapshot = (self.current / owner.ACTIVATION_BACKUP).read_bytes()

    def files(self):
        return {str(f.relative_to(self.root)): f.read_bytes()
                for f in self.root.rglob("*") if f.is_file()}

    def plan(self, destinations=p.SLOTS, **kw):
        before = self.files()
        result = p.prepare_plan(self.current, self.sha, self.receipt, "active", destinations, **kw)
        self.assertEqual(self.files(), before)
        return result

    def replica(self, artifacts):
        for name, raw in artifacts.items():
            p.m.exclusive(self.local / name, raw)

    def setup_candidate(self):
        file = self.candidate / "candidate.db"
        p.m.exclusive(file, b"")
        with sqlite3.connect(file) as con:
            records.rehearse_import(con, DOC)
            h.initialize(con)
            l.initialize(con, "fixture-notebook")
            tip = l.enroll(con, "fixture-notebook", "n1", 1)
            row = records.note_detail(con, "n1")
            base = b.Projection("fixture-notebook", "n1", 1, records.digest(row),
                                row["title"], row["body"])
            draft = b.start_branch(base, "fixture-branch", base.title, "Offline body")
            tip = l.owner_edit(con, "fixture-notebook", tip, "Other title", row["body"], 2)
            h.create_composition(con, "Fixture")
            h.replace_references(con, "c1", 1, [
                {"slotId": "r1", "noteId": "n1", "pinnedRevision": None},
                {"slotId": "r2", "noteId": "n1", "pinnedRevision": 1}])
            cp = h.capture_composition(con, "c1", 2, {"r1": 2, "r2": 1})
        con.close()
        raw, digest = b.pack_branch(draft)
        p.m.exclusive(self.candidate / "branch.json", raw)
        return dict(lineage_root=self.candidate, reviewed_tip=tip,
                    reviewed_branch_sha256=digest, checkpoint_id=cp["checkpointId"],
                    checkpoint_sha256=cp["manifestSha256"])

    def test_both_independently_reviewed_without_authority(self):
        plan = self.plan()
        self.assertEqual(plan.source_sha256, self.sha)
        self.assertEqual(plan.artifacts[0].sha256, self.receipt["backupHash"])
        self.assertEqual(plan.plan_sha256, self.plan().plan_sha256)
        actual = {"activation.json": self.snapshot}
        self.replica(actual)
        before = self.files()
        local = p.verify_pc_local(plan, self.local)
        unavailable = p.simulate_nas_readback(plan)
        status = p.status(plan, local, unavailable)
        self.assertEqual(status["pcLocalStatus"], "LOCAL_EXACT_READBACK")
        self.assertEqual(status["nasFixtureStatus"], "NAS_FIXTURE_UNAVAILABLE")
        good = p.simulate_nas_readback(plan, actual)
        status = p.status(plan, good, local)
        self.assertEqual(status["nasFixtureStatus"], "NAS_FIXTURE_EXACT_READBACK")
        for field in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                      "liveWriteReady", "canCapture", "canRestore", "canWriteNotes",
                      "completeNotebookBackup"):
            self.assertIs(status[field], False)
        for private in (self.sha, self.receipt["backupHash"], self.ref, str(self.root),
                        plan.plan_sha256, "Private body"):
            self.assertNotIn(private, json.dumps(status))
        self.assertEqual(self.files(), before)

    def test_local_only_nas_only_and_cross_plan_receipt(self):
        local = self.plan(("pc-local",))
        nas = self.plan(("apollo-nas",))
        self.assertNotEqual(local.plan_sha256, nas.plan_sha256)
        self.replica({"activation.json": self.snapshot})
        receipt = p.verify_pc_local(local, self.local)
        self.assertEqual(p.status(local, receipt)["nasFixtureStatus"], "NOT_SELECTED")
        with self.assertRaises(ValueError):
            p.status(nas, receipt)
        with self.assertRaises(ValueError):
            p.verify_pc_local(nas, self.local)
        self.assertEqual(p.status(nas)["pcLocalStatus"], "NOT_SELECTED")
        for bad in ((), ("nas",), ("apollo-nas", "pc-local"), ("pc-local", "pc-local"), ["pc-local"]):
            with self.assertRaises(ValueError):
                self.plan(bad)

    def test_failed_local_and_nas_tamper_do_not_affect_other_replica(self):
        plan = self.plan()
        actual = {"activation.json": self.snapshot}
        self.replica({"activation.json": self.snapshot + b" "})
        before = self.files()
        local = p.verify_pc_local(plan, self.local)
        nas = p.simulate_nas_readback(plan, actual)
        self.assertEqual(p.status(plan, local, nas)["pcLocalStatus"], "LOCAL_REVIEW_REQUIRED")
        self.assertEqual(p.status(plan, local, nas)["nasFixtureStatus"], "NAS_FIXTURE_EXACT_READBACK")
        self.assertEqual(p.simulate_nas_readback(plan, {}).state, "NAS_FIXTURE_REVIEW_REQUIRED")
        self.assertEqual(p.simulate_nas_readback(plan, {"activation.json": b"x"}).state,
                         "NAS_FIXTURE_REVIEW_REQUIRED")
        self.assertEqual(self.files(), before)
        with self.assertRaises(ValueError):
            p.status(plan, nas, nas)

    def test_new_source_or_asset_inventory_cannot_use_old_receipt(self):
        owner.import_attachment_candidate(self.current, self.sha, "svg",
                                          SVG.replace(b"#ff0000", b"#00ff00"))
        with self.assertRaises(ValueError):
            self.plan()
        doc = copy.deepcopy(DOC)
        doc["notes"][0]["revision"] = 3
        doc["notes"][0]["updatedAtMs"] = 3
        owner.save(self.current, self.sha, json.dumps(doc))
        with self.assertRaises(ValueError):
            self.plan()

    def test_private_replica_no_fallback_no_symlink(self):
        plan = self.plan()
        place = self.local / "activation.json"
        place.symlink_to(self.current / owner.ACTIVATION_BACKUP)
        self.assertEqual(p.verify_pc_local(plan, self.local).state, "LOCAL_REVIEW_REQUIRED")
        place.unlink()
        self.replica({"activation.json": self.snapshot, "extra.json": b"x"})
        self.assertEqual(p.verify_pc_local(plan, self.local).state, "LOCAL_REVIEW_REQUIRED")

    def test_candidate_scope_branch_checkpoint_exact_and_separate(self):
        args = self.setup_candidate()
        plan = self.plan(**args)
        self.assertEqual(len(plan.artifacts), 3)
        self.assertEqual(plan.lineage_scope[3], args["reviewed_tip"].sha256)
        self.assertEqual(plan.lineage_scope[4], args["reviewed_branch_sha256"])
        self.assertEqual(plan.lineage_scope[6], args["checkpoint_sha256"])
        actual = {"activation.json": self.snapshot,
                  "candidate.db": (self.candidate / "candidate.db").read_bytes(),
                  "branch.json": (self.candidate / "branch.json").read_bytes()}
        self.replica(actual)
        before = self.files()
        self.assertEqual(p.verify_pc_local(plan, self.local).state, "LOCAL_EXACT_READBACK")
        self.assertEqual(p.simulate_nas_readback(plan, actual).state, "NAS_FIXTURE_EXACT_READBACK")
        self.assertEqual(p.simulate_nas_readback(plan, {**actual, "branch.json": b"x"}).state,
                         "NAS_FIXTURE_REVIEW_REQUIRED")
        self.assertEqual(self.files(), before)
        self.assertTrue(p.status(plan)["lineageIncluded"])
        self.assertFalse(p.status(plan)["completeNotebookBackup"])
        with self.assertRaises(ValueError):
            self.plan(**{**args, "checkpoint_sha256": "0" * 64})
        with self.assertRaises(ValueError):
            self.plan(**{**args, "reviewed_branch_sha256": "0" * 64})
        with sqlite3.connect(self.candidate / "candidate.db") as con:
            l.owner_edit(con, "fixture-notebook", args["reviewed_tip"], "Newer", "Newer", 3)
        con.close()
        with self.assertRaises(ValueError):
            self.plan(**args)
        self.assertEqual(p.verify_pc_local(plan, self.local).state, "LOCAL_EXACT_READBACK")

    def test_intervening_owner_inventory_change_invalidates_plan(self):
        args = self.setup_candidate()
        observe = p.recovery.observe_candidate_recovery

        def interleave(*a, **kw):
            owner.import_attachment_candidate(self.current, self.sha, "svg",
                                              SVG.replace(b"#ff0000", b"#00ff00"))
            return observe(*a, **kw)

        with patch.object(p.recovery, "observe_candidate_recovery", side_effect=interleave):
            with self.assertRaises(ValueError):
                p.prepare_plan(self.current, self.sha, self.receipt, "active", p.SLOTS, **args)


if __name__ == "__main__":
    unittest.main(verbosity=2)
