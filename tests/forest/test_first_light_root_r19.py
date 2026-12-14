"""Offline filesystem construction and child mount order; no mounts or Ollama."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch, call

import first_light_root_r19 as r


class RootTests(unittest.TestCase):
    def test_fresh_root_has_only_fixed_files_and_no_host_configuration(self):
        with tempfile.TemporaryDirectory() as temp:
            base = Path(temp)
            try:
                with patch.object(r.os, "geteuid", return_value=0), patch.object(
                        r, "LIBRARIES", ("libc.so.6", "ld-linux-x86-64.so.2")), patch.object(
                        r, "_stdlib_entries", return_value=iter([
                            Path("/usr/lib/python3.12/encodings/__init__.py")])), patch.object(
                        r, "_public_file", return_value=b"fixture"):
                    # CI is not root; fixture supplies root ownership check
                    # for the existing private base only.
                    original_stat = Path.stat
                    def stat_path(path, *args, **kwargs):
                        st = original_stat(path, *args, **kwargs)
                        if path == base:
                            from types import SimpleNamespace
                            return SimpleNamespace(st_uid=0, st_mode=st.st_mode)
                        return st
                    with patch.object(Path, "stat", stat_path):
                        root = r.prepare_payload_root(base)
                        self.assertEqual((root / "etc/hosts").read_bytes(),
                                         b"127.0.0.1 localhost\n")
                        self.assertFalse((root / "etc/shadow").exists())
                        self.assertFalse((root / "sys/fs/cgroup").exists())
                        self.assertEqual((root / "lib").readlink(), Path("usr/lib"))
                        self.assertEqual((root / "usr/lib/x86_64-linux-gnu/libc.so.6").read_bytes(), b"fixture")
                        self.assertEqual((root / "usr/lib/x86_64-linux-gnu/libc.so.6").stat().st_mode & 0o777, 0o444)
                        self.assertEqual((root / "lib64/ld-linux-x86-64.so.2").stat().st_mode & 0o777, 0o555)
                        self.assertEqual((root / "usr/lib/python3.12/encodings/__init__.py").read_bytes(), b"fixture")
                        with self.assertRaises(FileExistsError):
                            r.prepare_payload_root(base)
            finally:
                # Restore owner write on fixture directories for cleanup.
                for directory, dirs, files in os.walk(base):
                    os.chmod(directory, 0o700)

    def test_fedora_profile_never_autoselects_or_accepts_another_release(self):
        from types import SimpleNamespace
        with patch.object(r.sys, "platform", "linux"), patch.object(
                r.sys, "version_info", (3, 14, 10)), patch.object(
                r.os, "uname", return_value=SimpleNamespace(machine="x86_64")), patch.object(
                r.platform, "freedesktop_os_release",
                return_value={"ID":"fedora", "VERSION_ID":"44"}), patch.object(
                r, "_prepare_root", return_value="fixture") as build:
            self.assertEqual(r.prepare_fedora_payload_root(Path("/fixture")), "fixture")
            build.assert_called_once_with(Path("/fixture"),
                library_tree=r.FEDORA_LIBRARY_TREE, python_tree=r.FEDORA_PYTHON_TREE,
                libraries=r.FEDORA_LIBRARIES, fedora=True)
            build.reset_mock()
            r.prepare_payload_root(Path("/fixture"))
            build.assert_called_once_with(Path("/fixture"),
                library_tree=r.LIBRARY_TREE, python_tree=r.PYTHON_TREE,
                libraries=r.LIBRARIES, fedora=False)
            build.reset_mock()
            with patch.object(r.platform, "freedesktop_os_release",
                              return_value={"ID":"fedora", "VERSION_ID":"45"}):
                with self.assertRaisesRegex(ValueError, "R34_FEDORA_RELEASE"):
                    r.prepare_fedora_payload_root(Path("/fixture"))
            build.assert_not_called()

    def test_stdlib_excludes_local_packages_and_symlink(self):
        with tempfile.TemporaryDirectory() as temp:
            tree = Path(temp)
            for name in ("encodings", "site-packages", "dist-packages", "__pycache__"):
                (tree / name).mkdir()
                (tree / name / "sample.py").write_text("fixture")
            (tree / "sitecustomize.py").write_text("fixture")
            (tree / "foreign.py").symlink_to("/etc/passwd")
            self.assertEqual(list(r._stdlib_entries(tree)),
                             [tree / "encodings/sample.py"])

    def test_fixed_bind_never_recursive_and_readonly_flags(self):
        with patch.object(r, "_mount") as mount:
            r._bind("/fixture", "/target", readonly=True, noexec=True)
        self.assertEqual(mount.call_args_list, [
            call("/fixture", "/target", None, r.MS_BIND),
            call(None, "/target", None, r.MS_BIND | r.MS_REMOUNT |
                 r.MS_RDONLY | r.MS_NODEV | r.MS_NOSUID | r.MS_NOEXEC)])

    def test_root_mount_explicit_flags_and_noexec_refusal(self):
        from types import SimpleNamespace
        flags = os.ST_RDONLY | os.ST_NOSUID | os.ST_NODEV
        with patch.object(r.os, "statvfs", side_effect=[
                SimpleNamespace(f_flag=os.ST_RDONLY),
                SimpleNamespace(f_flag=flags)]), patch.object(r, "_mount") as mount:
            r._seal_root_mount()
        mount.assert_called_once_with(None, r.ROOT_VIEW, None,
            r.MS_BIND | r.MS_REMOUNT | r.MS_RDONLY | r.MS_NOSUID | r.MS_NODEV)
        with patch.object(r.os, "statvfs", side_effect=[
                SimpleNamespace(f_flag=os.ST_RDONLY),
                SimpleNamespace(f_flag=flags | os.ST_NOEXEC)]), patch.object(r, "_mount"):
            with self.assertRaisesRegex(ValueError, "R19_ROOT_FLAGS"):
                r._seal_root_mount()

    def test_no_arbitrary_executable_copied_to_root(self):
        with tempfile.TemporaryDirectory() as temp:
            with self.assertRaisesRegex(ValueError, "R19_ROOT_EXECUTABLE"):
                r._put(Path(temp), "usr/bin/foreign", b"fixture", executable=True)
