"""Reproduce the actual failing seal only, using disposable benign files.

Explicit hosted CI fixture. No acquisition, actual provider, cgroup writes,
mounts, namespace change, service launch, or native authority.
"""
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import first_light_hosted_r15 as hosted
import first_light_root_r19 as root


@unittest.skipUnless(os.geteuid() == 0 and
    os.environ.get("FIRST_LIGHT_REAL_SEAL_FIXTURE") == "1",
    "explicit disposable root-owned CI fixture only")
class ActualSealTests(unittest.TestCase):
    def test_fixed_public_system_library_inventory(self):
        # Read only the already fixed public system paths. The subtest
        # identifies the missing dependency without any provider launch.
        budget = [0, 0]
        for name in root.LIBRARIES:
            with self.subTest(fixed_library=name):
                data = root._public_file(root.LIBRARY_TREE / name,
                                         root.LIBRARY_TREE, budget)
                self.assertTrue(data.startswith(b"\x7fELF"))

    def test_decimal_uses_bundled_mpdecimal_on_original_host(self):
        import _decimal
        # Check actual ELF DT_NEEDED, not package names or a mocked library.
        extension = Path(_decimal.__file__).resolve(strict=True)
        self.assertTrue(extension.is_relative_to(root.PYTHON_TREE))
        result = subprocess.run(
            ["/usr/bin/readelf", "-d", str(extension)],
            check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            timeout=5, text=True,
            env={"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8"})
        self.assertIn("(NEEDED)", result.stdout)
        self.assertNotIn("libmpdec", result.stdout)
        self.assertNotIn("libmpdec.so.3", root.LIBRARIES)
        self.assertEqual(str(_decimal.Decimal("0.1") + _decimal.Decimal("0.2")),
                         "0.3")

    def test_actual_seal_with_dummy_runtime_and_models(self):
        # Fresh temp root replaces the fixed production-free staging locator
        # only. No substitution of file ownership, kernel FDs, root builder,
        # or seal implementation.
        with tempfile.TemporaryDirectory(prefix="first-light-seal-fixture-") as temp:
            base = Path(temp)
            stage = base / "stage"
            native = stage / "native-layout"
            runtime = native / "runtime"
            models = native / "models"
            source = base / "source"
            uid, gid = 31000, 31001
            for path in (stage, native, runtime, models, runtime / "bin",
                         runtime / "lib", runtime / "lib/ollama",
                         models / "blobs", source):
                path.mkdir(mode=0o700)
            binary = runtime / "bin/ollama"
            binary.write_bytes(b"benign non-executable fixture")
            runner = runtime / hosted.layout.RUNNER_MEMBER
            runner.write_bytes(Path("/usr/bin/true").read_bytes())
            runner.chmod(0o400)
            quantizer = runtime / "lib/ollama/llama-quantize"
            quantizer.write_bytes(runner.read_bytes())
            quantizer.chmod(0o500)
            library = runtime / "lib/fake.so"
            library.write_bytes(b"benign library fixture")
            link = runtime / "lib/fake.so.1"
            link.symlink_to("fake.so")
            model = models / "blobs/fixture"
            model.write_bytes(b"benign model fixture")
            (source / "fixture.py").write_text("# benign fixture\n")
            for directory, dirs, files in os.walk(stage, topdown=False):
                for name in files:
                    os.chown(Path(directory) / name, uid, uid,
                             follow_symlinks=False)
                os.chown(directory, uid, uid)
            with patch.object(hosted, "_base", return_value=base):
                with hosted.retain_unit_inputs("a"*32, staging_uid=uid,
                        payload_uid=gid, payload_gid=gid) as inputs:
                    self.assertEqual(os.fstat(inputs.runtime_fd).st_uid, 0)
                    self.assertEqual(os.fstat(inputs.models_fd).st_gid, gid)
                    self.assertEqual(stat.S_IMODE(binary.stat().st_mode), 0o550)
                    self.assertEqual(stat.S_IMODE(runner.stat().st_mode), 0o550)
                    self.assertEqual((runner.stat().st_uid, runner.stat().st_gid), (0, gid))
                    self.assertEqual(stat.S_IMODE(quantizer.stat().st_mode), 0o440)
                    self.assertEqual(stat.S_IMODE(library.stat().st_mode), 0o440)
                    # Execute only the benign fixture after the actual seal.
                    subprocess.run([str(runner)], check=True, timeout=2,
                                   env={"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8"})
                    with self.assertRaises(PermissionError):
                        subprocess.run([str(quantizer)], check=True, timeout=2)
                    self.assertEqual(stat.S_IMODE(model.stat().st_mode), 0o440)
                    self.assertEqual(link.readlink(), Path("fake.so"))
                    self.assertEqual(link.lstat().st_uid, 0)
                    self.assertEqual(os.fstat(inputs.root_fd).st_uid, 0)
                    self.assertTrue((base / "payload-root/etc/hosts").is_file())
                    self.assertFalse((base / "payload-root/etc/shadow").exists())
                    self.assertTrue((base / "payload-root/lib64/ld-linux-x86-64.so.2").is_file())
                    self.assertEqual(os.fstat(inputs.result_fd).st_size, 0)
