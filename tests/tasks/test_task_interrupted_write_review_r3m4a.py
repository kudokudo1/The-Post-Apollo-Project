"""Real process loss before/after SQLite commit, never auto-acknowledge."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchyBackupR3n1 import observe,copy_database,MARKER
from TaskHierarchySourceBackupR3c3 import write_new
from TaskInterruptedWriteReviewR3m4a import review,identity
from TaskSharedAdmissionR3l3 import SharedAdmission
from test_task_shared_projection_r3l1 import local_state,store

class Interrupted(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-");self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name);write_new(self.root/"R3L3_TEST_ONLY",MARKER)
        self.file=self.root/"hierarchy-r3c2.db"
        store.initialize(self.file,local_state())
        self.initial=observe(self.file);self.baseline=identity(self.initial)
        self.a=SharedAdmission(self.file)
    def crash(self,phase,title="Interrupted title"):
        fixture=Path(__file__).parent.resolve()/"fixtures"
        # Simulate abrupt child loss at the real transaction boundary. No
        # Python finally cleanup or success reply executes in the child.
        code="""import os,sys
sys.path.insert(0,sys.argv[1])
from pathlib import Path
from TaskLifecycleSqliteR3c2c import mutate
from TaskHierarchySqliteR3c2 import m10l
phase=sys.argv[4]
original=m10l._stop
def stop(selected,at):
    if at==phase:os._exit(73)
    return original(selected,at)
m10l._stop=stop
mutate(Path(sys.argv[2]),1,sys.argv[3],{"action":"renameTask","id":"t1","title":sys.argv[5],"nowMs":1800000000100},record_history=True)
os._exit(74)
"""
        p=subprocess.run([sys.executable,"-B","-I","-c",code,str(fixture),str(self.file),
                          self.baseline["digest"],phase,title],capture_output=True,timeout=10)
        self.assertEqual(p.returncode,73,p.stderr.decode(errors="replace"))
        self.assertEqual(p.stdout,b"")
    def inspect(self,status,expected=None):
        before=observe(self.file)
        result=review(self.file,self.baseline,expected)
        self.assertEqual(result["status"],status)
        self.assertEqual(observe(self.file),before)
        for flag in ("writeReady","savedAcknowledged","clearDraft","replayAuthorized","attributionProven"):
            self.assertIs(result[flag],False)
        self.assertIs(result["manualReviewRequired"],True)
        return result
    def test_abrupt_before_commit(self):
        self.crash("before_commit")
        self.assertEqual(observe(self.file),self.initial)
        self.inspect("BASELINE_OBSERVED")
    def test_abrupt_after_commit_without_receipt(self):
        self.crash("after_commit")
        self.assertEqual(observe(self.file)["result"]["state"]["revision"],2)
        self.inspect("SUCCESSOR_OBSERVED_UNATTRIBUTED")
    def test_expected_state_still_not_acknowledgment(self):
        # A separately prepared fixture supplies an exact expected digest,
        # including history. It is not a production reservation or proof.
        d=self.root/"tasks-r3l3-expected";d.mkdir(mode=0o700)
        write_new(d/"R3L3_TEST_ONLY",MARKER)
        dest=d/"hierarchy-r3c2.db"
        copy_database(self.file,dest,1,self.baseline["digest"],self.baseline["historyDigest"])
        from TaskLifecycleSqliteR3c2c import mutate
        mutate(dest,1,self.baseline["digest"],{"action":"renameTask","id":"t1","title":"Interrupted title","nowMs":1800000000100},record_history=True)
        expected=identity(observe(dest))
        self.crash("after_commit")
        self.inspect("EXPECTED_STATE_OBSERVED_UNACKNOWLEDGED",expected)
        # An unrelated later write makes the old expected state stale.
        r=observe(self.file)["result"]
        self.a.submit("HUB","addTask",2,r["digest"],{"title":"Later"})
        self.inspect("DIVERGED_OR_UNVERIFIED_SUCCESSOR",expected)
    def test_corrupt_history_and_bad_token(self):
        self.crash("after_commit")
        con=store.connect(self.file,write=True)
        try:con.execute("UPDATE direct_history SET digest=?",("0"*64,))
        finally:con.close()
        self.assertEqual(review(self.file,self.baseline)["status"],"UNVERIFIED_DATABASE")
        self.assertFalse(review(self.file,self.baseline)["writeReady"])
        self.assertEqual(review(self.file,{"revision":True})["status"],"INVALID_REVIEW_INPUT")
if __name__=="__main__":unittest.main(verbosity=2)
