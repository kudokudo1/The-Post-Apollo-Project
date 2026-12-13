"""Offline R12 fixture tests: no actual artifact or executable."""
import hashlib
import io
import json
import os
from pathlib import Path
import sys
import tarfile
import tempfile
import time
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_light_stage1 as stage
import first_light_materialize_r12 as r12


class MaterializeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.root.chmod(0o700)
        self.body = b"not executable"
        self.blob = b"model fixture"
        digest = stage.digest_bytes(self.blob)
        raw = json.dumps({"schemaVersion": 2, "layers": [],
                         "config": {"mediaType": "config", "digest": "sha256:" + digest,
                                    "size": len(self.blob)}}).encode()
        # A valid distinct layer, plus config.
        obj = json.loads(raw)
        layer = b"layer"
        ld = stage.digest_bytes(layer)
        obj["layers"] = [{"mediaType": "model", "digest": "sha256:" + ld,
                          "size": len(layer)}]
        raw = json.dumps(obj).encode()
        (self.root / "manifest.json").write_bytes(raw)
        (self.root / digest).write_bytes(self.blob)
        (self.root / ld).write_bytes(layer)
        self.digest = digest
        self.addCleanup(patch.stopall)
        patch.object(stage, "MANIFEST_SHA", stage.digest_bytes(raw)).start()
        patch.object(stage, "DISK_RESERVE", 0).start()
        with tarfile.open(self.root / "runtime.tar", "w") as tar:
            member = tarfile.TarInfo("bin/ollama")
            member.size = len(self.body)
            tar.addfile(member, io.BytesIO(self.body))
            link = tarfile.TarInfo("lib/alias")
            link.type = tarfile.SYMTYPE
            link.linkname = "../bin/ollama"
            tar.addfile(link)
        with (self.root / "runtime.tar").open("rb") as source:
            records, links, _ = stage.unpack(source, time.monotonic() + 10)
        inventory = json.dumps({"regular": records, "links": links},
                               sort_keys=True, separators=(",", ":")).encode("ascii")
        patch.object(r12, "INVENTORY_SHA", stage.digest_bytes(inventory)).start()
        patch.object(r12, "BINARY_SHA", stage.digest_bytes(self.body)).start()

    def run_layout(self):
        return r12.materialize(self.root, time.monotonic() + 10)

    def test_exact_layout_and_no_reuse(self):
        runtime, models = self.run_layout()
        self.assertEqual((runtime / "bin/ollama").read_bytes(), self.body)
        self.assertEqual((runtime / "bin/ollama").stat().st_mode & 0o777, 0o500)
        self.assertEqual((runtime / "lib/alias").read_bytes(), self.body)
        self.assertEqual((models / "blobs" / ("sha256-" + self.digest)).read_bytes(),
                         self.blob)
        self.assertEqual((models / "manifests/registry.ollama.ai/library/granite3.3/2b").read_bytes(),
                         (self.root / "manifest.json").read_bytes())
        with self.assertRaises(FileExistsError):
            self.run_layout()

    def test_wrong_inventory(self):
        with patch.object(r12, "INVENTORY_SHA", "0" * 64):
            with self.assertRaisesRegex(stage.Hold, "R12_INVENTORY_PIN"):
                self.run_layout()
        self.assertFalse((self.root / "native-layout/runtime/bin/ollama").exists())

    def test_changed_blob(self):
        (self.root / self.digest).write_bytes(b"x" * len(self.blob))
        with self.assertRaisesRegex(stage.Hold, "R12_COPY_DIGEST"):
            self.run_layout()
        with self.assertRaises(FileExistsError):
            self.run_layout()

    def test_symlink_source_refused(self):
        path = self.root / "runtime.tar"
        path.rename(self.root / "other.tar")
        path.symlink_to("other.tar")
        with self.assertRaises(OSError):
            self.run_layout()

    def test_manifest_changed(self):
        (self.root / "manifest.json").write_bytes(b"{}")
        with self.assertRaisesRegex(stage.Hold, "MANIFEST_DIGEST"):
            self.run_layout()


if __name__ == "__main__":
    unittest.main()
