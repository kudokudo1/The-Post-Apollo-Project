"""Disposable real Fedora root fixture, no model or provider execution."""
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest

import first_light_root_r19 as root


class FedoraRootTests(unittest.TestCase):
    def test_actual_fedora_root_and_unprivileged_python(self):
        # This test is explicitly selected only by the isolated Fedora CI job.
        self.assertEqual(os.geteuid(), 0)
        with tempfile.TemporaryDirectory(prefix="forest-fedora-root-") as tmp:
            base = Path(tmp)
            try:
                built = root.prepare_fedora_payload_root(base)
                self.assertEqual((built/"lib64").readlink(), Path("usr/lib64"))
                self.assertEqual((built/"lib64/ld-linux-x86-64.so.2").stat().st_mode & 0o777, 0o555)
                self.assertEqual((built/"usr/lib64/libmpdec.so.4").stat().st_mode & 0o777, 0o444)
                for name in root.FEDORA_LIBRARIES:
                    self.assertTrue((built/"usr/lib64"/name).read_bytes().startswith(b"\x7fELF"))
                for absent in ("etc/shadow", "etc/resolv.conf", "usr/local", "sys/fs/cgroup",
                               "usr/lib64/python3.14/site-packages", "usr/lib/python3.12"):
                    self.assertFalse((built/absent).exists())
                # Python starts before entering the restricted root, as in
                # the original payload. Fresh child imports real extensions
                # after chroot and credential drop, not a mocked loader.
                script = """
import os, sys
os.chroot(sys.argv[1])
os.chdir("/")
os.setgroups([])
os.setgid(31001)
os.setuid(31001)
assert os.geteuid() == 31001 and not os.getgroups()
import _decimal, sqlite3, ssl, ctypes, http.client, hashlib, uuid, socket, bz2, lzma
assert _decimal.Decimal("0.1") + _decimal.Decimal("0.2") == _decimal.Decimal("0.3")
with sqlite3.connect(":memory:") as db:
    assert db.execute("select 42").fetchone() == (42,)
for name in ("libstdc++.so.6", "libgomp.so.1", "libnuma.so.1"):
    ctypes.CDLL(name)
assert os.access("/lib64/ld-linux-x86-64.so.2", os.X_OK)
assert not os.path.exists("/etc/shadow")
print("FEDORA_ROOT_RUNTIME_IMPORTS_VERIFIED")
"""
                result = subprocess.run([sys.executable, "-I", "-B", "-S", "-c", script,
                                         str(built)], check=True, capture_output=True,
                                        text=True, timeout=15,
                                        env={"PATH":"/usr/bin:/bin", "LANG":"C.UTF-8"})
                self.assertEqual(result.stdout.strip(), "FEDORA_ROOT_RUNTIME_IMPORTS_VERIFIED")
            finally:
                for directory, dirs, files in os.walk(base):
                    os.chmod(directory, 0o700)


if __name__ == "__main__":
    unittest.main()
