"""Actual process ownership across handoff, write, death and re-admission."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from TaskHierarchyHandoffR3n2 import Handoff
from TaskHierarchySourceBackupR3c3 import write_new,read_bytes
from TaskHierarchyBackupR3n1 import MARKER,observe
from TaskInterruptedWriteReviewR3m4a import identity
from test_task_hierarchy_source_backup_r3c3 import legacy

HOST=ROOT/"services/projects/TaskOwnedProcessCandidateR3p3b.py"
class OwnedProcess(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-");self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        self.raw=legacy(3);write_new(self.root/"legacy-fixture.json",self.raw)
        write_new(self.root/"R3L3_TEST_ONLY",MARKER)
        self.db=self.root/"hierarchy-r3c2.db"
        with_owner=Handoff(self.root,"handoff-owner",bootstrap=True)
        try:
            with_owner.freeze();review=with_owner.prepare();with_owner.activate(review,True)
        finally:with_owner.close()
        self.review={"sourceDigest":review["sourceDigest"],"identity":review["identity"],"confirmed":True}
        self.env=dict(os.environ,GITHUB_ACTIONS="true",POST_APOLLO_R3P3B_DISPOSABLE_CI="1")
    def command(self,review=None):
        return [sys.executable,"-B","-I",str(HOST),"--rehearse",str(self.root),json.dumps(self.review if review is None else review)]
    def denied(self,review=None,env=None):
        p=subprocess.run(self.command(review),env=self.env if env is None else env,
            cwd=self.root,input="",capture_output=True,text=True,timeout=10)
        self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,"")
    def launch(self,review=None):
        p=subprocess.Popen(self.command(review),env=self.env,cwd=self.root,
                            stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        self.addCleanup(self.stop,p)
        line=p.stdout.readline()
        self.assertTrue(line,"owner refused startup")
        return p,json.loads(line)
    @staticmethod
    def stop(p):
        if p.poll() is None:p.kill()
        p.communicate(timeout=5)
        for stream in (p.stdin,p.stdout,p.stderr):stream.close()
    def write(self,p,first,seq=1,title="First service write"):
        base=first["packet"]
        request={"protocol":1,"session":first["session"],"id":seq,"surface":"HUB",
                 "method":"renameTask","revision":base["revision"],"digest":base["digest"],
                 "args":{"id":"t1","title":title}}
        p.stdin.write(json.dumps(request)+"\n");p.stdin.flush()
        return json.loads(p.stdout.readline())
    def test_ownership_death_and_exact_restart(self):
        initial=observe(self.db)
        self.denied({**self.review,"confirmed":False})
        p,first=self.launch()
        self.denied() # Another real process cannot acquire the same lock.
        self.assertEqual(observe(self.db),initial)
        receipt=self.write(p,first)
        self.assertTrue(receipt["ok"]);self.assertEqual(receipt["packet"]["revision"],1)
        p.kill();p.wait(timeout=5)
        after=observe(self.db)
        self.denied() # Old review cannot silently re-admit current DB.
        fresh={**self.review,"identity":identity(after)}
        q,second=self.launch(fresh)
        self.assertNotEqual(first["session"],second["session"])
        self.assertEqual(second["packet"]["digest"],after["result"]["digest"])
        self.assertEqual(observe(self.db),after)
        reply=self.write(q,second,title="Second explicit service write")
        self.assertTrue(reply["ok"])
        self.assertEqual(reply["packet"]["revision"],2)
        self.assertEqual(observe(self.db)["result"]["state"]["model"]["tasks"][0]["title"],"Second explicit service write")
        self.assertEqual(read_bytes(self.root/"legacy-fixture.json"),self.raw)
        self.assertEqual(read_bytes(self.root/"legacy-fixture.backup"),self.raw)
    def test_external_source_change_and_disabled_launch(self):
        before=observe(self.db)
        self.denied(env=dict(self.env,POST_APOLLO_R3P3B_DISPOSABLE_CI="0"))
        p,first=self.launch()
        (self.root/"legacy-fixture.json").write_bytes(self.raw+b"\n")
        result=self.write(p,first)
        self.assertFalse(result["ok"])
        self.assertEqual(result["error"],"WRITE_NOT_CONFIRMED")
        p.wait(timeout=5)
        self.assertEqual(observe(self.db),before)
        self.denied()
if __name__=="__main__":unittest.main(verbosity=2)
