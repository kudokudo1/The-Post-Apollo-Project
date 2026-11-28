#!/usr/bin/env python3
"""K9a tests: real disposable capture/refusal; deterministic mutation contracts."""
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SOURCE = pathlib.Path(__file__).resolve().parents[2] / "services" / "kill"
sys.path.insert(0, str(SOURCE))
import priority_control as p
from priority_journal import PriorityJournal
from resource_capability_probe import birth_identity


class PriorityControlTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.journal = PriorityJournal(self.tmp.name)

    def request(self, **overrides):
        return dict(dict(serial=1, pid=123, startTicks=456, comm="child",
                         operation="apply", original=0, expected=0, target=5,
                         expectedSoft=20, expectedSnapshot=dict(nice=0, soft=20,
                             hard=20, scheduler=0, uid=os.geteuid())), **overrides)

    def simulated(self, snapshots, req=None, write_error=None):
        # Keep actual journal filesystem IO; only kernel target operations
        # and fake pidfd are mocked. The fake handle is never a real fd.
        fakefd = 987654
        real_close = os.close
        with mock.patch.object(p.os, "pidfd_open", return_value=fakefd), \
             mock.patch.object(p.os, "close", side_effect=lambda fd: None if fd == fakefd else real_close(fd)) as close, \
             mock.patch.object(p.select, "poll"), \
             mock.patch.object(p, "journal_for_user", return_value=self.journal), \
             mock.patch.object(p, "snapshot", side_effect=snapshots), \
             mock.patch.object(p.os, "setpriority", side_effect=write_error) as write:
            reply = p.execute(req or self.request())
            self.assertEqual(close.call_args_list.count(mock.call(fakefd)), 1)
            return reply, write.call_args_list

    def test_range(self):
        self.assertTrue(p.reversible_range(0, 0, 5, 20))
        self.assertTrue(p.reversible_range(19, 19, 18, 2))
        self.assertFalse(p.reversible_range(0, 0, 5, 0))
        self.assertFalse(p.reversible_range(0, 5, 0, 19))
        self.assertFalse(p.reversible_range(0, 0, -1, 20))
        self.assertFalse(p.reversible_range(True, 0, 1, 40))
        self.assertFalse(p.reversible_range(0, 0, 20, 40))

    def test_apply_and_restore(self):
        before = dict(nice=0, soft=20, hard=20, scheduler=0, uid=os.geteuid())
        after = dict(before, nice=5)
        applied, writes = self.simulated([before, before, before, after])
        self.assertEqual(applied["state"], "applied")
        self.assertEqual(applied["original"], 0)
        self.assertEqual(writes, [mock.call(os.PRIO_PROCESS, 123, 5)])
        self.assertEqual(self.journal.read(123,456,"child")["phase"], "managed")
        recovered, writes = self.simulated([after], self.request(operation="capture"))
        self.assertEqual((recovered["journalState"], recovered["original"]), ("managed", 0))
        self.assertEqual(writes, [])
        restored, writes = self.simulated([after, after, after, before],
            self.request(operation="restore", expected=5, target=0, expectedSnapshot=after))
        self.assertEqual(restored["state"], "restored")
        self.assertEqual(writes, [mock.call(os.PRIO_PROCESS, 123, 0)])
        self.assertEqual(self.journal.read(123,456,"child")["phase"], "restored")

    def test_refusal_and_unknown(self):
        before = dict(nice=0, soft=20, hard=20, scheduler=0, uid=os.geteuid())
        drift = dict(before, nice=1)
        for snapshots, req in [
            ([before], self.request(target=-1)),
            ([dict(before, soft=0)], self.request(expectedSoft=0)),
            ([drift], self.request()),
            ([before, drift], self.request()),
            ([before], self.request(operation="restore", target=5)),
            ([before], self.request(expectedSoft=21)),
            ([before], self.request(expectedSnapshot=dict(before, uid=os.geteuid()+1))),
        ]:
            with self.subTest(req=req, snapshots=snapshots):
                reply, writes = self.simulated(snapshots, req)
                self.assertEqual(reply["state"], "refused")
                self.assertFalse(reply["attempted"])
                self.assertEqual(writes, [])
        reply, writes = self.simulated([before, before, before, drift])
        self.assertEqual(reply["state"], "unknown")
        self.assertTrue(reply["attempted"])
        self.assertEqual(len(writes), 1)
        self.assertEqual(self.journal.read(123,456,"child")["phase"], "pending_unknown")
        recovered, writes = self.simulated([drift], self.request(operation="capture"))
        self.assertEqual(recovered["state"], "unknown")
        self.assertEqual(recovered["original"], 0)
        self.assertEqual(writes, [])
        reply, writes = self.simulated([before, before, before], self.request(pid=124), write_error=PermissionError("denied"))
        self.assertEqual(reply["state"], "unknown")
        self.assertEqual(len(writes), 1)

    def test_mark_failure_and_post_mark_drift(self):
        before = self.request()["expectedSnapshot"]
        with mock.patch.object(self.journal, "mark", side_effect=OSError("disk unavailable")):
            reply, writes = self.simulated([before,before])
        self.assertEqual(reply["state"], "unknown")
        self.assertFalse(reply["attempted"])
        self.assertEqual(writes, [])
        drift = dict(before, nice=1)
        reply, writes = self.simulated([before,before,drift])
        self.assertEqual(reply["state"], "unknown")
        self.assertFalse(reply["attempted"])
        self.assertEqual(writes, [])
        self.assertEqual(self.journal.read(123,456,"child")["phase"], "pending_unknown")

    def test_finish_failure_preserves_pending(self):
        before = self.request()["expectedSnapshot"]
        after = dict(before, nice=5)
        with mock.patch.object(self.journal, "finish", side_effect=OSError("disk unavailable")):
            reply, writes = self.simulated([before,before,before,after])
        self.assertEqual(reply["state"], "unknown")
        self.assertTrue(reply["attempted"])
        self.assertEqual(len(writes), 1)
        self.assertEqual(self.journal.read(123,456,"child")["phase"], "pending_unknown")
        reply, writes = self.simulated([after], self.request(operation="capture"))
        self.assertEqual(reply["state"], "unknown")
        self.assertEqual(writes, [])

    def test_invalid_and_noop(self):
        with mock.patch.object(p.os, "pidfd_open") as openfd:
            self.assertEqual(p.execute(self.request(pid=True))["state"], "refused")
            self.assertEqual(p.execute(self.request(operation="bad"))["state"], "refused")
            openfd.assert_not_called()
        before = dict(nice=0, soft=0, hard=0, scheduler=0, uid=os.geteuid())
        reply, writes = self.simulated([before], self.request(target=0, expectedSoft=0, expectedSnapshot=before))
        self.assertEqual(reply["state"], "unchanged")
        self.assertEqual(writes, [])

    def test_disposable_real_child(self):
        child = subprocess.Popen([sys.executable, "-u", "-c",
            "import time; print('ready'); time.sleep(30)"], stdout=subprocess.PIPE, text=True)
        try:
            self.assertEqual(child.stdout.readline().strip(), "ready")
            state, identity = birth_identity(child.pid)
            self.assertEqual(state, "observed")
            name, born = identity
            req = self.request(pid=child.pid, startTicks=born, comm=name, operation="capture")
            def invoke(request):
                cp = subprocess.run([sys.executable, "-B", str(SOURCE / "priority_control.py"),
                    "--request", json.dumps(request)], capture_output=True, text=True, timeout=5, check=True,
                    env=dict(os.environ, XDG_STATE_HOME=self.tmp.name))
                return json.loads(cp.stdout)
            initial = os.getpriority(os.PRIO_PROCESS, child.pid)
            captured = invoke(req)
            if os.geteuid() == 0 or os.getuid() != os.geteuid():
                self.assertEqual(captured["state"], "refused")
                self.assertEqual(os.getpriority(os.PRIO_PROCESS, child.pid), initial)
                return
            self.assertEqual(captured["state"], "observed", captured)
            self.assertEqual(captured["before"]["nice"], initial)
            self.assertEqual(invoke(dict(req, startTicks=born+1))["state"], "refused")
            soft = captured["before"]["soft"]
            apply = dict(req, operation="apply", original=initial, expected=initial,
                         target=initial, expectedSoft=soft, expectedSnapshot=captured["before"])
            self.assertEqual(invoke(apply)["state"], "unchanged")
            candidate = next((n for n in (initial+1, initial-1)
                              if p.reversible_range(initial, initial, n, soft)), None)
            if candidate is not None:
                applied = invoke(dict(apply, target=candidate))
                self.assertEqual(applied["state"], "applied", applied)
                self.assertEqual(os.getpriority(os.PRIO_PROCESS, child.pid), candidate)
                self.assertEqual(applied["journalState"], "managed")
                # Each invoke launches a new helper process; recover original
                # custody from disk, not the previous helper's memory.
                recovered = invoke(req)
                self.assertEqual(recovered["state"], "observed", recovered)
                self.assertEqual(recovered["journalState"], "managed")
                self.assertEqual(recovered["original"], initial)
                self.assertEqual(recovered["before"], applied["after"])
                restored = invoke(dict(apply, operation="restore", expected=candidate,
                                       expectedSnapshot=recovered["before"]))
                self.assertEqual(restored["state"], "restored", restored)
                self.assertEqual(restored["journalState"], "restored")
                self.assertEqual(os.getpriority(os.PRIO_PROCESS, child.pid), initial)
                recovered = invoke(req)
                self.assertEqual(recovered["journalState"], "fresh")
                self.assertEqual(recovered["original"], initial)
                print("KILL_PRIORITY_REAL_ROUNDTRIP")
            else:
                candidate = initial+1 if initial < 19 else initial-1
                refused = invoke(dict(apply, target=candidate))
                self.assertEqual(refused["state"], "refused", refused)
                self.assertFalse(refused["attempted"])
                print("KILL_PRIORITY_REAL_REFUSAL_ONLY: reversible range unavailable")
            self.assertEqual(os.getpriority(os.PRIO_PROCESS, child.pid), initial)
            self.assertIsNone(child.poll())
        finally:
            child.terminate()
            child.wait(timeout=5)
            child.stdout.close()


if __name__ == "__main__":
    unittest.main()
