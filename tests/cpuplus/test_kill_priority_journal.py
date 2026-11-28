"""Offline priority journal contracts: no resource-setting syscalls."""
import fcntl
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "services/kill"))
import priority_journal as j


class JournalTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.directory = Path(self.tmp.name)
        self.store = j.PriorityJournal(self.directory)
        self.target = (123, 456, "worker")
        self.before = dict(nice=0, soft=20, hard=20, scheduler=0, uid=os.geteuid())
        self.after = dict(self.before, nice=5)

    def mark(self, **kw):
        args = dict(operation="apply", original=0, before=self.before, requested=5)
        return self.store.mark(*self.target, **dict(args, **kw))

    def test_reopen_and_restore(self):
        self.assertIsNone(self.store.read(*self.target))
        self.assertEqual(list(self.directory.iterdir()), [])
        token = self.mark()
        other = j.PriorityJournal(self.directory)
        pending = other.read(*self.target)
        self.assertEqual(pending["phase"], "pending_unknown")
        self.assertEqual(pending["original"], 0)
        with self.assertRaises(j.JournalRefused):
            self.mark()
        managed = other.finish(*self.target, token=token, after=self.after)
        self.assertEqual(managed["phase"], "managed")
        self.assertEqual(self.store.read(*self.target), managed)
        token2 = self.mark(operation="restore", before=self.after, requested=0)
        self.assertNotEqual(token2, token)
        self.assertEqual(other.read(*self.target)["original"], 0)
        restored = other.finish(*self.target, token=token2, after=self.before)
        self.assertEqual(restored["phase"], "restored")
        self.assertEqual(self.store.read(*self.target), restored)

    def test_wrong_completion_never_clears_marker(self):
        token = self.mark()
        pending = self.store.read(*self.target)
        for bad_token, readback in [(str(j.uuid.uuid4()), self.after),
                                    (token, self.before),
                                    (token, dict(self.after, soft=21, hard=21))]:
            with self.assertRaises(j.JournalRefused):
                self.store.finish(*self.target, token=bad_token, after=readback)
            self.assertEqual(self.store.read(*self.target), pending)

    def test_changed_ownership_refused(self):
        token = self.mark()
        managed = self.store.finish(*self.target, token=token, after=self.after)
        for change in [dict(before=dict(self.after, nice=6), requested=7),
                       dict(before=self.after, original=1, requested=7)]:
            with self.assertRaises(j.JournalRefused):
                self.mark(**change)
        self.assertEqual(self.store.read(*self.target), managed)

    def test_identity_and_boot_isolation(self):
        self.mark()
        self.assertIsNone(self.store.read(123, 457, "worker"))
        with self.assertRaises(j.JournalRefused):
            self.store.read(123, 456, "other")
        scope = j.scope()
        with mock.patch.object(j, "scope", return_value=dict(scope, boot=str(j.uuid.uuid4()))):
            self.assertIsNone(self.store.read(*self.target))
        self.assertEqual(self.store.read(*self.target)["phase"], "pending_unknown")

    def test_renamed_live_process_cannot_start_new_baseline(self):
        token = self.mark()
        self.store.finish(*self.target, token=token, after=self.after)
        original = self.store.read(*self.target)
        for name in ("other", "worker-2"):
            other = j.PriorityJournal(self.directory)
            with self.assertRaises(j.JournalRefused):
                other.read(123, 456, name)
            with self.assertRaises(j.JournalRefused):
                other.mark(123, 456, name, operation="apply", original=5,
                           before=self.after, requested=7)
        self.assertEqual(self.store.read(*self.target), original)
        self.assertEqual(len(list(self.directory.iterdir())), 1)

    def test_legacy_original_retained_and_duplicate_refused(self):
        token = self.mark()
        stable, = self.directory.iterdir()
        ctx, target = j.scope(), j.identity(*self.target)
        legacy = self.directory / j.filename(ctx, target)
        stable.rename(legacy)
        with self.assertRaises(j.JournalRefused):
            self.store.read(123, 456, "renamed")
        managed = self.store.finish(*self.target, token=token, after=self.after)
        self.assertEqual(managed["original"], 0)
        restored_token = self.mark(operation="restore", before=self.after, requested=0)
        self.store.finish(*self.target, token=restored_token, after=self.before)
        self.assertEqual(list(self.directory.iterdir()), [legacy])
        stable.write_bytes(legacy.read_bytes())
        stable.chmod(0o600)
        with self.assertRaises(j.JournalRefused):
            self.store.read(*self.target)
        self.assertEqual(legacy.read_bytes(), stable.read_bytes())

    def test_affinity_and_io_share_stable_rename_fence(self):
        from affinity_control import AffinityJournal
        from io_priority_control import IoPriorityJournal
        for cls, original, before, requested in (
                (AffinityJournal,[0,1],{"cpus":[0,1],"uid":os.geteuid(),"cgroup":"0::/x","online":"0-1"},[0]),
                (IoPriorityJournal,0,{"raw":0,"uid":os.geteuid()},16388)):
            with tempfile.TemporaryDirectory() as directory:
                journal=cls(directory)
                journal.mark(*self.target,operation="apply",original=original,before=before,requested=requested)
                for name in ("renamed","other"):
                    with self.assertRaises(j.JournalRefused):
                        cls(directory).read(123,456,name)
                path,=Path(directory).iterdir()
                path.rename(Path(directory)/j.filename(j.scope(),j.identity(*self.target)))
                with self.assertRaises(j.JournalRefused):
                    cls(directory).read(123,456,"renamed")
                self.assertEqual(cls(directory).read(*self.target)["original"],original)

    def test_legacy_scan_bound_refuses_new_baseline(self):
        self.mark()
        with mock.patch.object(j.PriorityJournal, "MAX_ENTRIES", 0):
            with self.assertRaises(j.JournalRefused):
                self.store.read(123, 457, "worker")
        self.assertEqual(len(list(self.directory.iterdir())), 1)

    def test_directory_fsync_failure_leaves_pending_marker(self):
        with mock.patch.object(j.os, "fsync", side_effect=[None,OSError("directory sync failure")]):
            with self.assertRaises(OSError):
                self.mark()
        self.assertEqual(self.store.read(*self.target)["phase"], "pending_unknown")
        with self.assertRaises(j.JournalRefused):
            self.store.read(123,456,"renamed")

    def test_invalid_intents_write_nothing(self):
        for bad in [dict(requested=0), dict(requested=-1), dict(original=1),
                    dict(operation="restore", requested=0),
                    dict(before=dict(self.before, soft=0, hard=0))]:
            with self.assertRaises(j.JournalRefused):
                self.mark(**bad)
        self.assertEqual(list(self.directory.iterdir()), [])

    def test_corruption_and_symlink_fail_closed(self):
        self.mark()
        path, = self.directory.iterdir()
        path.write_text("{}")
        with self.assertRaises(j.JournalRefused):
            self.mark()
        self.assertEqual(path.read_text(), "{}")
        path.unlink()
        victim = self.directory / "victim"
        victim.write_text("unchanged")
        path.symlink_to(victim)
        with self.assertRaises(OSError):
            self.mark()
        self.assertEqual(victim.read_text(), "unchanged")

    def test_lock_and_private_directory(self):
        fd = os.open(self.directory, os.O_RDONLY | os.O_DIRECTORY)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            with self.assertRaises(BlockingIOError):
                self.mark()
        finally:
            os.close(fd)
        self.directory.chmod(0o755)
        with self.assertRaises(j.JournalRefused):
            self.mark()
        self.directory.chmod(0o700)
        self.assertEqual(list(self.directory.iterdir()), [])

    def test_fsync_failure_does_not_return_admission(self):
        with mock.patch.object(j.os, "fsync", side_effect=OSError("disk failure")):
            with self.assertRaises(OSError):
                self.mark()
        self.assertIsNone(self.store.read(*self.target))
        self.assertEqual(list(self.directory.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
