"""R33 actual local staging I/O with tiny disposable files; no Ollama."""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_light_local_artifact_r33 as local
import first_light_stage1 as stage


class LocalArtifactTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        base = Path(self.temp.name)
        self.store = base / "store"
        self.store.mkdir(mode=0o700)
        self.original = base / "original"
        self.original.mkdir(mode=0o700)
        (self.store / "blobs").mkdir(mode=0o700)
        self.manifest = self.store.joinpath(*local.MANIFEST_PARTS)
        self.manifest.parent.mkdir(parents=True, mode=0o700)
        self.data = {}
        def layer(kind, raw, **extra):
            digest = hashlib.sha256(raw).hexdigest()
            name = "sha256-" + digest
            self.data[name] = raw
            (self.store / "blobs" / name).write_bytes(raw)
            return dict(mediaType=kind, digest="sha256:" + digest,
                        size=len(raw), **extra)
        self.value = {
            "schemaVersion": 2,
            "mediaType": "application/vnd.docker.distribution.manifest.v2+json",
            "config": layer(local._CONFIG, b'{"family":"gemma4"}'),
            "layers": [layer(local._MODEL, b"fixture-weights", **{"from":"local"}),
                       layer(local._PROJECTOR, b"fixture-projector"),
                       layer("application/vnd.ollama.image.system", b"fixture-system")]
        }
        self.save()
        self.fd = os.open(self.store, local._DIR_FLAGS)
        self.addCleanup(os.close, self.fd)

    def save(self):
        self.raw = json.dumps(self.value, separators=(",", ":")).encode()
        self.manifest.write_bytes(self.raw)
        self.digest = hashlib.sha256(self.raw).hexdigest()
        self.size = sum(x["size"] for x in [self.value["config"], *self.value["layers"]])

    def stage(self, **kwargs):
        params = dict(expected_digest=self.digest, expected_size=self.size,
                      deadline=time.monotonic()+10)
        params.update(kwargs)
        return local.stage_cherry_model(self.fd, self.original, **params)

    def test_exact_copy_only_selected_manifest_and_blobs(self):
        (self.store / "blobs" / "unrelated").write_bytes(b"untouched")
        before = {name:(self.store/"blobs"/name).stat().st_ino for name in self.data}
        root = self.stage()
        self.assertEqual(root.joinpath(*local.MANIFEST_PARTS).read_bytes(), self.raw)
        self.assertEqual(set(p.name for p in (root/"blobs").iterdir()), set(self.data))
        for name, raw in self.data.items():
            path = root/"blobs"/name
            self.assertEqual(path.read_bytes(), raw)
            self.assertEqual(path.stat().st_mode & 0o777, 0o400)
            self.assertNotEqual(path.stat().st_ino, before[name])
            self.assertEqual((self.store/"blobs"/name).read_bytes(), raw)
        self.assertEqual((self.store/"blobs"/"unrelated").read_bytes(), b"untouched")
        with self.assertRaises(FileExistsError):
            self.stage()

    def test_wrong_manifest_digest_never_copies_blobs(self):
        with self.assertRaisesRegex(stage.Hold, "R33_MANIFEST_DIGEST"):
            self.stage(expected_digest="f"*64)
        self.assertEqual(list((self.original/"models").iterdir()), [])

    def test_wrong_total_never_copies_blobs(self):
        with self.assertRaisesRegex(stage.Hold, "R33_MODEL_LAYOUT_OR_SIZE"):
            self.stage(expected_size=self.size+1)
        self.assertEqual(list((self.original/"models").iterdir()), [])

    def test_same_size_corrupt_blob_prevents_manifest_publication(self):
        name = next(iter(self.data))
        (self.store/"blobs"/name).write_bytes(b"x"*len(self.data[name]))
        with self.assertRaisesRegex(stage.Hold, "R12_COPY_DIGEST"):
            self.stage()
        self.assertFalse((self.original/"models").joinpath(*local.MANIFEST_PARTS).exists())

    def test_symlink_blob_refused_even_with_matching_bytes(self):
        name = next(iter(self.data))
        blob = self.store/"blobs"/name
        outside = self.original/"other"
        outside.write_bytes(self.data[name])
        blob.unlink()
        blob.symlink_to(outside)
        with self.assertRaisesRegex(stage.Hold, "R33_LOCAL_ARTIFACT_IO"):
            self.stage()
        self.assertFalse((self.original/"models").joinpath(*local.MANIFEST_PARTS).exists())

    def test_unknown_layer_refused_not_interpreted(self):
        self.value["layers"][0]["mediaType"] = "application/vnd.ollama.image.tensor"
        self.save()
        with self.assertRaisesRegex(stage.Hold, "R33_DESCRIPTOR"):
            self.stage()

    def test_deadline_prevents_destination_creation(self):
        with self.assertRaisesRegex(stage.Hold, "DEADLINE"):
            self.stage(deadline=time.monotonic()-1)
        self.assertFalse((self.original/"models").exists())


if __name__ == "__main__":
    unittest.main()
