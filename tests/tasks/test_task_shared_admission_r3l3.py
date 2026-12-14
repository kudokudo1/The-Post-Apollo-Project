"""R3l.3 synthetic shared admission and stale-client regression."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from test_task_shared_projection_r3l1 import local_state,project,store

class SharedAdmissionTests(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.initial=store.initialize(self.file,local_state())
        self.a=SharedAdmission(self.file)

    def submit(self,surface,method,args):
        current=store.read(self.file)
        result=self.a.submit(surface,method,current["state"]["revision"],current["digest"],args)
        self.assertEqual(result,store.read(self.file))
        self.assertEqual(result["state"]["revision"],current["state"]["revision"]+1)
        return result

    def test_hub_and_planner_share_one_revision(self):
        self.submit("PLANNER","addTask",{"title":"Scheduled draft"})
        self.submit("HUB","renameTask",{"id":"t5","title":"Shared draft"})
        r=self.submit("HUB","setTaskDone",{"id":"t5","done":True})
        view=project(r)
        self.assertEqual(view["revision"],4)
        self.assertEqual(view["hub"]["total"],4)
        self.assertEqual(view["hub"]["remaining"],3)
        self.assertEqual(next(t for t in view["hub"]["items"] if t["id"]=="t5")["title"],"Shared draft")
        r=self.submit("HUB","removeTask",{"id":"t5","confirmed":True})
        self.assertEqual(project(r)["hub"]["total"],3)
        self.assertEqual(r["state"]["origins"],self.initial["state"]["origins"])

    def test_project_write_invalidates_old_hub_request(self):
        r=self.a.project_edit("p1",1,self.initial["digest"],{"action":"rename","id":"t1","title":"Fresh"})
        before=store.read(self.file)
        self.assertEqual(r["revision"],2)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.a.submit("HUB","renameTask",1,self.initial["digest"],{"id":"t1","title":"Stale"})
        self.assertEqual(store.read(self.file),before)
        after=self.submit("HUB","setTaskDone",{"id":"t1","done":True})
        self.assertEqual(project(after)["today"]["completedDueToday"],1)
        self.assertEqual(after["state"]["origins"],self.initial["state"]["origins"])

    def test_refusal_leaves_authority_unchanged(self):
        for surface,method,args in [
            ("TODAY","addTask",{"title":"No"}),
            ("PLANNER","updateTaskDetails",{"id":"t1","priority":"high","description":"","dueDate":None}),
            ("HUB","addTask",{"title":"No","unexpected":True}),
            ("HUB","removeTask",{"id":"t1","confirmed":False}),
            ("HUB","setTaskDone",{"id":"t2","done":True}),
            ("HUB","removeTask",{"id":"t2","confirmed":True})]:
            with self.assertRaises(store.Error):
                self.a.submit(surface,method,1,self.initial["digest"],args)
            self.assertEqual(store.read(self.file),self.initial)

    def test_project_undo_refuses_cross_scope_history(self):
        r=self.submit("HUB","addTask",{"title":"Outside project"})
        with self.assertRaisesRegex(store.Error,"HISTORY_SCOPE"):
            self.a.project_edit("p1",2,r["digest"],{"action":"undo"})
        self.assertEqual(store.read(self.file),r)

if __name__=="__main__":unittest.main(verbosity=2)
