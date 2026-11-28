"""I/O priority qualification; actual writes target only our disposable child."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SOURCE = Path(__file__).resolve().parents[2] / "services/kill"
sys.path.insert(0,str(SOURCE))
import io_priority_control as p
from resource_capability_probe import birth_identity


class IoPriorityTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.store = p.IoPriorityJournal(self.tmp.name)
        self.before = dict(raw=0,uid=os.geteuid())
        self.after = dict(self.before,raw=p.BEST_EFFORT+5)
        self.req = dict(serial=1,pid=123,startTicks=456,comm="child",
            operation="apply",original=0,target=self.after["raw"],expectedSnapshot=self.before)

    def simulated(self,observations,req=None,error=None):
        fd = 987654
        close = os.close
        with mock.patch.object(p.os,"pidfd_open",return_value=fd), \
             mock.patch.object(p.os,"close",side_effect=lambda n: None if n == fd else close(n)), \
             mock.patch.object(p.select,"poll"), \
             mock.patch.object(p,"journal_for_user",return_value=self.store), \
             mock.patch.object(p,"snapshot",side_effect=observations), \
             mock.patch.object(p,"syscall_io",side_effect=error) as write:
            result = p.execute(self.req if req is None else req)
            return result,write.call_args_list

    def test_supported_values(self):
        for value in [0,p.IDLE,*range(p.BEST_EFFORT,p.BEST_EFFORT+8)]:
            self.assertTrue(p.valid_raw(value))
        for value in [True,-1,1,8192,8199,p.BEST_EFFORT+8,p.BEST_EFFORT+128,p.IDLE+1]:
            self.assertFalse(p.valid_raw(value))
        self.assertTrue(p.allowed(0,0,p.IDLE,"apply"))
        self.assertTrue(p.allowed(0,p.IDLE,0,"restore"))
        self.assertFalse(p.allowed(0,p.IDLE,0,"apply"))
        self.assertFalse(p.allowed(0,p.IDLE,p.BEST_EFFORT,"restore"))

    def test_apply_recover_restore_default(self):
        result,writes = self.simulated([self.before]*3+[self.after])
        self.assertEqual(result["state"],"applied")
        self.assertEqual(writes,[mock.call(123,self.after["raw"])])
        recovered,writes = self.simulated([self.after],dict(self.req,operation="capture"))
        self.assertEqual(recovered["original"],0)
        self.assertEqual(recovered["journalState"],"managed")
        self.assertEqual(writes,[])
        result,writes = self.simulated([self.after]*3+[self.before],
            dict(self.req,operation="restore",target=0,expectedSnapshot=self.after))
        self.assertEqual(result["state"],"restored")
        self.assertEqual(writes,[mock.call(123,0)])
        self.assertEqual(self.store.read(123,456,"child")["phase"],"restored")

    def test_unsupported_and_stale_refused(self):
        for target in (8192,p.BEST_EFFORT+8,p.IDLE+1,0,True):
            result,writes = self.simulated([self.before],dict(self.req,target=target))
            self.assertEqual(result["state"],"refused")
            self.assertEqual(writes,[])
        result,writes = self.simulated([self.before],dict(self.req,expectedSnapshot=self.after))
        self.assertEqual(result["state"],"refused")
        self.assertEqual(writes,[])
        self.assertEqual(list(Path(self.tmp.name).iterdir()),[])

    def test_mark_failure_and_drift(self):
        with mock.patch.object(self.store,"mark",side_effect=OSError("disk unavailable")):
            result,writes = self.simulated([self.before]*2)
        self.assertEqual(result["state"],"unknown")
        self.assertFalse(result["attempted"])
        self.assertEqual(writes,[])
        drift=dict(self.before,raw=p.IDLE)
        result,writes = self.simulated([self.before,self.before,drift])
        self.assertEqual(result["state"],"unknown")
        self.assertFalse(result["attempted"])
        self.assertEqual(writes,[])
        self.assertEqual(self.store.read(123,456,"child")["phase"],"pending_unknown")
        recovered,writes = self.simulated([drift],dict(self.req,operation="capture"))
        self.assertEqual(recovered["state"],"unknown")
        self.assertEqual(recovered["original"],0)
        self.assertEqual(writes,[])

    def test_partial_readback_and_no_retry(self):
        result,writes = self.simulated([self.before]*3+[dict(self.before,raw=p.IDLE)])
        self.assertEqual(result["state"],"unknown")
        self.assertTrue(result["attempted"])
        self.assertEqual(len(writes),1)
        result,writes = self.simulated([self.before]*2)
        self.assertEqual(result["state"],"unknown")
        self.assertFalse(result["attempted"])
        self.assertEqual(writes,[])

    def test_finish_failure_retains_pending(self):
        with mock.patch.object(self.store,"finish",side_effect=OSError("disk unavailable")):
            result,writes = self.simulated([self.before]*3+[self.after])
        self.assertEqual(result["state"],"unknown")
        self.assertEqual(len(writes),1)
        self.assertEqual(self.store.read(123,456,"child")["phase"],"pending_unknown")

    def test_unsupported_abi_before_syscall(self):
        with mock.patch.object(p.platform,"machine",return_value="unsupported"), \
             mock.patch.object(p.ctypes,"CDLL") as libc:
            with self.assertRaises(ValueError):
                p.syscall_io(123)
            libc.assert_not_called()

    def test_real_disposable_child(self):
        child = subprocess.Popen([sys.executable,"-u","-c",
            "import time; print('ready'); time.sleep(30)"],stdout=subprocess.PIPE,text=True)
        try:
            self.assertEqual(child.stdout.readline().strip(),"ready")
            state,ident = birth_identity(child.pid)
            self.assertEqual(state,"observed")
            comm,birth = ident
            request = dict(serial=1,pid=child.pid,startTicks=birth,comm=comm,operation="capture")
            def invoke(req):
                cp = subprocess.run([sys.executable,"-B",str(SOURCE/"io_priority_control.py"),
                    "--request",json.dumps(req)],capture_output=True,text=True,timeout=5,
                    check=True,env=dict(os.environ,XDG_STATE_HOME=self.tmp.name))
                return json.loads(cp.stdout)
            original = p.syscall_io(child.pid)
            captured = invoke(request)
            if os.geteuid()==0 or os.getuid()!=os.geteuid():
                self.assertEqual(captured["state"],"refused")
                self.assertEqual(p.syscall_io(child.pid),original)
                return
            self.assertEqual(captured["state"],"observed",captured)
            self.assertEqual(captured["original"],original)
            self.assertEqual(invoke(dict(request,startTicks=birth+1))["state"],"refused")
            serial = 1
            current = captured
            # Qualify both classes and exact original restoration independently.
            for target in (p.BEST_EFFORT+5 if original!=p.BEST_EFFORT+5 else p.BEST_EFFORT+6,p.IDLE):
                if target == current["before"]["raw"]:
                    continue
                serial += 1
                applied = invoke(dict(request,serial=serial,operation="apply",original=original,
                    target=target,expectedSnapshot=current["before"]))
                self.assertEqual(applied["state"],"applied",applied)
                self.assertEqual(p.syscall_io(child.pid),target)
                serial += 1
                current = invoke(dict(request,serial=serial))
                self.assertEqual(current["original"],original)
                self.assertEqual(current["journalState"],"fresh" if target==original else "managed")
            if current["before"]["raw"] != original:
                serial += 1
                restored = invoke(dict(request,serial=serial,operation="restore",original=original,
                    target=original,expectedSnapshot=current["before"]))
                self.assertEqual(restored["state"],"restored",restored)
                self.assertEqual(restored["journalState"],"restored")
            self.assertEqual(p.syscall_io(child.pid),original)
            self.assertEqual(invoke(dict(request,serial=serial+1))["journalState"],"fresh")
            self.assertIsNone(child.poll())
            print("KILL_IO_PRIORITY_REAL_ROUNDTRIP")
        finally:
            if child.poll() is None:
                child.terminate()
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(timeout=5)
            child.stdout.close()


if __name__ == "__main__":
    unittest.main()
