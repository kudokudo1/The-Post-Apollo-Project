#!/usr/bin/env python3
"""Synthetic actual Notes owner + separate explicit disposable PC target."""
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import general_local_backup_candidate as c
import json_writer_authority as owner

DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": "Private fixture", "body": "Private body",
                  "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                  "folderId": None, "favorite": False, "tags": [], "links": []}]}
SVG = b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
G = "g-" + "a" * 32
G2 = "g-" + "b" * 32


class GeneralCapture(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="notes-general-local-backup-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.owner = self.root / c.OWNER_DIRECTORY
        self.pc = self.root / c.PC_DIRECTORY
        for p in (self.owner, self.pc):
            p.mkdir(mode=0o700)
        self.h = owner.load(self.owner)["sourceHash"]
        self.h = owner.save(self.owner, self.h, json.dumps(DOC))["sourceHash"]
        self.ref = owner.import_attachment_candidate(self.owner, self.h, "svg", SVG)["ref"]
        self.doc = copy.deepcopy(DOC)
        self.doc["notes"][0]["body"] += "\n![photo](" + self.ref + ")"
        self.doc["notes"][0]["revision"] = 2
        self.doc["notes"][0]["updatedAtMs"] = 2
        self.h = owner.save(self.owner, self.h, json.dumps(self.doc))["sourceHash"]

    def files(self):
        return {str(p.relative_to(self.root)): p.read_bytes()
                for p in self.root.rglob("*") if p.is_file()}

    def reviewed(self):
        before = self.files()
        result = c.review(self.root, self.h)
        self.assertEqual(self.files(), before)
        return result

    def capture(self, generation=G):
        reviewed = self.reviewed()
        expected = c.expected_receipt_sha256(generation, reviewed)
        self.assertEqual(c.capture(self.root, generation, reviewed), expected)
        return expected

    def observe(self, receipt, generation=G):
        before = self.files()
        result = c.inspect(self.root, generation, receipt)
        self.assertEqual(self.files(), before)
        for key in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                    "liveWriteReady", "canCapture", "canRestore", "canWriteNotes",
                    "completeNotebookBackup"):
            self.assertIs(result[key], False)
        for private in (str(self.root), self.h, self.ref, "Private body", receipt, generation):
            self.assertNotIn(private, json.dumps(result))
        return result

    def test_exact_generation_and_durable_receipt_fresh_process(self):
        before = self.files()
        digest = self.capture()
        after = self.files()
        self.assertEqual({k: after[k] for k in before}, before)
        self.assertFalse((self.owner / owner.ACTIVATION_BACKUP).exists())
        receipt = self.owner / c.RECEIPTS / (G + ".json")
        artifact = self.pc / G / c.SNAPSHOT
        self.assertEqual(owner.digest(receipt.read_bytes()), digest)
        self.assertEqual(json.loads(receipt.read_bytes())["snapshotSha256"],
                         owner.digest(artifact.read_bytes()))
        result = self.observe(digest)
        self.assertEqual(result["pcLocalStatus"], "COMMITTED_EXACT_READBACK")
        self.assertEqual(result["sourceStatus"], "CURRENT_SOURCE_ASSETS_MATCH")
        snippet = """
import json, pathlib, sys
sys.path.insert(0,sys.argv[1])
import general_local_backup_candidate as c
print(json.dumps(c.inspect(pathlib.Path(sys.argv[2]),sys.argv[3],sys.argv[4])))
"""
        reopened = json.loads(subprocess.check_output([
            sys.executable, "-B", "-c", snippet, str(ROOT / "scripts/notes"),
            str(self.root), G, digest], text=True))
        self.assertEqual(reopened, result)
        self.assertEqual(self.files(), after)
        with self.assertRaises(ValueError):
            c.capture(self.root, G, self.reviewed())
        self.assertEqual(self.files(), after)

    def test_crash_before_commit_never_resumes_or_accepts_partial_replica(self):
        review = self.reviewed()
        for index, phase in enumerate(("ATTEMPT_CREATED", "ARTIFACT_DURABLE", "READBACK_VERIFIED")):
            attempt = "g-" + str(index) * 32
            digest = c.expected_receipt_sha256(attempt, review)
            def interrupt(observed):
                if observed == phase:
                    raise RuntimeError("fixture crash")
            with self.assertRaises(RuntimeError):
                c.capture(self.root, attempt, review, checkpoint=interrupt)
            before = self.files()
            self.assertEqual(self.observe(digest, attempt)["pcLocalStatus"], "NOT_COMMITTED")
            with self.assertRaises(ValueError):
                c.capture(self.root, attempt, review)
            self.assertEqual(self.files(), before)
        digest = self.capture(G2)
        self.assertEqual(self.observe(digest, G2)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")

    def test_uncertain_completion_after_receipt_commit_resolved_by_exact_review(self):
        review = self.reviewed()
        digest = c.expected_receipt_sha256(G, review)
        def interrupt(phase):
            if phase == "RECEIPT_COMMITTED":
                raise RuntimeError("lost reply")
        with self.assertRaises(RuntimeError):
            c.capture(self.root, G, review, checkpoint=interrupt)
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")
        before = self.files()
        with self.assertRaises(ValueError):
            c.capture(self.root, G, review)
        self.assertEqual(self.files(), before)

    def test_changed_asset_inventory_and_stale_source_refuse_before_attempt(self):
        review = self.reviewed()
        owner.import_attachment_candidate(self.owner, self.h, "svg",
                                          SVG.replace(b"#ff0000", b"#00ff00"))
        before = self.files()
        with self.assertRaises(ValueError):
            c.capture(self.root, G, review)
        self.assertEqual(self.files(), before)
        self.assertFalse((self.pc / G).exists())
        self.doc["notes"][0]["title"] = "Updated title"
        self.doc["notes"][0]["revision"] += 1
        self.doc["notes"][0]["updatedAtMs"] += 1
        self.h = owner.save(self.owner, self.h, json.dumps(self.doc))["sourceHash"]
        before = self.files()
        with self.assertRaises(ValueError):
            c.capture(self.root, G, review)
        self.assertEqual(self.files(), before)

    def test_marker_preserved_and_historical_generation_independent_of_current_edit(self):
        # Old strict activation remains separately owned and unchanged.
        original = owner.prepare_attachment_backup_candidate(self.owner, self.h)
        owner.activate_from_backup_candidate(self.owner, self.h, original["backupHash"])
        old_artifact = (self.owner / owner.ACTIVATION_BACKUP).read_bytes()
        digest = self.capture()
        artifact = self.pc / G / c.SNAPSHOT
        self.assertEqual(c._identity(artifact.read_bytes()).marker_sha256,
                         owner.digest(owner.STRICT_OWNER))
        self.doc["notes"][0]["title"] = "Updated"
        self.doc["notes"][0]["revision"] += 1
        self.doc["notes"][0]["updatedAtMs"] += 1
        self.h = owner.save(self.owner, self.h, json.dumps(self.doc),
                            attachment_candidate=True)["sourceHash"]
        self.assertEqual(self.observe(digest)["sourceStatus"], "HISTORICAL_SOURCE")
        self.assertEqual((self.owner / owner.ACTIVATION_BACKUP).read_bytes(), old_artifact)
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")

    def test_receipt_and_artifact_tamper_never_fallback_to_other_generation(self):
        digest = self.capture()
        second = self.capture(G2)
        artifact = self.pc / G / c.SNAPSHOT
        original = artifact.read_bytes()
        artifact.write_bytes(original + b" ")
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "REVIEW_REQUIRED")
        self.assertEqual(self.observe(second, G2)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")
        artifact.write_bytes(original)
        receipt = self.owner / c.RECEIPTS / (G + ".json")
        receipt.write_bytes(receipt.read_bytes() + b" ")
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "REVIEW_REQUIRED")
        self.assertEqual(self.observe(second, G2)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")

    def test_injected_readback_damage_refuses_commit_and_owner_is_still_writable(self):
        review = self.reviewed()
        digest = c.expected_receipt_sha256(G, review)
        def damage(phase):
            if phase == "READBACK_VERIFIED":
                (self.pc / G / c.SNAPSHOT).write_bytes(b"broken fixture")
        with self.assertRaises(ValueError):
            c.capture(self.root, G, review, checkpoint=damage)
        self.assertEqual(self.observe(digest)["pcLocalStatus"], "NOT_COMMITTED")
        self.doc["notes"][0]["title"] = "Owner still works"
        self.doc["notes"][0]["revision"] += 1
        self.doc["notes"][0]["updatedAtMs"] += 1
        self.h = owner.save(self.owner, self.h, json.dumps(self.doc))["sourceHash"]
        second = self.capture(G2)
        self.assertEqual(self.observe(second, G2)["pcLocalStatus"], "COMMITTED_EXACT_READBACK")

    def test_current_source_damage_does_not_erase_independent_verified_backup(self):
        digest = self.capture()
        (self.owner / owner.SOURCE).write_bytes(b"damaged current fixture")
        result = self.observe(digest)
        self.assertEqual(result["sourceStatus"], "CURRENT_SCOPE_REVIEW_REQUIRED")
        self.assertEqual(result["pcLocalStatus"], "COMMITTED_EXACT_READBACK")

    def test_no_implicit_target_creation_arbitrary_path_or_busy_owner(self):
        review = self.reviewed()
        before = self.files()
        self.pc.rmdir()
        with self.assertRaises(OSError):
            c.capture(self.root, G, review)
        self.assertFalse(self.pc.exists())
        self.assertEqual(self.files(), before)
        self.pc.mkdir(mode=0o700)
        with self.assertRaises(ValueError):
            c.capture(self.root, "../other", review)
        with owner.ownership(self.owner):
            with self.assertRaises(ValueError):
                c.capture(self.root, G, review)
        self.assertEqual(self.files(), before)
        self.pc.rmdir()
        self.pc.symlink_to(self.owner, target_is_directory=True)
        with self.assertRaises(ValueError):
            c.capture(self.root, G, review)
        self.assertEqual(self.files(), before)


if __name__ == "__main__":
    unittest.main(verbosity=2)
