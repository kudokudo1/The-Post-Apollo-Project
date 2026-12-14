"""Review changes include actual record identity, even with unchanged counts."""
import sys
from pathlib import Path
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from test_task_shared_projection_r3l1 import local_state,store

class Review(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-");self.addCleanup(tmp.cleanup)
        d=Path(tmp.name);(d/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=d/"hierarchy-r3c2.db"
        self.start=store.initialize(self.file,local_state());self.a=SharedAdmission(self.file)
    def send(self,surface,method,args):
        r=store.read(self.file);return self.a.submit(surface,method,r["state"]["revision"],r["digest"],args)
    def preview(self,method="undoShared"):
        r=store.read(self.file);p=self.a.recovery_preview(r["state"]["revision"],r["digest"],method)
        self.assertEqual(store.read(self.file),r);return p
    def test_same_count_rename(self):
        self.send("HUB","renameTask",{"id":"t1","title":"New"})
        p=self.preview();self.assertEqual(p["before"],p["after"])
        self.assertEqual([(x["kind"],x["id"],x["action"]) for x in p["changes"]],[("task","t1","change")])
        self.assertIn("title",p["changes"][0]["fields"])
    def test_cross_project_review(self):
        self.send("PROJECTS","createProject",{"name":"Destination"})
        self.send("PROJECTS","deleteProjectToProject",{"id":"p1","projectId":"p3","confirmed":True})
        p=self.preview();rows={(x["kind"],x["id"]):x for x in p["changes"]}
        self.assertEqual(rows["project","p1"]["action"],"add")
        self.assertIn("projectId",rows["folder","b1"]["fields"])
        self.assertIn("projectId",rows["task","t1"]["fields"])
        self.assertFalse(any(x["kind"]=="origin" for x in p["changes"]))
        self.assertEqual(p["before"]["tasks"],p["after"]["tasks"])
    def test_notes_removal_review(self):
        self.send("NOTES","importNoteTasks",{"batch":{"ok":True,"version":1,"noteId":"n2","revision":1,
                  "items":[{"title":"Imported","done":True,"occurrence":1}]}})
        p=self.preview()
        self.assertEqual({(x["kind"],x["id"],x["action"]) for x in p["changes"]},
                         {("task","t5","remove"),("origin","t5","remove"),("placement","t5","remove")})
if __name__=="__main__":unittest.main(verbosity=2)
