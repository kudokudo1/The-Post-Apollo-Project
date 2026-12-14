"""Shared task details and due dates on the existing disposable hierarchy authority."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskLifecycleSqliteR3c2c import mutate
from test_task_shared_projection_r3l1 import local_state,project,store

class Details(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.old=store.initialize(self.file,local_state())
        self.a=SharedAdmission(self.file)

    def edit(self,surface,baseline,**changes):
        args={"id":"t1","priority":"high","description":"New details","dueDate":"2026-12-13"}
        args.update(changes)
        return self.a.submit(surface,"updateTaskDetails",baseline["state"]["revision"],baseline["digest"],args)

    def test_schedule_reschedule_clear(self):
        first=self.edit("DETAILS",self.old)
        self.assertEqual(first["state"]["revision"],2)
        view=project(first)
        row=next(x for x in view["hub"]["items"] if x["id"]=="t1")
        self.assertEqual((row["priority"],row["description"],row["dueDate"]),("high","New details","2026-12-13"))
        self.assertEqual(view["today"]["dueToday"],0)
        self.assertEqual(view["today"]["upcoming"],1)
        self.assertEqual(next(d for d in view["planner"]["days"] if d["date"]=="2026-12-13")["total"],1)
        second=self.edit("PLANNER",first,dueDate="2026-12-12")
        self.assertEqual(project(second)["today"]["dueToday"],1)
        self.assertEqual(project(second)["planner"]["agenda"][0]["priority"],"high")
        third=self.edit("PLANNER",second,dueDate=None)
        self.assertEqual(project(third)["planner"]["scheduled"],0)
        self.assertEqual(store.read(self.file),third)
        self.assertEqual(third["state"]["placements"],self.old["state"]["placements"])
        self.assertEqual(third["state"]["origins"],self.old["state"]["origins"])

    def test_stale_invalid_and_no_change(self):
        first=self.edit("DETAILS",self.old)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.edit("PLANNER",self.old)
        for changes,reason in [({"priority":"extreme"},"INVALID_PRIORITY"),
                               ({"description":"x"*2001},"INVALID_DESCRIPTION"),
                               ({"dueDate":"2026-02-29"},"INVALID_DUEDATE"),
                               ({"dueDate":""},"INVALID_DUEDATE"),
                               ({},"NO_CHANGE")]:
            with self.assertRaisesRegex(store.Error,reason):
                self.edit("PLANNER",first,**changes)
            self.assertEqual(store.read(self.file),first)

    def test_precommit_rollback(self):
        q={"action":"updateDetails","id":"t1","priority":"urgent","description":"Draft",
           "dueDate":"2026-12-14","nowMs":1800000000010}
        for phase in ("after_tasks","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                mutate(self.file,1,self.old["digest"],q,phase,record_history=True)
            self.assertEqual(store.read(self.file),self.old)

    def test_existing_history_recovery(self):
        first=self.edit("DETAILS",self.old)
        reply=self.a.project_edit("p1",2,first["digest"],{"action":"undo"})
        restored=store.read(self.file)
        self.assertEqual(reply["revision"],3)
        self.assertEqual(restored["state"]["model"]["tasks"],self.old["state"]["model"]["tasks"])
        self.assertEqual(restored["state"]["origins"],self.old["state"]["origins"])
        self.assertEqual(project(restored)["today"]["dueToday"],1)

if __name__=="__main__":unittest.main(verbosity=2)
