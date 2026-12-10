"""Actual disposable SQLite task lifecycle and failure boundaries."""
import sys
from pathlib import Path
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
import TaskHierarchySqliteR3c2 as store
from TaskLifecycleSqliteR3c2c import mutate
from test_task_hierarchy_sqlite_r3c2 import baseline,NOW

class Lifecycle(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.file=Path(self.tmp.name)/"hierarchy-r3c2.db"
        self.old=store.initialize(self.file,baseline())
    def apply(self,q,stop=None):
        s=store.read(self.file)
        return mutate(self.file,s["state"]["revision"],s["digest"],q,stop)
    def create(self,parent="b1",position=0,confirmed=False):
        return {"action":"create","projectId":"p1","parentId":parent,"position":position,
                "title":"New task","nowMs":NOW+1,"confirmFirstChild":confirmed}
    def test_create_record_and_placement(self):
        r=self.apply(self.create())
        self.assertEqual(r["state"]["model"]["nextId"],6)
        self.assertEqual(r["state"]["model"]["tasks"][-1]["id"],"t5")
        self.assertEqual(next(p for p in r["state"]["placements"] if p["id"]=="t5")["parentId"],"b1")
        self.assertEqual(r["state"]["model"]["operations"],self.old["state"]["model"]["operations"])
        self.assertEqual(r["state"]["model"]["revision"],2)
        self.assertEqual(store.read(self.file),r)
    def test_first_child_confirmation(self):
        q=self.create("t1",0,False)
        with self.assertRaisesRegex(store.Error,"GROUP_CONVERSION_REVIEW"):self.apply(q)
        q["confirmFirstChild"]=True
        r=self.apply(q)
        self.assertEqual(r["state"]["model"]["tasks"][0],self.old["state"]["model"]["tasks"][0])
        self.assertEqual(next(p for p in r["state"]["placements"] if p["id"]=="t5")["parentId"],"t1")
    def test_complete_leaf_not_group(self):
        with self.assertRaisesRegex(store.Error,"DERIVED_GROUP_COMPLETION"):
            self.apply({"action":"complete","id":"t2","done":True,"nowMs":NOW+1})
        r=self.apply({"action":"complete","id":"t3","done":True,"nowMs":NOW+1})
        self.assertTrue(next(t for t in r["state"]["model"]["tasks"] if t["id"]=="t3")["done"])
        self.assertFalse(next(t for t in r["state"]["model"]["tasks"] if t["id"]=="t2")["done"])
        self.assertEqual(r["state"]["placements"],self.old["state"]["placements"])
    def test_delete_leaf_and_provenance_together(self):
        r=self.apply({"action":"delete","id":"t1","confirmed":True,"nowMs":NOW+1})
        self.assertNotIn("t1",[t["id"] for t in r["state"]["model"]["tasks"]])
        self.assertNotIn("t1",[p["id"] for p in r["state"]["placements"]])
        self.assertEqual(r["state"]["origins"],[])
        self.assertEqual(r["state"]["model"]["nextId"],5)
        self.assertEqual(r["state"]["model"]["operations"],self.old["state"]["model"]["operations"])
    def test_detach_last_child_preserves_child(self):
        r=self.apply({"action":"detachLastSubtask","id":"t3","confirmed":True,"parentDone":True,"nowMs":NOW+1})
        p={x["id"]:x for x in r["state"]["placements"]}
        self.assertEqual((p["t3"]["parentId"],p["t3"]["position"]),("b1",2))
        self.assertTrue(r["state"]["model"]["tasks"][1]["done"])
        self.assertEqual(r["state"]["model"]["tasks"][2],self.old["state"]["model"]["tasks"][2])
    def test_refusals(self):
        cases=[({"action":"delete","id":"t1","confirmed":False,"nowMs":NOW+1},"CONFIRM_REQUIRED"),
               ({"action":"delete","id":"t2","confirmed":True,"nowMs":NOW+1},"CHILDREN_PRESENT"),
               ({"action":"delete","id":"t3","confirmed":True,"nowMs":NOW+1},"LAST_CHILD_REVIEW"),
               ({"action":"complete","id":"t4","done":True,"nowMs":NOW+1},"REMOTE_PROJECT_REVIEW"),
               ({"action":"complete","id":"t1","done":True,"nowMs":NOW-1},"STALE_EDIT_TIME")]
        for q,reason in cases:
            with self.assertRaisesRegex(store.Error,reason):self.apply(q)
            self.assertEqual(store.read(self.file),self.old)
    def test_fault_and_reconcile(self):
        q=self.create()
        for phase in ("after_tasks","after_placements","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):self.apply(q,phase)
            self.assertEqual(store.read(self.file),self.old)
        with self.assertRaises(store.m10l.InterruptedCommit):self.apply(q,"after_commit")
        new=store.read(self.file)
        self.assertEqual(new["state"]["model"]["nextId"],6)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            mutate(self.file,0,self.old["digest"],q)
        self.assertEqual(store.read(self.file),new)

if __name__=="__main__":
    unittest.main(verbosity=2)
