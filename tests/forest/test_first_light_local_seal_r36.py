"""Actual Fedora staged runtime + model + restricted-root seal fixture.

Run only in the existing disposable Fedora container. No real model,
provider launch, mounts, systemd service, or access to the operator's files.
"""
import hashlib
import json
import os
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

import first_light_hosted_r15 as hosted
import first_light_installed_runtime_r35 as installed
import first_light_materialize_r12 as r12
import first_light_local_artifact_r33 as r33
import first_light_result_r23 as result
import first_light_root_r19 as root
import first_light_stage1 as stage


class LocalSealTests(unittest.TestCase):
    def setUp(self):
        self.assertEqual(os.geteuid(), 0)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.base = self.home/"original"
        self.base.mkdir(mode=0o700)
        (self.base/"source").mkdir(mode=0o700)
        (self.base/"source/fixture.py").write_text("# benign fixture\n")
        self.install = self.home/"install"
        (self.install/"bin").mkdir(mode=0o700, parents=True)
        (self.install/"lib/ollama").mkdir(mode=0o700, parents=True)
        self.runtime_bytes = {"bin/ollama":b"benign-server",
            "lib/ollama/llama-server":b"benign-runner",
            "lib/ollama/libfixture.so.1":b"benign-library"}
        for name, data in self.runtime_bytes.items():
            (self.install/name).write_bytes(data)
        (self.install/"lib/ollama/libfixture.so").symlink_to("libfixture.so.1")
        records = {name:(len(data), hashlib.sha256(data).hexdigest())
                   for name,data in self.runtime_bytes.items()}
        links = {"lib/ollama/libfixture.so":"lib/ollama/libfixture.so.1"}
        pin = hashlib.sha256(json.dumps({"regular":records,"links":links},
            sort_keys=True,separators=(",",":")).encode("ascii")).hexdigest()
        self.store = self.home/"store"
        (self.store/"blobs").mkdir(mode=0o700,parents=True)
        self.blobs = {}
        def layer(kind, data):
            digest = hashlib.sha256(data).hexdigest()
            name = "sha256-"+digest
            self.blobs[name] = data
            (self.store/"blobs"/name).write_bytes(data)
            return dict(mediaType=kind,digest="sha256:"+digest,size=len(data))
        config = layer(r33._CONFIG,b"config")
        weight = layer(r33._MODEL,b"fixture weights")
        self.raw = json.dumps(dict(schemaVersion=2,
            mediaType="application/vnd.docker.distribution.manifest.v2+json",
            config=config,layers=[weight])).encode()
        manifest = self.store.joinpath(*r33.MANIFEST_PARTS)
        manifest.parent.mkdir(mode=0o700,parents=True)
        manifest.write_bytes(self.raw)
        self.digest = hashlib.sha256(self.raw).hexdigest()
        self.size = config["size"]+weight["size"]
        self.install_fd = os.open(self.install,r33._DIR_FLAGS)
        self.store_fd = os.open(self.store,r33._DIR_FLAGS)
        for fd in (self.install_fd,self.store_fd):
            self.addCleanup(os.close,fd)
        for module,name,value in ((hosted,"_base",self.base),
            (r12,"INVENTORY_SHA",pin),(r12,"BINARY_SHA",records["bin/ollama"][1])):
            p = (patch.object(module,name,return_value=value) if name=="_base"
                 else patch.object(module,name,value))
            p.start()
            self.addCleanup(p.stop)
        self.addCleanup(self.restore_modes)

    def restore_modes(self):
        for directory, dirs, files in os.walk(self.home):
            os.chmod(directory,0o700)

    def retain(self, **kwargs):
        args = dict(install_fd=self.install_fd,store_fd=self.store_fd,
            expected_digest=self.digest,expected_size=self.size,
            deadline=time.monotonic()+30,payload_uid=31001,payload_gid=31001)
        args.update(kwargs)
        return hosted.retain_local_unit_inputs("a"*32,**args)

    def test_actual_fedora_seal_from_combined_local_layout(self):
        addon = self.install/"lib/ollama/rocm_v7_2"
        addon.mkdir(mode=0o755)
        extra = addon/"unused-accelerator.so"
        extra.write_bytes(b"separate GPU add-on")
        with self.retain() as inputs:
            self.assertIs(type(inputs),hosted.LocalUnitInputs)
            self.assertEqual((inputs.manifest_digest,inputs.model_size),
                             (self.digest,self.size))
            layout = self.base/"stage/native-layout"
            self.assertFalse((layout/"runtime/lib/ollama/rocm_v7_2").exists())
            self.assertEqual(extra.read_bytes(),b"separate GPU add-on")
            for name,data in self.runtime_bytes.items():
                path=layout/"runtime"/name
                self.assertEqual(path.read_bytes(),data)
                self.assertEqual((path.stat().st_uid,path.stat().st_gid),(0,31001))
                self.assertEqual(path.stat().st_mode & 0o777,
                    0o550 if name in r12.EXECUTABLE_MEMBERS else 0o440)
                self.assertEqual((self.install/name).read_bytes(),data)
            for name,data in self.blobs.items():
                path=layout/"models/blobs"/name
                self.assertEqual(path.read_bytes(),data)
                self.assertEqual(path.stat().st_mode & 0o777,0o440)
                self.assertEqual((self.store/"blobs"/name).read_bytes(),data)
            self.assertEqual((layout/"models").joinpath(*r33.MANIFEST_PARTS).read_bytes(),self.raw)
            self.assertEqual((self.base/"payload-root/lib64").readlink(),Path("usr/lib64"))
            self.assertFalse((self.base/"payload-root/etc/shadow").exists())
            result.verify_local_result_fd(inputs.result_fd,fresh=True)
            with self.assertRaisesRegex(hosted.HostedHold,"R23_RESULT_HANDLE"):
                result.verify_result_fd(inputs.result_fd,fresh=True)
            for fd in (inputs.runtime_fd,inputs.models_fd,inputs.source_fd,inputs.root_fd):
                self.assertEqual(os.fstat(fd).st_uid,0)
                self.assertFalse(os.get_inheritable(fd))
            with self.assertRaisesRegex(hosted.HostedHold,"R15_COORDINATOR"):
                hosted.unit_argv(inputs)
            with self.assertRaises(FileExistsError):
                with self.retain():
                    self.fail("original stage reused")
            retained=(inputs.runtime_fd,inputs.models_fd,inputs.source_fd,inputs.root_fd,
                      inputs.host_net_fd,inputs.host_mount_fd,inputs.result_fd)
        for fd in retained:
            with self.assertRaises(OSError):
                os.fstat(fd)

    def test_bad_model_pin_never_builds_root_or_returns_inputs(self):
        with self.assertRaisesRegex(stage.Hold,"R33_MANIFEST_DIGEST"):
            with self.retain(expected_digest="f"*64):
                self.fail("bad model yielded inputs")
        self.assertFalse((self.base/"payload-root").exists())

    def test_wrong_fedora_profile_spends_nothing(self):
        with patch.object(root.platform,"freedesktop_os_release",
                          return_value={"ID":"fedora","VERSION_ID":"45"}):
            with self.assertRaisesRegex(hosted.HostedHold,"R34_FEDORA_RELEASE"):
                with self.retain():
                    self.fail("foreign Fedora profile accepted")
        self.assertFalse((self.base/"stage").exists())


if __name__=="__main__":
    unittest.main()
