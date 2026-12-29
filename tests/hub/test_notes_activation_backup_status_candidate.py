#!/usr/bin/env python3
"""Existing N3g activation receipts on disposable local owner data only."""
import copy
import json
from pathlib import Path
import sys
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/notes"))
import json_writer_authority as owner
import activation_backup_status_candidate as review

PRIVATE_TITLE = "fixture private title 439"
PRIVATE_BODY = "fixture private body 810"
SVG = b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>'
OTHER = SVG.replace(b"#ff0000", b"#00ff00")
DOC = {"version": 4, "nextId": 2, "nextFolderId": 1, "folders": [],
       "notes": [{"id": "n1", "title": PRIVATE_TITLE, "body": PRIVATE_BODY,
                  "revision": 1, "createdAtMs": 1, "updatedAtMs": 1,
                  "folderId": None, "favorite": False, "tags": [], "links": []}]}


def text(doc):
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def files(root):
    return {str(p.relative_to(root)): p.read_bytes() for p in root.rglob("*") if p.is_file()}


class ActivationReceipt(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="notes-activation-receipt-")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.path = self.root / owner.ACTIVATION_BACKUP

    def setup_owner(self):
        self.doc = copy.deepcopy(DOC)
        initial = owner.load(self.root)["sourceHash"]
        self.h = owner.save(self.root, initial, text(self.doc))["sourceHash"]
        self.ref = owner.import_attachment_candidate(self.root, self.h, "svg", SVG)["ref"]
        self.doc["notes"][0]["body"] = PRIVATE_BODY + "\n![Picture](" + self.ref + ")"
        self.doc["notes"][0]["revision"] = 2
        self.doc["notes"][0]["updatedAtMs"] = 2
        self.h = owner.save(self.root, self.h, text(self.doc))["sourceHash"]
        self.receipt = owner.prepare_attachment_backup_candidate(self.root, self.h)
        self.assertEqual(self.receipt["backupHash"], owner.digest(self.path.read_bytes()))

    def assert_status(self, result, expected_backup, expected_source="JSON_REVIEWED_SOURCE", *hidden):
        self.assertEqual(result["sourceStatus"], expected_source)
        self.assertEqual(result["backupStatus"], expected_backup)
        self.assertEqual(result["candidateStatus"], "NOT_INSPECTED")
        self.assertEqual(result["lineageStatus"], "NOT_INSPECTED")
        self.assertEqual(result["offsiteStatus"], "NOT_ENROLLED")
        self.assertEqual(result["keyringStatus"], "NOT_INSPECTED_BY_NOTES")
        for key in ("realGrantActive", "keyringUnlocked", "offsiteBackupVerified",
                    "liveWriteReady", "canCapture", "canDecrypt", "canPreview",
                    "canClear", "canRestore", "canWriteNotes"):
            self.assertIs(result[key], False, key)
        self.assertTrue(result["statusOnly"])
        self.assertTrue(result["localEvidenceOnly"])
        encoded = json.dumps(result)
        for secret in (PRIVATE_TITLE, PRIVATE_BODY, str(self.root), owner.ACTIVATION_BACKUP,
                       '"n1"', "sourceHash", "backupHash", "backupBytes", *hidden):
            self.assertNotIn(secret, encoded)

    def observe(self, slot="active", expected=None, receipt=None):
        before = files(self.root)
        result = review.observe_activation_backup_receipt(
            self.root, self.h if expected is None else expected,
            self.receipt if receipt is None else receipt, slot)
        self.assertEqual(files(self.root), before)
        self.assertNotIn(self.h, json.dumps(result))
        self.assertNotIn(self.receipt["backupHash"], json.dumps(result))
        self.assertNotIn(self.ref, json.dumps(result))
        return result

    def test_fixed_active_slot_current_source_and_assets_before_and_after_activation(self):
        self.setup_owner()
        status = self.observe()
        self.assert_status(status, "LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH")
        # Existing owner operation in fixture only. The legacy marker inside
        # the historical backup is not the current strict marker.
        owner.activate_from_backup_candidate(self.root, self.h, self.receipt["backupHash"])
        self.assertEqual((self.root / owner.OWNER).read_bytes(), owner.STRICT_OWNER)
        self.assert_status(self.observe(), "LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH")
        self.assertNotEqual((self.root / owner.OWNER).read_bytes(), owner.JSON_OWNER)

    def test_explicit_retained_slot_exact_hash_no_active_fallback(self):
        self.setup_owner()
        stored = self.path.read_bytes()
        archived = owner.archive_activation_backup_candidate(
            self.root, self.h, self.receipt["backupHash"])
        retained = self.root / archived["archive"]
        self.assertEqual(retained.read_bytes(), stored)
        self.assertFalse(self.path.exists())
        self.assert_status(self.observe("active"), "LOCAL_ACTIVATION_BACKUP_UNAVAILABLE")
        self.assert_status(self.observe("retained"), "LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH")
        self.assertFalse(self.path.exists())

    def test_same_source_with_changed_asset_inventory_is_not_current_match(self):
        self.setup_owner()
        new_ref = owner.import_attachment_candidate(self.root, self.h, "svg", OTHER)["ref"]
        self.assertNotEqual(new_ref, self.ref)
        self.assertEqual(owner.load(self.root)["sourceHash"], self.h)
        self.assert_status(self.observe(), "LOCAL_ACTIVATION_BACKUP_ASSETS_CHANGED")

    def test_historical_source_and_stale_review_distinguished(self):
        self.setup_owner()
        changed = copy.deepcopy(self.doc)
        changed["notes"][0]["title"] = "Fixture title revised"
        changed["notes"][0]["revision"] += 1
        changed["notes"][0]["updatedAtMs"] += 1
        newer = owner.save(self.root, self.h, text(changed))["sourceHash"]
        self.assertNotEqual(newer, self.h)
        self.assert_status(self.observe(), "NOT_INSPECTED", "SOURCE_CHANGED")
        self.assert_status(self.observe(expected=newer), "LOCAL_ACTIVATION_BACKUP_HISTORICAL",
                           "JSON_REVIEWED_SOURCE", newer)

    def test_receipt_component_tampering_and_path_like_input_refuse(self):
        self.setup_owner()
        orig = self.path.read_bytes()
        for key, value in (("backupHash", "0" * 64),
                           ("backupBytes", self.receipt["backupBytes"] + 1),
                           ("sourceHash", "0" * 64)):
            wrong = {**self.receipt, key: value}
            self.assert_status(self.observe(receipt=wrong), "LOCAL_ACTIVATION_BACKUP_UNVERIFIED")
        # Selection is a fixed owner slot + exact receipt, not a path picker.
        before = files(self.root)
        with patch.object(owner, "ownership") as not_opened:
            for slot, receipt in (("/tmp/some-file", self.receipt),
                                  ("active", {**self.receipt, "path": str(self.path)}),
                                  ("../retained", self.receipt)):
                result = review.observe_activation_backup_receipt(self.root, self.h, receipt, slot)
                self.assert_status(result, "LOCAL_ACTIVATION_BACKUP_RECEIPT_REQUIRED", "NOT_INSPECTED")
            not_opened.assert_not_called()
        self.assertEqual(files(self.root), before)
        # Exact digest alone is not a valid backup: malformed snapshot format
        # or content-addressed asset binding still refuses.
        blob = json.loads(orig)
        blob["assets"][self.ref[6:]] = "YQ=="
        tampered = (json.dumps(blob, sort_keys=True, separators=(",", ":")) + "\n").encode()
        self.path.write_bytes(tampered)
        counterfeit = {**self.receipt, "backupHash": owner.digest(tampered),
                       "backupBytes": len(tampered)}
        self.assert_status(self.observe(receipt=counterfeit), "LOCAL_ACTIVATION_BACKUP_UNVERIFIED")
        self.path.write_bytes(orig + b" ")
        counterfeit = {**self.receipt, "backupHash": owner.digest(orig + b" "),
                       "backupBytes": len(orig + b" ")}
        self.assert_status(self.observe(receipt=counterfeit), "LOCAL_ACTIVATION_BACKUP_UNVERIFIED")

    def test_symlink_corrupt_and_busy_owner_fail_closed(self):
        self.setup_owner()
        before = files(self.root)
        with owner.ownership(self.root):
            status = review.observe_activation_backup_receipt(self.root, self.h, self.receipt, "active")
        self.assert_status(status, "NOT_INSPECTED", "JSON_OWNER_BUSY")
        self.assertEqual(files(self.root), before)
        original = self.path.read_bytes()
        self.path.unlink()
        outside = self.root / "not-owner-slot.bin"
        outside.write_bytes(original)
        outside.chmod(0o600)
        self.path.symlink_to(outside)
        self.assert_status(self.observe(), "LOCAL_ACTIVATION_BACKUP_UNVERIFIED")
        self.assertTrue(self.path.is_symlink())
        self.assertEqual(outside.read_bytes(), original)

    def test_uninitialized_owner_and_empty_source_receipt_do_not_initialize(self):
        fake = {"sourceHash": "ABSENT", "backupHash": "a" * 64, "backupBytes": 10}
        untouched = review.observe_activation_backup_receipt(self.root, "ABSENT", fake, "active")
        self.assert_status(untouched, "NOT_INSPECTED", "JSON_AUTHORITY_NOT_INITIALIZED")
        self.assertEqual(files(self.root), {})
        self.assertEqual(owner.load(self.root)["sourceHash"], "ABSENT")
        receipt = owner.prepare_attachment_backup_candidate(self.root, "ABSENT")
        before = files(self.root)
        verified = review.observe_activation_backup_receipt(self.root, "ABSENT", receipt, "active")
        self.assert_status(verified, "LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH",
                           "JSON_SOURCE_EMPTY", receipt["backupHash"])
        self.assertEqual(files(self.root), before)
        self.assertFalse((self.root / owner.SOURCE).exists())

    def test_mounted_json_only_policy_does_not_admit_fixture_backup_status(self):
        self.setup_owner()
        result = self.observe()
        script = """
const fs=require("node:fs"),vm=require("node:vm");
const ctx={};
vm.runInNewContext(fs.readFileSync(process.argv[1],"utf8").replace(/^\\.pragma library\\s*/m,""),ctx);
const status=JSON.parse(fs.readFileSync(0,"utf8"));
if(ctx.valid(status)!==false) process.exit(1);
const view=ctx.view(status,true,false,false);
if(view.sourceLabel!=="NOTES SOURCE // RESULT NOT CONFIRMED" ||
   view.canRestore!==false || view.canWriteNotes!==false) process.exit(2);
"""
        subprocess.run(["node", "-e", script, str(ROOT / "services/hub/NotesRecoveryStatusPolicy.js")],
                       input=json.dumps(result), text=True, check=True, timeout=10)
        self.assertNotIn("observe_activation_backup_receipt",
                         (ROOT / "scripts/notes/json_writer_authority.py").read_text())

    def test_current_missing_inventory_is_review_not_backup_corruption(self):
        self.setup_owner()
        # Fixture-only damage after the verified backup: old receipt remains
        # internally exact, but current owner inventory no longer qualifies.
        # Existing attachment_storage.directory_locked uses the fixed
        # owner-relative assets directory; only synthetic fixture damage.
        (self.root / "assets" / self.ref[6:]).unlink()
        self.assert_status(self.observe(), "LOCAL_ACTIVATION_BACKUP_INVENTORY_REVIEW")


if __name__ == "__main__":
    unittest.main(verbosity=2)
