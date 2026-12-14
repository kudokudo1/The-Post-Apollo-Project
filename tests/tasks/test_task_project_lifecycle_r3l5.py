"""Project catalog, safe flat assignment/deletion, hierarchy refusal and rollback."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskProjectLifecycleR3l5 import mutate_project
from test_task_shared_projection_r3l1 import local_state,project,store

class Lifecycle(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.old=store.initialize(self.file,local_state())
        self.a=SharedAdmission(self.file)

    def send(self,method,args,surface="PROJECTS"):
        old=store.read(self.file)
        new=self.a.submit(surface,method,old["state"]["revision"],old["digest"],args)
        self.assertEqual(new,store.read(self.file))
        self.assertEqual(new["state"]["revision"],old["state"]["revision"]+1)
        return new

    def test_create_rename_assign_delete(self):
        r=self.send("createProject",{"name":" Fresh "})
        self.assertEqual(project(r)["projects"]["projects"][1]["name"],"Fresh")
        r=self.send("renameProject",{"id":"p3","name":"Renamed"})
        self.assertEqual(project(r)["projects"]["projects"][1]["name"],"Renamed")
        self.send("addTask",{"title":"Loose"},"HUB")
        self.send("updateTaskDetails",{"id":"t5","priority":"high","description":"Keep","dueDate":"2026-12-12"},"DETAILS")
        r=self.send("assignTaskProject",{"taskId":"t5","projectId":"p3"})
        task=next(t for t in r["state"]["model"]["tasks"] if t["id"]=="t5")
        self.assertEqual(task["projectId"],"p3")
        self.assertEqual(project(r)["projects"]["projects"][1]["total"],1)
        r=self.send("deleteProject",{"id":"p3","confirmed":True})
        saved=next(t for t in r["state"]["model"]["tasks"] if t["id"]=="t5")
        self.assertEqual(saved,{**task,"projectId":None,"updatedAtMs":saved["updatedAtMs"]})
        self.assertEqual(r["state"]["origins"],self.old["state"]["origins"])
        self.assertEqual(project(r)["hub"]["total"],4)
        r=self.send("createProject",{"name":"Again"})
        self.assertEqual(r["state"]["model"]["projects"][-1]["id"],"p4")

    def test_hierarchy_and_confirmation_refusal(self):
        for method,args,reason in [
            ("deleteProject",{"id":"p1","confirmed":False},"CONFIRM_REQUIRED"),
            ("deleteProject",{"id":"p1","confirmed":True},"HIERARCHY_DELETE_REVIEW"),
            ("assignTaskProject",{"taskId":"t1","projectId":None},"HIERARCHY_TRANSFER_REVIEW"),
            ("assignTaskProject",{"taskId":"t2","projectId":None},"HIERARCHY_TRANSFER_REVIEW"),
            ("createProject",{"name":"LOCAL"},"DUPLICATE_PROJECT_NAME")]:
            with self.assertRaisesRegex(store.Error,reason):
                self.a.submit("PROJECTS",method,1,self.old["digest"],args)
            self.assertEqual(store.read(self.file),self.old)

    def test_stale_and_fault(self):
        r=self.send("createProject",{"name":"New"})
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.a.submit("PROJECTS","renameProject",1,self.old["digest"],{"id":"p3","name":"Old"})
        for phase in ("after_projects","after_assignments","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                mutate_project(self.file,2,r["digest"],"deleteProject",{"id":"p3","confirmed":True},1800000000010,phase)
            self.assertEqual(store.read(self.file),r)

    def test_cross_project_root_and_provenance(self):
        r=self.a.project_edit("p1",1,self.old["digest"],{"action":"move","id":"t1","target":None,"zone":"inside"})
        self.assertEqual(r["revision"],2)
        self.send("createProject",{"name":"Destination"})
        r=self.send("assignTaskProject",{"taskId":"t1","projectId":"p3"})
        self.assertEqual(r["state"]["origins"],self.old["state"]["origins"])
        self.assertEqual(next(p for p in r["state"]["placements"] if p["id"]=="t1")["parentId"],None)
        r=self.send("deleteProject",{"id":"p3","confirmed":True})
        self.assertEqual(r["state"]["origins"],self.old["state"]["origins"])
        self.assertEqual(next(t for t in r["state"]["model"]["tasks"] if t["id"]=="t1")["projectId"],None)

if __name__=="__main__":unittest.main(verbosity=2)
