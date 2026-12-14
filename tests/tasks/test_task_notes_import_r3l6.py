"""Atomic Notes batch transfer, duplicate prevention and preservation."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskNotesImportR3l6 import import_notes
from TaskLifecycleSqliteR3c2c import mutate
from test_task_shared_projection_r3l1 import local_state,project,store

def batch(rows,note="n2"):
    return {"ok":True,"version":1,"noteId":note,"revision":1,
            "items":[{"title":t,"done":d,"occurrence":o} for t,d,o in rows]}

class NotesImport(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l6-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L6_TEST_ONLY").write_bytes(b"R3L6_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.old=store.initialize(self.file,local_state())
        self.batch=batch([("Repeat",False,1),("Repeat",True,2)])
    def send(self,b,base=None,phase=None):
        r=store.read(self.file) if base is None else base
        return import_notes(self.file,r["state"]["revision"],r["digest"],b,1800000000100,phase)
    def test_atomic_import_and_projections(self):
        reply=self.send(self.batch);r=reply["result"]
        self.assertEqual((reply["added"],reply["skipped"],r["state"]["revision"]),(2,0,2))
        self.assertEqual(r,store.read(self.file))
        self.assertEqual(r["state"]["model"]["tasks"][:3],self.old["state"]["model"]["tasks"])
        self.assertEqual(r["state"]["origins"][-2:],[{"taskId":"t5","noteId":"n2","title":"Repeat","occurrence":1},
                                                     {"taskId":"t6","noteId":"n2","title":"Repeat","occurrence":2}])
        self.assertEqual(project(r)["hub"]["total"],5)
        self.assertEqual(project(r)["hub"]["remaining"],4)
        self.assertEqual(project(r)["today"]["unscheduled"],3)
    def test_reimport_does_not_overwrite_edits(self):
        r=self.send(self.batch)["result"]
        r=mutate(self.file,2,r["digest"],{"action":"renameTask","id":"t5","title":"Edited",
                 "nowMs":1800000000200},record_history=True)
        with self.assertRaisesRegex(store.Error,"ALREADY_IMPORTED"):
            self.send(self.batch)
        self.assertEqual(store.read(self.file),r)
        reply=self.send(batch([("Repeat",True,1),("Repeat",False,2),("New",False,1)]))
        self.assertEqual((reply["added"],reply["skipped"]),(1,2))
        s=reply["result"]["state"]
        self.assertEqual(next(t for t in s["model"]["tasks"] if t["id"]=="t5")["title"],"Edited")
        self.assertTrue(next(t for t in s["model"]["tasks"] if t["id"]=="t6")["done"])
    def test_invalid_stale_and_existing_origin(self):
        for bad in [batch([("X",False,2)]),batch([("X",False,1),("",False,1)]),
                    batch([("X",False,1)],"bad")]:
            with self.assertRaisesRegex(store.Error,"INVALID_BATCH"):
                self.send(bad)
            self.assertEqual(store.read(self.file),self.old)
        with self.assertRaisesRegex(store.Error,"ALREADY_IMPORTED"):
            self.send(batch([("Imported",True,1)],"n1"))
        r=self.send(self.batch)["result"]
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.send(self.batch,self.old)
        self.assertEqual(store.read(self.file),r)
    def test_rollback_entire_batch(self):
        for phase in ("after_first_task","after_later_task","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                self.send(self.batch,phase=phase)
            self.assertEqual(store.read(self.file),self.old)
        reply=self.send(self.batch)
        self.assertEqual(reply["result"]["state"]["revision"],2)
if __name__=="__main__":unittest.main(verbosity=2)
