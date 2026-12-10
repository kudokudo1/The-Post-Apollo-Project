"""R3c.2: disposable database round-trip and fault boundaries."""
import copy
import importlib.util
from pathlib import Path
import sqlite3
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("r3c2", Path(__file__).parent / "fixtures/TaskHierarchySqliteR3c2.py")
store = importlib.util.module_from_spec(spec)
spec.loader.exec_module(store)
NOW = 1800000000000

def baseline():
    projects = [
        {"id":"p1","name":"Local","createdAtMs":NOW,"updatedAtMs":NOW,"family":"normal","remote":None,
         "fields":[{"id":"f1","label":"Estimate","kind":"number","scope":"local"}]},
        {"id":"p2","name":"Remote","createdAtMs":NOW,"updatedAtMs":NOW,"family":"git",
         "remote":{"provider":"github","owner":"synthetic","projectNodeId":"P1","projectNumber":1},"fields":[]}]
    def task(i, project, values, remote=None):
        return {"id":"t"+str(i),"title":"Task "+str(i),"done":False,"createdAtMs":NOW,"updatedAtMs":NOW,
                "priority":"none","description":"Original","dueDate":None,"projectId":project,"remote":remote,"values":values}
    model={"version":2,"revision":1,"nextId":5,"nextProjectId":3,"nextOperationId":2,
           "projects":projects,"tasks":[task(1,"p1",{"f1":3}),task(2,"p1",{}),task(3,"p1",{}),
             task(4,"p2",{},{"projectItemNodeId":"I1","contentKind":"DRAFT_ISSUE","contentNodeId":None})],
           "operations":[{"id":"op1","taskId":"t4","projectId":"p2","field":"title","before":"Old","after":"Task 4",
                          "createdRevision":1,"state":"PENDING","ackToken":None}]}
    return {"model":model,"revision":1,"nextBucketId":3,
            "buckets":[{"id":"b1","projectId":"p1","title":"Work"},{"id":"b2","projectId":"p1","title":"Empty"}],
            "origins":[{"taskId":"t1","noteId":"n1","title":"Imported","occurrence":1}],
            "placements":[{"id":"b1","parentId":None,"position":0},{"id":"b2","parentId":None,"position":1},
                          {"id":"t1","parentId":"b1","position":0},{"id":"t2","parentId":"b1","position":1},
                          {"id":"t3","parentId":"t2","position":0},{"id":"t4","parentId":None,"position":0}]}

class HierarchySqlite(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.file=Path(self.tmp.name)/"hierarchy-r3c2.db"
    def init(self, s=None):
        return store.initialize(self.file,baseline() if s is None else s)
    def test_roundtrip(self):
        s=baseline()
        self.assertEqual(self.init(s)["state"],s)
        self.assertEqual(store.read(self.file)["state"],s)
        self.assertFalse(store.read(self.file)["writeReady"])
        with sqlite3.connect(self.file) as con:
            self.assertEqual(con.execute("PRAGMA user_version").fetchone()[0],3)
            self.assertEqual(con.execute("SELECT count(*) FROM origins").fetchone()[0],1)
    def test_reorder_preserves_records_and_descendants(self):
        old=self.init()
        new=store.reorder(self.file,1,old["digest"],"t2",0)
        self.assertEqual(new["state"]["revision"],2)
        self.assertEqual(new["state"]["model"],{**old["state"]["model"],"revision":2})
        self.assertEqual(new["state"]["origins"],old["state"]["origins"])
        p={x["id"]:x for x in new["state"]["placements"]}
        self.assertEqual((p["t2"]["position"],p["t1"]["position"],p["t3"]["parentId"]),(0,1,"t2"))
        self.assertEqual(store.read(self.file),new)
    def test_stale_or_invalid_requests(self):
        old=self.init()
        for rev,digest,ident,pos,reason in [(0,old["digest"],"t2",0,"STALE_BASELINE"),
            (1,"0"*64,"t2",0,"STALE_BASELINE"),(1,old["digest"],"t4",0,"REMOTE_PROJECT_REVIEW"),
            (1,old["digest"],"t2",99,"INVALID_POSITION"),(1,old["digest"],"t2",1,"NO_CHANGE")]:
            with self.assertRaisesRegex(store.Error,reason):
                store.reorder(self.file,rev,digest,ident,pos)
        self.assertEqual(store.read(self.file),old)
    def test_precommit_fault_rolls_back(self):
        old=self.init()
        for phase in ("after_placements","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                store.reorder(self.file,1,old["digest"],"t2",0,phase)
            self.assertEqual(store.read(self.file),old)
    def test_postcommit_fault_requires_fresh_read(self):
        old=self.init()
        with self.assertRaises(store.m10l.InterruptedCommit):
            store.reorder(self.file,1,old["digest"],"t2",0,"after_commit")
        new=store.read(self.file)
        self.assertEqual(new["state"]["revision"],2)
        self.assertEqual(new["state"]["model"],{**old["state"]["model"],"revision":2})
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            store.reorder(self.file,1,old["digest"],"t2",0)
    def test_invalid_hierarchy_rejected_before_file_creation(self):
        for change in ("cycle","missing","order","origin"):
            s=baseline()
            if change=="cycle": s["placements"][0]["parentId"]="b1"
            if change=="missing": s["placements"].pop()
            if change=="order": s["placements"][3]["position"]=0
            if change=="origin": s["origins"][0]["taskId"]="t99"
            with self.assertRaises(store.Error): self.init(s)
            self.assertFalse(self.file.exists())
    def test_corruption_refused(self):
        self.init()
        with sqlite3.connect(self.file) as con:
            con.execute("UPDATE origins SET title='Changed'")
        with self.assertRaisesRegex(store.Error,"HIERARCHY_DIGEST_MISMATCH"):
            store.read(self.file)
    def test_existing_file_and_missing_read(self):
        with self.assertRaisesRegex(store.Error,"DATABASE_ABSENT"): store.read(self.file)
        self.assertFalse(self.file.exists())
        old=self.init()
        with self.assertRaises(FileExistsError): self.init()
        self.assertEqual(store.read(self.file),old)
    def test_blocked_operation_prevents_reorder(self):
        s=baseline();s["model"]["operations"][0]["state"]="UNCERTAIN"
        old=self.init(s)
        with self.assertRaisesRegex(store.Error,"RECOVERY_REVIEW"):
            store.reorder(self.file,1,old["digest"],"t2",0)
        self.assertEqual(store.read(self.file),old)

if __name__=="__main__":
    unittest.main(verbosity=2)
