import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from test_task_hierarchy_sqlite_r3c2 import baseline

HOST=Path(__file__).parent/"fixtures/TaskProjectProcessHostR3k.py"

class Wire(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix="tasks-r3k-")
        self.addCleanup(self.temp.cleanup)
        self.file=Path(self.temp.name)/"hierarchy-r3c2.db"
        initialize(self.file,baseline())
        (self.file.parent/"R3K_TEST_ONLY").write_bytes(b"R3K_SYNTHETIC_ONLY\n")
        self.proc=None
        self.addCleanup(self.stop)
    def start(self,armed=True):
        env=dict(os.environ,POST_APOLLO_R3K_DISPOSABLE_CI="1" if armed else "0")
        self.proc=subprocess.Popen([sys.executable,"-B","-I",str(HOST),str(self.file)],env=env,stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
        raw=self.proc.stdout.readline()
        return json.loads(raw) if raw else None
    def stop(self):
        if self.proc is not None:
            self.proc.stdin.close()
            self.proc.wait(timeout=5)
            self.proc.stdout.close()
            self.proc=None
    def send(self,q):
        self.proc.stdin.write(json.dumps(q)+"\n");self.proc.stdin.flush()
        raw=self.proc.stdout.readline()
        return json.loads(raw) if raw else None
    def test_roundtrip_reopen_and_refusal(self):
        hello=self.start();s=hello["snapshot"]
        self.assertEqual(s["revision"],1)
        session=hello["session"]
        q={"protocol":1,"session":session,"id":1,"kind":"edit","revision":1,"digest":s["digest"],"command":{"action":"remove","id":"b1"}}
        reply=self.send(q)
        self.assertTrue(reply["ok"])
        self.assertEqual(reply["snapshot"]["revision"],2)
        q["id"]=2
        stale=self.send(q)
        self.assertFalse(stale["ok"])
        self.assertEqual(stale["snapshot"],reply["snapshot"])
        self.stop()
        hello=self.start()
        self.assertNotEqual(hello["session"],session)
        self.assertEqual(hello["snapshot"],reply["snapshot"])
        s=hello["snapshot"]
        restored=self.send({"protocol":1,"session":hello["session"],"id":1,"kind":"edit","revision":2,"digest":s["digest"],"command":{"action":"undo"}})
        self.assertTrue(restored["ok"])
        self.assertEqual(restored["snapshot"]["revision"],3)
        self.assertEqual(read(self.file)["state"]["origins"],baseline()["origins"])
    def test_wrong_session_terminates_without_write(self):
        old=read(self.file)
        hello=self.start()
        self.assertIsNone(self.send({"protocol":1,"session":"0"*48,"id":1,"kind":"snapshot"}))
        self.assertEqual(self.proc.wait(timeout=5),1)
        self.assertEqual(read(self.file),old)
    def test_duplicate_sequence_terminates_without_write(self):
        old=read(self.file);hello=self.start()
        q={"protocol":1,"session":hello["session"],"id":1,"kind":"snapshot"}
        self.assertTrue(self.send(q)["ok"])
        self.assertIsNone(self.send(q))
        self.assertEqual(self.proc.wait(timeout=5),1)
        self.assertEqual(read(self.file),old)
    def test_unarmed_refused(self):
        old=read(self.file)
        self.assertIsNone(self.start(False))
        self.assertEqual(self.proc.wait(timeout=5),1)
        self.assertEqual(read(self.file),old)

if __name__=="__main__":unittest.main(verbosity=2)
