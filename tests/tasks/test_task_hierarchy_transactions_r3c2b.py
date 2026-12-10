"""Disposable SQLite lifecycle and subtree transaction regressions."""
import sys
from pathlib import Path
import unittest
import tempfile
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
import TaskHierarchySqliteR3c2 as store
from TaskHierarchyTransactionsR3c2b import mutate
from test_task_hierarchy_sqlite_r3c2 import baseline

class Transactions(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.file=Path(self.tmp.name)/"hierarchy-r3c2.db"
        self.old=store.initialize(self.file,baseline())
    def run_request(self,q,stop=None):
        current=store.read(self.file)
        return mutate(self.file,current["state"]["revision"],current["digest"],q,stop)
    def test_create_rename_delete(self):
        a=self.run_request({"action":"createBucket","projectId":"p1","parentId":"b1","position":1,"title":"New"})
        self.assertEqual(a["state"]["nextBucketId"],4)
        self.assertEqual(a["state"]["buckets"][-1]["id"],"b3")
        b=self.run_request({"action":"renameBucket","id":"b3","title":"Renamed"})
        self.assertEqual(b["state"]["buckets"][-1]["title"],"Renamed")
        c=self.run_request({"action":"deleteBucket","id":"b3","confirmed":True})
        self.assertEqual(c["state"]["buckets"],self.old["state"]["buckets"])
        self.assertEqual(c["state"]["placements"],self.old["state"]["placements"])
        self.assertEqual(c["state"]["nextBucketId"],4)
        self.assertEqual(c["state"]["model"],{**self.old["state"]["model"],"revision":4})
        self.assertEqual(store.read(self.file),c)
    def test_delete_middle_bucket_compacts_catalog(self):
        self.run_request({"action":"createBucket","projectId":"p1","parentId":None,"position":2,"title":"New"})
        a=self.run_request({"action":"deleteBucket","id":"b2","confirmed":True})
        self.assertEqual([b["id"] for b in a["state"]["buckets"]],["b1","b3"])
    def test_move_subtree(self):
        a=self.run_request({"action":"move","id":"t2","parentId":"b2","position":0})
        p={x["id"]:x for x in a["state"]["placements"]}
        self.assertEqual((p["t2"]["parentId"],p["t3"]["parentId"]),("b2","t2"))
        self.assertEqual(a["state"]["model"],{**self.old["state"]["model"],"revision":2})
        self.assertEqual(a["state"]["origins"],self.old["state"]["origins"])
        self.assertEqual(store.read(self.file),a)
    def test_refusals(self):
        cases=[
            ({"action":"deleteBucket","id":"b1","confirmed":True},"CHILDREN_PRESENT"),
            ({"action":"deleteBucket","id":"b2","confirmed":False},"CONFIRM_REQUIRED"),
            ({"action":"move","id":"t3","parentId":"b2","position":0},"LAST_CHILD_REVIEW"),
            ({"action":"move","id":"t1","parentId":"t3","position":0},"GROUP_CONVERSION_REVIEW"),
            ({"action":"move","id":"b1","parentId":"t2","position":0},"BUCKET_UNDER_TASK"),
            ({"action":"move","id":"t1","parentId":"t4","position":0},"INVALID_PARENT"),
            ({"action":"renameBucket","id":"b1","title":" "},"INVALID_TITLE"),
            ({"action":"createBucket","projectId":"p2","parentId":None,"position":0,"title":"Remote"},"REMOTE_PROJECT_REVIEW")]
        for q,reason in cases:
            with self.subTest(q=q),self.assertRaisesRegex(store.Error,reason):
                self.run_request(q)
            self.assertEqual(store.read(self.file),self.old)
    def test_cycle(self):
        self.run_request({"action":"move","id":"b2","parentId":"b1","position":0})
        before=store.read(self.file)
        with self.assertRaisesRegex(store.Error,"CYCLE_OR_DEPTH"):
            self.run_request({"action":"move","id":"b1","parentId":"b2","position":0})
        self.assertEqual(store.read(self.file),before)
    def test_fault_rollback(self):
        q={"action":"createBucket","projectId":"p1","parentId":"b1","position":0,"title":"New"}
        for phase in ("after_buckets","after_placements","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                self.run_request(q,phase)
            self.assertEqual(store.read(self.file),self.old)
    def test_after_commit_and_stale_retry(self):
        q={"action":"createBucket","projectId":"p1","parentId":"b1","position":0,"title":"New"}
        with self.assertRaises(store.m10l.InterruptedCommit):
            self.run_request(q,"after_commit")
        a=store.read(self.file)
        self.assertEqual(a["state"]["revision"],2)
        self.assertEqual(a["state"]["nextBucketId"],4)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            mutate(self.file,1,self.old["digest"],q)
        self.assertEqual(store.read(self.file),a)

if __name__=="__main__":
    unittest.main(verbosity=2)
