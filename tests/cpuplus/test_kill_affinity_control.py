"""Affinity custody: actual disposable child, deterministic fault boundaries."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SOURCE = Path(__file__).resolve().parents[2] / "services/kill"
sys.path.insert(0, str(SOURCE))
import affinity_control as a
from resource_capability_probe import birth_identity


class AffinityTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.store = a.AffinityJournal(self.tmp.name)
        self.before = dict(cpus=[0, 2, 8], uid=os.geteuid(), cgroup="0::/test\n", online="0-8\n")
        self.after = dict(self.before, cpus=[2])
        self.req = dict(serial=1, pid=123, startTicks=456, comm="child",
                        operation="apply", original=[0, 2, 8], target=[2],
                        expectedSnapshot=self.before)

    def simulated(self, observations, req=None, error=None):
        fakefd = 987654
        close = os.close
        with mock.patch.object(a.os, "pidfd_open", return_value=fakefd), \
             mock.patch.object(a.os, "close", side_effect=lambda fd: None if fd == fakefd else close(fd)), \
             mock.patch.object(a.select, "poll"), \
             mock.patch.object(a, "journal_for_user", return_value=self.store), \
             mock.patch.object(a, "snapshot", side_effect=observations), \
             mock.patch.object(a.os, "sched_setaffinity", side_effect=error) as write:
            result = a.execute(self.req if req is None else req)
            return result, write.call_args_list

    def test_sparse_exact_masks(self):
        for invalid in ([], [2, 0], [2, 2], [True], [-1], [1048576],
                        list(range(257)), "0,2"):
            self.assertFalse(a.mask(invalid))
        self.assertTrue(a.allowed([0, 2, 8], [0, 2, 8], [2], "apply"))
        self.assertTrue(a.allowed([0, 2, 8], [2], [0, 2, 8], "restore"))
        self.assertFalse(a.allowed([0, 2, 8], [2], [3], "apply"))
        self.assertFalse(a.allowed([0, 2, 8], [2], [0], "restore"))

    def test_apply_reopen_restore(self):
        result, writes = self.simulated([self.before]*3+[self.after])
        self.assertEqual(result["state"], "applied")
        self.assertEqual(writes, [mock.call(123, {2})])
        self.assertEqual(self.store.read(123,456,"child")["phase"], "managed")
        recovered, writes = self.simulated([self.after], dict(self.req, operation="capture"))
        self.assertEqual(recovered["original"], [0,2,8])
        self.assertEqual(recovered["journalState"], "managed")
        self.assertEqual(writes, [])
        result, writes = self.simulated([self.after]*3+[self.before],
            dict(self.req, operation="restore", target=[0,2,8], expectedSnapshot=self.after))
        self.assertEqual(result["state"], "restored")
        self.assertEqual(writes, [mock.call(123, {0,2,8})])
        self.assertEqual(self.store.read(123,456,"child")["phase"], "restored")

    def test_refusal_no_write(self):
        for target in ([], [3], [2,2], [0,2,8], [True]):
            result, writes = self.simulated([self.before], dict(self.req,target=target))
            self.assertEqual(result["state"], "refused")
            self.assertEqual(writes, [])
        result, writes = self.simulated([self.before], dict(self.req,expectedSnapshot=self.after))
        self.assertEqual(result["state"], "refused")
        self.assertEqual(writes, [])
        self.assertEqual(list(Path(self.tmp.name).iterdir()), [])

    def test_post_mark_drift_and_pending_recovery(self):
        drift = dict(self.before,cgroup="0::/moved\n")
        result, writes = self.simulated([self.before,self.before,drift])
        self.assertEqual(result["state"], "unknown")
        self.assertFalse(result["attempted"])
        self.assertEqual(writes, [])
        self.assertEqual(self.store.read(123,456,"child")["phase"], "pending_unknown")
        recovered, writes = self.simulated([drift], dict(self.req,operation="capture"))
        self.assertEqual(recovered["state"], "unknown")
        self.assertEqual(recovered["original"], [0,2,8])
        self.assertEqual(writes, [])
        result, writes = self.simulated([self.before]*2)
        self.assertEqual(result["state"], "unknown")
        self.assertEqual(writes, [])

    def test_partial_readback_and_disk_failure(self):
        with mock.patch.object(self.store,"mark",side_effect=OSError("disk failure")):
            result,writes = self.simulated([self.before]*2)
        self.assertEqual(result["state"],"unknown")
        self.assertFalse(result["attempted"])
        self.assertEqual(writes,[])
        partial = dict(self.before,cpus=[0])
        result,writes = self.simulated([self.before]*3+[partial])
        self.assertEqual(result["state"],"unknown")
        self.assertTrue(result["attempted"])
        self.assertEqual(len(writes),1)
        self.assertEqual(self.store.read(123,456,"child")["phase"],"pending_unknown")

    def test_finish_failure_retains_intent(self):
        with mock.patch.object(self.store,"finish",side_effect=OSError("disk failure")):
            result,writes = self.simulated([self.before]*3+[self.after])
        self.assertEqual(result["state"],"unknown")
        self.assertEqual(len(writes),1)
        self.assertEqual(self.store.read(123,456,"child")["phase"],"pending_unknown")

    def test_disposable_child(self):
        child = subprocess.Popen([sys.executable,"-u","-c",
            "import time; print('ready'); time.sleep(30)"],stdout=subprocess.PIPE,text=True)
        try:
            self.assertEqual(child.stdout.readline().strip(),"ready")
            state, identity = birth_identity(child.pid)
            self.assertEqual(state,"observed")
            comm,birth = identity
            original = sorted(os.sched_getaffinity(child.pid))
            request = dict(serial=1,pid=child.pid,startTicks=birth,comm=comm,operation="capture")
            def invoke(req):
                cp = subprocess.run([sys.executable,"-B",str(SOURCE/"affinity_control.py"),
                    "--request",json.dumps(req)],capture_output=True,text=True,timeout=5,
                    check=True,env=dict(os.environ,XDG_STATE_HOME=self.tmp.name))
                return json.loads(cp.stdout)
            captured = invoke(request)
            if os.geteuid()==0 or os.getuid()!=os.geteuid():
                self.assertEqual(captured["state"],"refused")
                self.assertEqual(sorted(os.sched_getaffinity(child.pid)),original)
                return
            self.assertEqual(captured["state"],"observed",captured)
            self.assertEqual(captured["original"],original)
            self.assertEqual(invoke(dict(request,startTicks=birth+1))["state"],"refused")
            if len(original)<2:
                print("KILL_AFFINITY_SINGLE_CPU_REFUSAL_ONLY")
                self.assertEqual(sorted(os.sched_getaffinity(child.pid)),original)
                return
            target = [original[-1]]
            applied = invoke(dict(request,serial=2,operation="apply",original=original,
                                 target=target,expectedSnapshot=captured["before"]))
            self.assertEqual(applied["state"],"applied",applied)
            self.assertEqual(sorted(os.sched_getaffinity(child.pid)),target)
            recovered = invoke(dict(request,serial=3))
            self.assertEqual(recovered["journalState"],"managed")
            self.assertEqual(recovered["original"],original)
            restored = invoke(dict(request,serial=4,operation="restore",original=original,
                                  target=original,expectedSnapshot=recovered["before"]))
            self.assertEqual(restored["state"],"restored",restored)
            self.assertEqual(sorted(os.sched_getaffinity(child.pid)),original)
            self.assertEqual(invoke(dict(request,serial=5))["journalState"],"fresh")
            self.assertIsNone(child.poll())
            print("KILL_AFFINITY_REAL_ROUNDTRIP")
        finally:
            if child.poll() is None:
                child.terminate()
            child.wait(timeout=5)
            child.stdout.close()


if __name__ == "__main__":
    unittest.main()
