"""R35 original local layout composition using real disposable files."""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_light_installed_runtime_r35 as local
import first_light_stage1 as stage
import first_light_materialize_r12 as r12


@unittest.skipUnless(os.geteuid() == 0, "explicit root-owned fixture only")
class RuntimeLayoutTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.install = Path(tmp.name)/"install"
        self.original = Path(tmp.name)/"original"
        self.original.mkdir(mode=0o700)
        self.install.mkdir(mode=0o700)
        (self.install/"bin").mkdir(mode=0o700)
        (self.install/"lib/ollama").mkdir(mode=0o700, parents=True)
        self.files = {"bin/ollama":b"benign-server",
                      "lib/ollama/llama-server":b"benign-runner",
                      "lib/ollama/libfixture.so.1":b"benign-library"}
        for name, data in self.files.items():
            (self.install/name).write_bytes(data)
        (self.install/"lib/ollama/libfixture.so").symlink_to("libfixture.so.1")
        (self.install/"bin/unrelated").write_bytes(b"not part of release")
        self.records = {name:(len(data), hashlib.sha256(data).hexdigest())
                        for name, data in self.files.items()}
        self.links = {"lib/ollama/libfixture.so":"lib/ollama/libfixture.so.1"}
        self.pin = hashlib.sha256(json.dumps(
            {"regular":self.records, "links":self.links},
            sort_keys=True, separators=(",",":")).encode("ascii")).hexdigest()
        self.fd = os.open(self.install, local.r33._DIR_FLAGS)
        self.addCleanup(os.close,self.fd)
        self.assertEqual(os.geteuid(),0,"explicit root CI fixture only")
        for name,value in (("INVENTORY_SHA",self.pin),
                           ("BINARY_SHA",self.records["bin/ollama"][1])):
            p=patch.object(r12,name,value)
            p.start()
            self.addCleanup(p.stop)

    def run_stage(self, **kw):
        return local.stage_installed_runtime(self.fd,self.original,
            deadline=kw.get("deadline", time.monotonic()+10))

    def test_complete_layout_matches_and_only_two_exec_members(self):
        target = self.run_stage()
        for name,data in self.files.items():
            self.assertEqual((target/name).read_bytes(), data)
            self.assertEqual((target/name).stat().st_mode & 0o777,
                0o500 if name in r12.EXECUTABLE_MEMBERS else 0o400)
            self.assertNotEqual((target/name).stat().st_ino,
                                (self.install/name).stat().st_ino)
        self.assertEqual((target/"lib/ollama/libfixture.so").readlink(),
                         Path("libfixture.so.1"))
        self.assertFalse((target/"bin/unrelated").exists())
        with self.assertRaises(FileExistsError):
            self.run_stage()

    def test_matching_server_but_corrupt_runner_refuses(self):
        (self.install/"lib/ollama/llama-server").write_bytes(b"corrupt-runner")
        with self.assertRaisesRegex(stage.Hold,"R35_INVENTORY_PIN"):
            self.run_stage()
        self.assertEqual((self.original/"runtime/bin/ollama").stat().st_mode & 0o777,0o400)

    def test_extra_member_refuses(self):
        (self.install/"lib/ollama/extra.so").write_bytes(b"extra")
        with self.assertRaisesRegex(stage.Hold,"R35_INVENTORY_PIN"):
            self.run_stage()

    def test_separate_rocm_addon_never_copied_or_read(self):
        addon = self.install/"lib/ollama/rocm_v7_2"
        addon.mkdir(mode=0o755)
        extra = addon/"unreviewed-gpu-library.so"
        extra.write_bytes(b"not part of the base runtime")
        # No traversal, even if an unused add-on contains links.
        (addon/"outside").symlink_to("/nonexistent")
        target = self.run_stage()
        self.assertFalse((target/"lib/ollama/rocm_v7_2").exists())
        self.assertEqual(extra.read_bytes(),b"not part of the base runtime")
        self.assertTrue((addon/"outside").is_symlink())
        self.assertEqual((target/"bin/ollama").read_bytes(),self.files["bin/ollama"])

    def test_rocm_addon_does_not_relax_base_pin(self):
        addon = self.install/"lib/ollama/rocm_v7_2"
        addon.mkdir(mode=0o755)
        (addon/"fixture.so").write_bytes(b"unused")
        (self.install/"lib/ollama/llama-server").write_bytes(b"changed")
        with self.assertRaisesRegex(stage.Hold,"R35_INVENTORY_PIN"):
            self.run_stage()
        self.assertFalse((self.original/"runtime/lib/ollama/rocm_v7_2").exists())

    def test_rocm_name_substitution_refused(self):
        addon = self.install/"lib/ollama/rocm_v7_2"
        addon.symlink_to(".")
        with self.assertRaisesRegex(stage.Hold,"R35_RUNTIME_DIRECTORY"):
            self.run_stage()

    def test_other_addon_name_not_excluded(self):
        addon = self.install/"lib/ollama/rocm_v7_3"
        addon.mkdir(mode=0o755)
        (addon/"fixture.so").write_bytes(b"not independently reviewed")
        with self.assertRaisesRegex(stage.Hold,"R35_INVENTORY_PIN"):
            self.run_stage()

    def test_escape_link_refuses(self):
        (self.install/"lib/ollama/libfixture.so").unlink()
        (self.install/"lib/ollama/libfixture.so").symlink_to("../../../../outside")
        with self.assertRaisesRegex(stage.Hold,"ARCHIVE_LINK"):
            self.run_stage()

    def test_local_layout_actual_runtime_and_cherry_copy(self):
        store = self.original.parent/"store"
        store.mkdir(mode=0o700)
        (store/"blobs").mkdir(mode=0o700)
        def layer(kind, data):
            digest = hashlib.sha256(data).hexdigest()
            (store/"blobs"/("sha256-"+digest)).write_bytes(data)
            return dict(mediaType=kind,digest="sha256:"+digest,size=len(data))
        config = layer(local.r33._CONFIG,b"config")
        weight = layer(local.r33._MODEL,b"fixture weights")
        raw = json.dumps(dict(schemaVersion=2,
            mediaType="application/vnd.docker.distribution.manifest.v2+json",
            config=config,layers=[weight])).encode()
        manifest = store.joinpath(*local.r33.MANIFEST_PARTS)
        manifest.parent.mkdir(mode=0o700,parents=True)
        manifest.write_bytes(raw)
        fd = os.open(store,local.r33._DIR_FLAGS)
        try:
            runtime,models=local.stage_local_layout(self.fd,fd,self.original,
                expected_digest=hashlib.sha256(raw).hexdigest(),
                expected_size=config["size"]+weight["size"],
                deadline=time.monotonic()+10)
        finally:
            os.close(fd)
        self.assertEqual(runtime,self.original/"native-layout/runtime")
        self.assertEqual(models,self.original/"native-layout/models")
        self.assertEqual(models.joinpath(*local.r33.MANIFEST_PARTS).read_bytes(),raw)
        self.assertEqual((runtime/"bin/ollama").read_bytes(),self.files["bin/ollama"])


if __name__=="__main__":
    unittest.main()
