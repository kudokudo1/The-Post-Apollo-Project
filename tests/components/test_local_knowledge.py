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

    def test_verified_static_asset(self):
        raw = b'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="16" viewBox="0 0 1200 16"><defs><filter id="g" x="-30%" y="-500%" width="160%" height="1100%"><feGaussianBlur stdDeviation="2" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs><path d="M 6 8 L 1184 8" fill="none" stroke="#5B5FD4" filter="url(#g)"/></svg>'
        key = self.repo.name + "/rail.svg"
        record = {"path":"rail.svg","blob":snapshot.blob_id(raw),"kind":"asset","classification":"presentation"}
        self.manifest["collections"][0]["files"].append(record)
        self.destination.mkdir()
        target = self.destination / key
        target.parent.mkdir()
        target.write_bytes(raw)
        rev = self.manifest["collections"][0]["revision"]
        self.assertEqual(len(snapshot.asset_catalog(self.manifest, "rules")), 1)
        self.assertEqual(snapshot.asset_catalog(self.manifest, "soul"), [])
        result = snapshot.read_asset(self.manifest, self.destination, "rules", key, rev, record["blob"])
        self.assertEqual((result["width"], result["height"]), (1200,16))
        self.assertEqual(snapshot.base64.b64decode(result["base64"]),raw)
        for scope, revision, blob in [("soul",rev,record["blob"]),("rules","a"*40,record["blob"]),("rules",rev,"b"*40)]:
            with self.assertRaises(ValueError):
                snapshot.read_asset(self.manifest,self.destination,scope,key,revision,blob)
        target.write_bytes(raw + b" ")
        with self.assertRaises(ValueError):
            snapshot.read_asset(self.manifest,self.destination,"rules",key,rev,record["blob"])

    def test_svg_profile_refuses_active_and_external_content(self):
        prefix = '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">'
        for inner in ['<script/>','<image href="file:///etc/passwd"/>','<path onload="x"/>',
                      '<path fill="url(https://example.invalid/a)"/>','<path filter="url(#missing)"/>',
                      '<style/>','<foreignObject/>','<use href="#x"/>','<animate/>']:
            with self.assertRaises(ValueError):
                snapshot.validate_svg((prefix+inner+"</svg>").encode())
        with self.assertRaises(ValueError):
            snapshot.validate_svg(('<!DOCTYPE svg>'+prefix+"</svg>").encode())
        with self.assertRaises(ValueError):
            snapshot.validate_svg(prefix.replace('width="20"','width="9999"').encode()+b"</svg>")


    def test_reviewed_owner_projection(self):
        snapshot.build(self.manifest, self.root, self.destination)
        rev = self.manifest["collections"][0]["revision"]
        identity = (self.key, rev, self.record["blob"])
        selected = [identity]
        self.assertEqual(snapshot.acquire_catalog(self.manifest,self.destination,selected),
                         [{"id":self.key,"revision":rev,"blob":self.record["blob"]}])
        for bits in range(1,16):
            fields = [f for i,f in enumerate(("id","revision","blob","body")) if bits & (1<<i)]
            result = snapshot.acquire_document(self.manifest,self.destination,selected,self.key,fields)
            self.assertEqual(list(result),fields)
            if "body" in fields:
                self.assertEqual(result["body"].encode(),self.raw)
        for bad in ([], [identity,identity], [(self.key,"0"*40,identity[2])], [(self.key,rev,"0"*40)], [("../secret",rev,identity[2])]):
            with self.assertRaises(ValueError):
                snapshot.acquire_catalog(self.manifest,self.destination,bad)
        for bad in ([], ["body","body"], ["path"], ["credentials"], "body"):
            with self.assertRaises(ValueError):
                snapshot.acquire_document(self.manifest,self.destination,selected,self.key,bad)
        with self.assertRaises(ValueError):
            snapshot.acquire_document(self.manifest,self.destination,selected,"../secret",["body"])
        self.assertEqual((self.destination/self.key).read_bytes(),self.raw)
        (self.destination/self.key).write_text("tampered")
        with self.assertRaises(ValueError):
            snapshot.acquire_document(self.manifest,self.destination,selected,self.key,["id"])
        with self.assertRaises(ValueError):
            snapshot.acquire_catalog(self.manifest,self.destination,selected)


    def test_owner_search_exact_scope(self):
        snapshot.build(self.manifest, self.root, self.destination)
        rev = self.manifest["collections"][0]["revision"]
        selected = [(self.key, rev, self.record["blob"])]
        other = b"Preserve SECRET excluded source\n"
        self.manifest["collections"][0]["files"].append(
            {"path":"OTHER.md","blob":snapshot.blob_id(other),"kind":"document",
             "classification":"shared-rules-source"})
        other_key = self.repo.name + "/OTHER.md"
        (self.destination / other_key).write_bytes(other)
        found = snapshot.acquire_search(self.manifest,self.destination,selected,"PRESERVE")
        self.assertEqual(found["kind"],"knowledge-owner-search-v1")
        self.assertEqual(found["verifiedDocuments"],1)
        self.assertEqual(len(found["results"]),1)
        self.assertEqual(found["results"][0]["id"],self.key)
        self.assertEqual(found["results"][0]["blob"],self.record["blob"])
        self.assertEqual(found["results"][0]["line"],3)
        self.assertNotIn("SECRET",json.dumps(found))
        self.assertEqual(snapshot.acquire_search(self.manifest,self.destination,selected,"SECRET")["results"],[])
        self.assertEqual(snapshot.acquire_search(self.manifest,self.destination,selected,".*")["results"],[])
        # Excluded bytes are not acquired, even if absent.
        (self.destination / other_key).unlink()
        self.assertEqual(snapshot.acquire_search(self.manifest,self.destination,selected,"Preserve")["verifiedDocuments"],1)
        for query in ("", " ", "x"*121, "😀"*61, "x\n", "\ud800", None):
            with self.assertRaises(ValueError):
                snapshot.acquire_search(self.manifest,self.destination,selected,query)
        for invalid in ([], selected+selected, [(self.key,rev,"0"*40)]):
            with self.assertRaises(ValueError):
                snapshot.acquire_search(self.manifest,self.destination,invalid,"Preserve")
        (self.destination / self.key).write_text("changed")
        with self.assertRaises(ValueError):
            snapshot.acquire_search(self.manifest,self.destination,selected,"not present")

    def test_owner_search_verifies_after_result_cap(self):
        snapshot.build(self.manifest,self.root,self.destination)
        rev = self.manifest["collections"][0]["revision"]
        raw = b"match\n"*101
        (self.destination/self.key).write_bytes(raw)
        self.record["blob"] = snapshot.blob_id(raw)
        other_key = self.repo.name+"/OTHER.md"
        other = b"match later\n"
        blob = snapshot.blob_id(other)
        self.manifest["collections"][0]["files"].append(
            {"path":"OTHER.md","blob":blob,"kind":"document","classification":"shared-rules-source"})
        (self.destination/other_key).write_bytes(other)
        selected = [(self.key,rev,self.record["blob"]),(other_key,rev,blob)]
        found = snapshot.acquire_search(self.manifest,self.destination,selected,"match")
        self.assertEqual(len(found["results"]),100)
        self.assertTrue(found["truncated"])
        self.assertEqual(found["verifiedDocuments"],2)
        (self.destination/other_key).write_text("tampered")
        with self.assertRaises(ValueError):
            snapshot.acquire_search(self.manifest,self.destination,selected,"match")

    def test_exact_reader_scope(self):
        snapshot.build(self.manifest,self.root,self.destination)
        rev = self.manifest["collections"][0]["revision"]
        blob = self.record["blob"]
        self.assertEqual(snapshot.read_exact(self.manifest,self.destination,"rules",self.key,rev,blob).encode(),self.raw)
        for scope, key, revision, digest in [("soul",self.key,rev,blob),("rules","../secret",rev,blob),
                ("rules",self.key,"0"*40,blob),("rules",self.key,rev,"0"*40)]:
            with self.assertRaises(ValueError):
                snapshot.read_exact(self.manifest,self.destination,scope,key,revision,digest)
        (self.destination/self.key).write_text("changed")
        with self.assertRaises(ValueError):
            snapshot.read_exact(self.manifest,self.destination,"rules",self.key,rev,blob)

    def test_traversal_refused_before_write(self):
        self.record["path"] = "../AGENTS.md"
        with self.assertRaises(ValueError):
            snapshot.build(self.manifest, self.root, self.destination)
        self.assertFalse(self.destination.exists())

if __name__ == "__main__":
    unittest.main()
