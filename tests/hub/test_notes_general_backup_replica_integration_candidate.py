#!/usr/bin/env python3
"""Actual N3g owner identity and generation + independent hybrid replica plan."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import general_local_backup_candidate as c
import backup_replica_plan_candidate as p
import general_backup_replica_integration_candidate as j
import json_writer_authority as owner

DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": "Synthetic private title", "body": "Synthetic private body",
                  "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                  "folderId": None, "favorite": False, "tags": [], "links": []}]}
SVG = b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
NB = "nb-" + "a" * 32
OTHER = "nb-" + "b" * 32
G = "g-" + "c" * 32
G2 = "g-" + "d" * 32


class Integration(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="notes-hybrid-generation-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.owner = self.root / c.OWNER_DIRECTORY
        self.pc = self.root / c.PC_DIRECTORY
        for path in (self.owner, self.pc):
            path.mkdir(mode=0o700)
        self.h = owner.load(self.owner)["sourceHash"]
        self.h = owner.save(self.owner, self.h, json.dumps(DOC))["sourceHash"]
        self.ref = owner.import_attachment_candidate(self.owner, self.h, "svg", SVG)["ref"]
        doc = copy.deepcopy(DOC)
        doc["notes"][0]["body"] += "\n![photo](" + self.ref + ")"
        doc["notes"][0]["revision"] = 2
        doc["notes"][0]["updatedAtMs"] = 2
        self.h = owner.save(self.owner, self.h, json.dumps(doc))["sourceHash"]

    def files(self):
        return {str(path.relative_to(self.root)): path.read_bytes()
                for path in self.root.rglob("*") if path.is_file()}

    def enroll(self):
        identity = c.enroll_notebook(self.root, self.h, NB)
        self.assertEqual(identity, owner.digest((self.owner / c.NOTEBOOK_IDENTITY).read_bytes()))
        return identity

    def generation(self, generation=G, destinations=p.SLOTS):
        reviewed = c.review(self.root, self.h)
        receipt = c.expected_receipt_sha256(generation, reviewed, notebook=NB)
        self.assertEqual(c.capture(self.root, generation, reviewed, notebook=NB), receipt)
        expected = j.expected_plan_receipt_sha256(NB, generation, receipt, reviewed, destinations)
        plan_receipt = j.bind_plan(self.root, NB, generation, receipt, destinations)
        self.assertEqual(plan_receipt, expected)
        return receipt, plan_receipt

    def observe(self, digest, generation=G, nas=None, notebook=NB):
        before = self.files()
        result = j.observe(self.root, notebook, generation, digest, simulated_nas_artifacts=nas)
        self.assertEqual(self.files(), before)
        for field in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                      "liveWriteReady", "canCapture", "canRestore", "canWriteNotes",
                      "completeNotebookBackup"):
            self.assertIs(result[field], False)
        for private in (str(self.root), self.h, self.ref, NB, OTHER, G, G2,
                        digest, "Synthetic private body"):
            self.assertNotIn(private, json.dumps(result))
        return result

    def test_actual_owner_receipt_and_plan_survive_restart(self):
        identity = self.enroll()
        captured, plan_receipt = self.generation()
        plan = j.read_plan(self.root, NB, G, plan_receipt)
        self.assertEqual(plan.generation_scope, (NB, G, captured,
                                                 owner.digest(owner.JSON_OWNER), identity))
        receipt = self.owner / c.RECEIPTS / (G + j.SUFFIX)
        self.assertEqual(owner.digest(receipt.read_bytes()), plan_receipt)
        actual = self.pc / G / c.SNAPSHOT
        self.assertEqual(plan.artifacts[0].sha256, owner.digest(actual.read_bytes()))
        nas = {c.SNAPSHOT: actual.read_bytes()}
        self.assertEqual(c.inspect(self.root, G, captured, notebook=NB)["pcLocalStatus"],
                         "COMMITTED_EXACT_READBACK")
        before = self.files()
        result = self.observe(plan_receipt, nas=nas)
        self.assertTrue(result["generationBound"])
        self.assertEqual(result["pcLocalStatus"], "LOCAL_EXACT_READBACK")
        self.assertEqual(result["nasFixtureStatus"], "NAS_FIXTURE_EXACT_READBACK")
        self.assertFalse(result["lineageIncluded"])
        snippet = """
