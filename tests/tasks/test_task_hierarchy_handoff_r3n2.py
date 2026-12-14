"""Actual cooperative file/DB writes, OS owner contention, migration and restart."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchyHandoffR3n2 import Handoff
from TaskHierarchySourceBackupR3c3 import paths,write_new,digest,read_bytes
from TaskHierarchyBackupR3n1 import MARKER,observe
from TaskHierarchySqliteR3c2 import Error
from test_task_hierarchy_source_backup_r3c3 import legacy

class Cutover(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-");self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name);write_new(self.root/"R3L3_TEST_ONLY",MARKER)
        self.source,self.backup,self.db,*_=paths(self.root)
        self.original=legacy(3);write_new(self.source,self.original)
        self.h=Handoff(self.root,"owner-first",bootstrap=True);self.addCleanup(self.h.close)
    def ready(self):
        self.h.freeze();review=self.h.prepare();self.h.activate(review,True);return review
    def test_real_handoff_and_preservation(self):
        doc=json.loads(self.original);doc["tasks"][0]["title"]="Last JSON edit"
        raw=json.dumps(doc,ensure_ascii=False).encode("utf-8")
        self.assertTrue(self.h.state()["jsonReady"]);self.assertFalse(self.h.state()["sqliteReady"])
        self.h.json_save("legacy-stage-one",digest(self.original),raw)
        self.h.freeze()
        self.assertFalse(self.h.state()["jsonReady"]);self.assertFalse(self.h.state()["sqliteReady"])
        with self.assertRaisesRegex(Error,"JSON_ADMISSION_CLOSED"):
            self.h.json_save("legacy-stage-two",digest(raw),self.original)
        review=self.h.prepare()
        with self.assertRaisesRegex(Error,"SQLITE_ADMISSION_CLOSED"):
            self.h.submit("HUB","addTask",0,review["identity"]["digest"],{"title":"Too soon"})
        with self.assertRaisesRegex(Error,"EXACT_TEST_REVIEW_REQUIRED"):self.h.activate(review,False)
        self.h.activate(review,True)
        self.assertTrue(self.h.state()["sqliteReady"]);self.assertFalse(self.h.state()["jsonReady"])
        r=self.h.submit("HUB","renameTask",0,review["identity"]["digest"],{"id":"t1","title":"First SQLite edit"})
        self.assertEqual(r["state"]["revision"],1)
        self.assertEqual(r["state"]["model"]["tasks"][0]["title"],"First SQLite edit")
        self.assertEqual(observe(self.db)["result"],r)
        self.assertEqual(read_bytes(self.source),raw);self.assertEqual(read_bytes(self.backup),raw)
        self.assertEqual(observe(self.h.online)["result"]["state"]["model"]["tasks"][0]["title"],"Last JSON edit")
        self.assertEqual(r["state"]["origins"],[{"taskId":"t1","noteId":"n1","title":"Imported","occurrence":1}])
        with self.assertRaisesRegex(Error,"JSON_ADMISSION_CLOSED"):
            self.h.json_save("legacy-stage-three",digest(raw),self.original)
    def test_owner_contention_and_restart(self):
        review=self.ready()
        fixture=Path(__file__).parent.resolve()/"fixtures"
        code="""import sys
sys.path.insert(0,sys.argv[1])
from pathlib import Path
from TaskHierarchyHandoffR3n2 import Handoff
from TaskSqliteWriterAuthorityFixture import AdmissionError
try:Handoff(Path(sys.argv[2]),"owner-other")
except AdmissionError as e:
    print(str(e))
else:sys.exit(2)
"""
        p=subprocess.run([sys.executable,"-B","-I","-c",code,str(fixture),str(self.root)],
                         capture_output=True,text=True,timeout=5)
        self.assertEqual(p.returncode,0,p.stderr);self.assertIn("OTHER_PROCESS_OWNS_HANDOFF",p.stdout)
        self.h.close()
        fresh=Handoff(self.root,"owner-restart");self.addCleanup(fresh.close)
        self.assertEqual(fresh.state()["phase"],"RECOVERY_REVIEW")
        self.assertFalse(fresh.state()["jsonReady"]);self.assertFalse(fresh.state()["sqliteReady"])
        with self.assertRaisesRegex(Error,"EXACT_TEST_REVIEW_REQUIRED"):fresh.activate(review,True)
    def test_changed_source_before_activation(self):
        self.h.freeze();review=self.h.prepare()
        self.source.write_bytes(self.original+b"\n") # Uncooperative writer, deliberately outside gate.
        with self.assertRaisesRegex(Error,"FROZEN_SOURCE_CHANGED"):self.h.activate(review,True)
        self.assertEqual(self.h.state()["phase"],"RECOVERY_REVIEW")
        self.assertFalse(self.h.state()["sqliteReady"]);self.assertFalse(self.h.state()["jsonReady"])
        self.assertFalse(self.h.activation.exists())
    def test_external_change_after_activation(self):
        review=self.ready()
        self.source.write_bytes(self.original+b"\n")
        before=observe(self.db)
        with self.assertRaisesRegex(Error,"FROZEN_SOURCE_CHANGED"):
            self.h.submit("HUB","addTask",0,review["identity"]["digest"],{"title":"Must refuse"})
        self.assertEqual(observe(self.db),before)
        self.assertFalse(self.h.state()["jsonReady"]);self.assertFalse(self.h.state()["sqliteReady"])
if __name__=="__main__":unittest.main(verbosity=2)
