import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from argparse import Namespace
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/credenza_folder_size.py"
sys.path.insert(0, str(SCRIPT.parent))
import credenza_folder_size as size  # noqa: E402


class FolderSize(unittest.TestCase):
    def setUp(self):
        self.fixture = tempfile.TemporaryDirectory()
        self.addCleanup(self.fixture.cleanup)
        self.home = Path(self.fixture.name)
        self.parent = self.home / "parent"
        self.parent.mkdir()
        self.target = self.parent / "album"
        self.target.mkdir()

    def args(self, target=None, name=None, parent=None):
        target = target or self.target
        parent = parent or self.parent
        p = parent.stat()
        t = target.lstat()
        return ["--parent", str(parent), "--parent-dev", str(p.st_dev),
                "--parent-ino", str(p.st_ino), "--name", name or target.name,
                "--dev", str(t.st_dev), "--ino", str(t.st_ino),
                "--ctime-ns", str(t.st_ctime_ns)]

    def invoke(self, args=None):
        return subprocess.run([sys.executable, str(SCRIPT), *(args or self.args())],
                              capture_output=True, text=True, timeout=3,
                              env={**os.environ, "HOME": str(self.home)})

    def run_job(self, args=None):
        proc = self.invoke(args)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        return json.loads(proc.stdout)

    def test_allocated_sparse_hardlink_and_physical_entries(self):
        f = self.target / "data"
        f.write_bytes(b"x" * 10001)
        sub = self.target / "nested"
        sub.mkdir()
        os.link(f, sub / "hard")
        sparse = sub / "sparse"
        with sparse.open("wb") as output:
            output.truncate(5_000_000)
        (sub / "symbolic").symlink_to(self.home)
        os.mkfifo(sub / "unopened-fifo")
        row = self.run_job()
        self.assertEqual((row["state"], row["files"], row["folders"], row["entries"]),
                         ("ready", 2, 1, 6))
        self.assertEqual(row["bytes"], (f.stat().st_blocks + sparse.stat().st_blocks) * 512)
        self.assertEqual(row["basis"], "allocated")

    def test_budget_is_partial_not_total(self):
        for n in range(4):
            (self.target / str(n)).write_bytes(b"x")
        row = self.run_job(self.args() + ["--max-entries", "2"])
        self.assertEqual((row["state"], row["entries"], row["files"], row["limited"]),
                         ("partial", 2, 2, True))
        self.assertIn("entry_limit", row["reason"])

    def test_exact_budget_boundary_is_complete(self):
        (self.target / "file").touch()
        self.assertEqual(self.run_job(self.args() + ["--max-entries", "1"])["state"], "ready")

    def test_current_folder(self):
        row = self.run_job(self.args(target=self.parent, name=".", parent=self.parent))
        self.assertEqual((row["path"], row["folders"]), (str(self.parent), 1))

    def test_replaced_root_invalidates_receipt(self):
        args = self.args()
        self.target.rename(self.parent / "moved")
        self.target.mkdir()
        self.assertEqual(self.run_job(args)["state"], "stale")

    def test_selection_changed_since_prepare(self):
        args = self.args()
        (self.target / "new").touch()
        self.assertEqual(self.run_job(args)["state"], "stale")

    def test_symlink_selected_as_root_is_not_followed(self):
        symlink = self.parent / "other"
        symlink.symlink_to(self.target)
        self.assertEqual(self.run_job(self.args(target=symlink))["state"], "stale")

    def test_invalid_parent_escape_and_budget_refused(self):
        self.assertNotEqual(self.invoke(self.args(name="..")).returncode, 0)
        self.assertNotEqual(self.invoke(self.args() + ["--max-entries", "20001"]).returncode, 0)
        row = self.run_job(self.args(target=self.home, parent=self.home.parent))
        self.assertEqual(row["state"], "error")

    def job_namespace(self):
        fields = dict(zip(self.args()[::2], self.args()[1::2]))
        for field in ("--parent-dev", "--parent-ino", "--dev", "--ino", "--ctime-ns"):
            fields[field] = int(fields[field])
        return Namespace(**{k[2:].replace("-", "_"): v for k, v in fields.items()},
                         max_entries=20000, max_ms=1200)

    def test_foreign_mount_same_device_not_descended(self):
        nested = self.target / "simulated-bind"
        nested.mkdir()
        (nested / "never-counted").write_bytes(b"x")
        a = self.job_namespace()
        inode = nested.stat().st_ino
        real_mount = size.mount_id

        def simulated_fdinfo(opened):
            first = real_mount(opened)
            return first + 1 if os.fstat(opened).st_ino == inode else first

        with patch.dict(os.environ, HOME=str(self.home)), patch.object(size, "mount_id", simulated_fdinfo):
            row = size.measure(a)
        self.assertEqual((row["state"], row["entries"], row["files"], row["bytes"]),
                         ("partial", 1, 0, 0))
        self.assertEqual(row["reason"], "mount_boundary")

    def test_timeout_at_walk_returns_checked_partial(self):
        a = self.job_namespace()
        with patch.dict(os.environ, HOME=str(self.home)), patch.object(
                size.os, "scandir", side_effect=size.Budget("time_limit")):
            row = size.measure(a)
        self.assertEqual((row["state"], row["limited"], row["reason"]),
                         ("partial", True, "time_limit"))

    def test_time_exceeded_reported_honestly(self):
        for n in range(65):
            (self.target / str(n)).touch()
        row = self.run_job(self.args() + ["--max-ms", "1"])
        self.assertIn(row["state"], ("partial", "error", "ready"))
        if row["state"] != "ready":
            self.assertTrue(row["limited"])
            self.assertIn("time_limit", row["reason"])
        else:
            self.assertEqual(row["files"], 65)


if __name__ == "__main__":
    unittest.main()