import json, pathlib, sys
sys.path.insert(0,sys.argv[1])
import general_backup_replica_integration_candidate as j
print(json.dumps(j.observe(pathlib.Path(sys.argv[2]),sys.argv[3],sys.argv[4],sys.argv[5])))
"""
        reopened = json.loads(subprocess.check_output([
            sys.executable, "-B", "-c", snippet, str(ROOT / "scripts/notes"),
            str(self.root), NB, G, plan_receipt], text=True))
        self.assertEqual(reopened, self.observe(plan_receipt))
        self.assertEqual(reopened["nasFixtureStatus"], "NAS_FIXTURE_UNAVAILABLE")
        self.assertEqual(self.files(), before)

    def test_independent_replica_failure_and_owner_edit(self):
        self.enroll()
        _, digest = self.generation()
        actual = self.pc / G / c.SNAPSHOT
        raw = actual.read_bytes()
        actual.write_bytes(b"damaged fixture")
        result = self.observe(digest, nas={c.SNAPSHOT: raw})
        self.assertEqual(result["pcLocalStatus"], "LOCAL_REVIEW_REQUIRED")
        self.assertEqual(result["nasFixtureStatus"], "NAS_FIXTURE_EXACT_READBACK")
        actual.write_bytes(raw)
        result = self.observe(digest, nas={c.SNAPSHOT: b"wrong"})
        self.assertEqual(result["pcLocalStatus"], "LOCAL_EXACT_READBACK")
        self.assertEqual(result["nasFixtureStatus"], "NAS_FIXTURE_REVIEW_REQUIRED")
        self.assertEqual(self.observe(digest)["nasFixtureStatus"], "NAS_FIXTURE_UNAVAILABLE")
        # Actual local Notes writer is not bound to any remote result.
        doc = copy.deepcopy(DOC)
        doc["notes"][0]["revision"] = 3
        doc["notes"][0]["updatedAtMs"] = 3
        doc["notes"][0]["title"] = "Still writable"
        self.h = owner.save(self.owner, self.h, json.dumps(doc))["sourceHash"]
        self.assertEqual(self.observe(digest, nas={c.SNAPSHOT: raw})["pcLocalStatus"],
                         "LOCAL_EXACT_READBACK")

    def test_notebook_scope_immutable_and_legacy_cannot_be_adopted(self):
        review = c.review(self.root, self.h)
        legacy = c.capture(self.root, G, review)
        self.enroll()
        before = self.files()
        with self.assertRaises(ValueError):
            c.enroll_notebook(self.root, self.h, OTHER)
        with self.assertRaises(ValueError):
            c.capture(self.root, G2, review)
        with self.assertRaises(ValueError):
            c.capture(self.root, G2, review, notebook=OTHER)
        with self.assertRaises(ValueError):
            j.bind_plan(self.root, NB, G, legacy, p.SLOTS)
        self.assertEqual(self.files(), before)
        self.assertEqual(c.inspect(self.root, G, legacy)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")
        self.assertEqual(c.inspect(self.root, G, legacy, notebook=NB)["pcLocalStatus"], "REVIEW_REQUIRED")
        _, digest = self.generation(G2)
        self.assertEqual(self.observe(digest, G2, notebook=OTHER)["pcLocalStatus"],
                         "PLAN_REVIEW_REQUIRED")

    def test_uncommitted_stale_or_tampered_owner_receipts_fail_closed(self):
        self.enroll()
        review = c.review(self.root, self.h)
        capture_sha = c.expected_receipt_sha256(G, review, notebook=NB)
        with self.assertRaises((ValueError, OSError)):
            j.bind_plan(self.root, NB, G, capture_sha, p.SLOTS)
        _, digest = self.generation()
        path = self.owner / c.RECEIPTS / (G + ".json")
        raw = path.read_bytes()
        path.write_bytes(raw + b" ")
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "PLAN_REVIEW_REQUIRED")
        path.write_bytes(raw)
        identity = self.owner / c.NOTEBOOK_IDENTITY
        identity.write_bytes(c._notebook_bytes(OTHER))
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "PLAN_REVIEW_REQUIRED")
        identity.write_bytes(c._notebook_bytes(NB))
        receipt = self.owner / c.RECEIPTS / (G + j.SUFFIX)
        receipt.write_bytes(receipt.read_bytes() + b" ")
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "PLAN_REVIEW_REQUIRED")

    def test_local_and_nas_selection_and_no_rebinding(self):
        self.enroll()
        captured, local = self.generation(destinations=("pc-local",))
        _, nas = self.generation(G2, ("apollo-nas",))
        actual = (self.pc / G2 / c.SNAPSHOT).read_bytes()
        self.assertEqual(self.observe(local)["nasFixtureStatus"], "NOT_SELECTED")
        result = self.observe(nas, G2, {c.SNAPSHOT: actual})
        self.assertEqual(result["pcLocalStatus"], "NOT_SELECTED")
        self.assertEqual(result["nasFixtureStatus"], "NAS_FIXTURE_EXACT_READBACK")
        self.assertEqual(self.observe(local, G2)["pcLocalStatus"], "PLAN_REVIEW_REQUIRED")
        before = self.files()
        with self.assertRaises(ValueError):
            j.bind_plan(self.root, NB, G, captured, p.SLOTS)
        self.assertEqual(self.files(), before)

    def test_plan_commit_uncertain_completion_exact_receipt_review(self):
        self.enroll()
        reviewed = c.review(self.root, self.h)
        captured = c.capture(self.root, G, reviewed, notebook=NB)
        expected = j.expected_plan_receipt_sha256(NB, G, captured, reviewed, p.SLOTS)
        def uncertain(phase):
            if phase == "PLAN_RECEIPT_COMMITTED":
                raise RuntimeError("lost reply")
        with self.assertRaises(RuntimeError):
            j.bind_plan(self.root, NB, G, captured, p.SLOTS, checkpoint=uncertain)
        self.assertEqual(self.observe(expected)["pcLocalStatus"], "LOCAL_EXACT_READBACK")
        before = self.files()
        with self.assertRaises(ValueError):
            j.bind_plan(self.root, NB, G, captured, p.SLOTS)
        self.assertEqual(self.files(), before)

    def test_plan_refuses_artifact_changed_before_commit(self):
        self.enroll()
        reviewed = c.review(self.root, self.h)
        captured = c.capture(self.root, G, reviewed, notebook=NB)
        expected = j.expected_plan_receipt_sha256(NB, G, captured, reviewed, p.SLOTS)
        actual = self.pc / G / c.SNAPSHOT
        def damage(phase):
            if phase == "PLAN_READBACK_VERIFIED":
                actual.write_bytes(b"changed before commit")
        with self.assertRaises(ValueError):
            j.bind_plan(self.root, NB, G, captured, p.SLOTS, checkpoint=damage)
        self.assertEqual(self.observe(expected)["pcLocalStatus"], "PLAN_REVIEW_REQUIRED")
        self.assertFalse((self.owner / c.RECEIPTS / (G + j.SUFFIX)).exists())

if __name__ == "__main__":
    unittest.main(verbosity=2)
