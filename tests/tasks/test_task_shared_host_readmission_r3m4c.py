"""Actual host process wire: separate native state issues from database/IPC."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchyBackupR3n1 import observe,MARKER
from TaskHierarchySourceBackupR3c3 import write_new
from TaskInterruptedWriteReviewR3m4a import identity
from TaskHierarchySqliteR3c2 import initialize
from test_task_shared_projection_r3l1 import local_state

HOST=ROOT/"tests/tasks/fixtures/TaskSharedProcessHostR3m1.py"

class HostReadmission(unittest.TestCase):
    def test_real_host_crash_and_inspection(self):
        assert os.environ.get("GITHUB_ACTIONS")=="true"
        assert os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
        assert os.environ.get("POST_APOLLO_R3M4C_FAULT_CI")=="1"
        for phase in ("before_commit","after_commit"):
            with self.subTest(phase=phase),tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as tmp:
                root=Path(tmp);write_new(root/"R3L3_TEST_ONLY",MARKER)
                file=root/"hierarchy-r3c2.db";initialize(file,local_state())
                old=observe(file);baseline=identity(old)
                cmd=[sys.executable,"-B","-I",str(HOST),str(file)]
                child=subprocess.Popen(cmd+["fault",phase],cwd=ROOT,stdin=subprocess.PIPE,
                                       stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
                try:
                    first=json.loads(child.stdout.readline())
                    self.assertEqual(first["id"],0)
                    self.assertEqual({k:first["packet"][k] for k in baseline},baseline)
                    q={"protocol":1,"session":first["session"],"id":1,"surface":"HUB","method":"setTaskDone",
                       "revision":baseline["revision"],"digest":baseline["digest"],"args":{"id":"t1","done":True}}
                    out,err=child.communicate(json.dumps(q)+"\n",timeout=10)
                    self.assertEqual(child.returncode,73,(phase,child.returncode,out,err))
                    self.assertEqual(out,"")
                finally:
                    if child.poll() is None:child.kill();child.communicate()
                # No Qt process or UI state participates in this observation.
                result=subprocess.run(cmd+["inspect",json.dumps(baseline)],cwd=ROOT,
                                      capture_output=True,text=True,timeout=10)
                self.assertEqual(result.returncode,0,result.stderr)
                p=json.loads(result.stdout)
                expected="BASELINE_OBSERVED" if phase=="before_commit" else "SUCCESSOR_OBSERVED_UNATTRIBUTED"
                self.assertEqual(p["status"],expected,(phase,p["status"]))
                self.assertEqual(p["observed"],identity(observe(file)))
                # A readable but non-private marker must still be refused.
                marker=root/"R3L3_TEST_ONLY"
                marker.chmod(0o644)
                unsafe=subprocess.run(cmd+["inspect",json.dumps(baseline)],cwd=ROOT,
                                      capture_output=True,text=True,timeout=10)
                self.assertEqual(unsafe.returncode,0,unsafe.stderr)
                unsafe_report=json.loads(unsafe.stdout)
                self.assertEqual(unsafe_report["status"],"INVALID_REVIEW_INPUT")
                self.assertIs(unsafe_report["writeReady"],False)
                marker.chmod(0o600)
                self.assertEqual(p["observed"]["revision"],1 if phase=="before_commit" else 2)
                for flag in ("writeReady","savedAcknowledged","clearDraft","replayAuthorized","attributionProven"):
                    self.assertIs(p[flag],False)
                wrong={**p["observed"],"digest":"0"*64}
                denied=subprocess.run(cmd+["resume",json.dumps(wrong)],cwd=ROOT,input="",
                                      capture_output=True,text=True,timeout=10)
                self.assertNotEqual(denied.returncode,0);self.assertEqual(denied.stdout,"")
                reopened=subprocess.run(cmd+["resume",json.dumps(p["observed"])],cwd=ROOT,input="",
                                         capture_output=True,text=True,timeout=10)
                self.assertEqual(reopened.returncode,0,reopened.stderr)
                fresh=json.loads(reopened.stdout)
                self.assertNotEqual(fresh["session"],first["session"])
                self.assertEqual({k:fresh["packet"][k] for k in baseline},p["observed"])
                self.assertEqual(identity(observe(file)),p["observed"])
if __name__=="__main__":unittest.main(verbosity=2)
