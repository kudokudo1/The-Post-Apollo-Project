import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("knowledge_snapshot", ROOT / "services/knowledge/snapshot.py")
snapshot = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(snapshot)

class SnapshotTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.repo = self.root / "Meta-Apollo-Logos-Syntagma"
        self.repo.mkdir()
        def git(*args):
            return subprocess.check_output(["git", "-C", str(self.repo), *args], stderr=subprocess.DEVNULL)
        git("init", "-q")
        git("config", "user.name", "Fixture")
        git("config", "user.email", "fixture@example.invalid")
        self.raw = "# Test\n\nPreserve bytes: π.\n".encode()
        (self.repo / "AGENTS.md").write_bytes(self.raw)
        git("add", "AGENTS.md")
        git("commit", "-qm", "fixture")
        revision = git("rev-parse", "HEAD").decode().strip()
        self.record = {"path": "AGENTS.md", "blob": snapshot.blob_id(self.raw), "kind": "document",
                       "classification": "shared-rules-source"}
        self.manifest = {"schema": 1, "kind": "read-only-source-snapshot", "collections": [
            {"repository": "kudokudo1/Meta-Apollo-Logos-Syntagma", "revision": revision, "files": [self.record]}]}
        self.key = self.repo.name + "/AGENTS.md"
        self.destination = self.root / "snapshot"

    def test_catalog(self):
        manifest = json.loads(snapshot.MANIFEST.read_text(encoding="utf-8"))
        records = list(snapshot.entries(manifest))
        self.assertEqual(sum(r["kind"] == "document" for _, _, r in records), 19)
        self.assertEqual(sum(r["kind"] == "asset" for _, _, r in records), 18)
        self.assertEqual(len({k for k, _, _ in records}), 37)

    def test_exact_pinned_content_and_no_overwrite(self):
        (self.repo / "AGENTS.md").write_text("unsaved working tree change")
        self.assertEqual(snapshot.build(self.manifest, self.root, self.destination), 1)
        self.assertEqual((self.destination / self.key).read_bytes(), self.raw)
        self.assertEqual(snapshot.read_document(self.manifest, self.destination, self.key).encode(), self.raw)
        with self.assertRaises(FileExistsError):
            snapshot.build(self.manifest, self.root, self.destination)
        self.assertEqual((self.destination / self.key).read_bytes(), self.raw)

    def test_failed_hash_leaves_no_snapshot(self):
        self.record["blob"] = "0" * 40
        with self.assertRaises(ValueError):
            snapshot.build(self.manifest, self.root, self.destination)
        self.assertFalse(self.destination.exists())
        self.assertEqual(list(self.root.glob(".knowledge-stage-*")), [])

    def test_tamper_and_unknown_document_refused(self):
        snapshot.build(self.manifest, self.root, self.destination)
        with self.assertRaises(ValueError):
            snapshot.read_document(self.manifest, self.destination, "../secret")
        (self.destination / self.key).write_text("changed")
        with self.assertRaises(ValueError):
            snapshot.read_document(self.manifest, self.destination, self.key)

    def test_literal_scoped_search_and_tamper(self):
        snapshot.build(self.manifest, self.root, self.destination)
        found = snapshot.search_documents(self.manifest, self.destination, "rules", "PRESERVE")
        self.assertEqual(found["verifiedDocuments"], 1)
        self.assertEqual(found["results"][0]["line"], 3)
        self.assertEqual(found["results"][0]["id"], self.key)
        self.assertEqual(found["results"][0]["revision"], self.manifest["collections"][0]["revision"])
        self.assertEqual(snapshot.search_documents(self.manifest, self.destination, "soul", "Preserve")["results"], [])
        self.assertEqual(snapshot.search_documents(self.manifest, self.destination, "rules", ".*")["results"], [])
        for query in ("", "x" * 121, "x\ny"):
            with self.assertRaises(ValueError):
                snapshot.search_documents(self.manifest, self.destination, "rules", query)
        (self.destination / self.key).write_text("changed")
        with self.assertRaises(ValueError):
            snapshot.search_documents(self.manifest, self.destination, "rules", "absent")

    def test_search_limit_and_full_verification(self):
        snapshot.build(self.manifest, self.root, self.destination)
        raw = ("match\n" * 101).encode()
        (self.destination / self.key).write_bytes(raw)
        self.record["blob"] = snapshot.blob_id(raw)
        result = snapshot.search_documents(self.manifest, self.destination, "rules", "match")
        self.assertEqual(len(result["results"]), 100)
        self.assertTrue(result["truncated"])
        self.assertEqual(result["results"][-1]["line"], 100)

    def test_traversal_refused_before_write(self):
        self.record["path"] = "../AGENTS.md"
        with self.assertRaises(ValueError):
            snapshot.build(self.manifest, self.root, self.destination)
        self.assertFalse(self.destination.exists())

if __name__ == "__main__":
    unittest.main()
