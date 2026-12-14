"""Explicit, lossless hierarchy transfer between named local projects."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskProjectLifecycleR3l5 import mutate_project
from TaskProjectDirectHostR3i import DirectHost
from test_task_shared_projection_r3l1 import local_state,project,store

class Transfer(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.initial=store.initialize(self.file,local_state())
        self.a=SharedAdmission(self.file)
        self.send("createProject",{"name":"Destination"})

    def send(self,method,args):
        old=store.read(self.file)
        new=self.a.submit("PROJECTS",method,old["state"]["revision"],old["digest"],args)
        self.assertEqual(new,store.read(self.file))
        self.assertEqual(new["state"]["revision"],old["state"]["revision"]+1)
        return new

    def test_folder_subtree_transfer(self):
        old=store.read(self.file)
        r=self.send("transferSubtree",{"id":"b1","projectId":"p3"})
        s=r["state"];nodes=store.validate(s)
        for ident in ("b1","t1","t2","t3"):
            self.assertEqual(nodes[ident][0],"p3")
        self.assertEqual(nodes["b2"][0],"p1")
        places={p["id"]:p for p in s["placements"]}
        self.assertEqual(places["b2"]["position"],0)
        self.assertEqual(places["t1"]["parentId"],"b1")
        self.assertEqual(places["t2"]["parentId"],"b1")
        self.assertEqual(places["t3"]["parentId"],"t2")
        self.assertEqual(s["origins"],old["state"]["origins"])
        self.assertEqual(project(r)["hub"]["total"],3)
        self.assertEqual(project(r)["projects"]["projects"][1]["total"],3)
        self.assertEqual({n["id"] for n in DirectHost(self.file,"p3").snapshot()["state"]["nodes"]},
                         {"b1","t1","t2","t3"})

    def test_nested_transfer_compacts_source(self):
        r=self.send("transferSubtree",{"id":"t1","projectId":"p3"})
        p={x["id"]:x for x in r["state"]["placements"]}
        self.assertEqual((p["t1"]["parentId"],p["t1"]["position"]),(None,0))
        self.assertEqual((p["t2"]["parentId"],p["t2"]["position"]),("b1",0))
        self.assertEqual(r["state"]["origins"],self.initial["state"]["origins"])

    def test_delete_with_explicit_destination(self):
        self.send("transferSubtree",{"id":"b2","projectId":"p3"})
        before=store.read(self.file)
        r=self.send("deleteProjectToProject",{"id":"p1","projectId":"p3","confirmed":True})
        s=r["state"]
        self.assertEqual([p["id"] for p in s["model"]["projects"]],["p3"])
        self.assertEqual({v[0] for v in store.validate(s).values()},{"p3"})
        p={x["id"]:x for x in s["placements"]}
        self.assertEqual((p["b2"]["position"],p["b1"]["position"]),(0,1))
        self.assertEqual(p["t3"]["parentId"],"t2")
        self.assertEqual(s["origins"],before["state"]["origins"])
        self.assertEqual(project(r)["hub"]["total"],3)

    def test_refusal_and_rollback(self):
        old=store.read(self.file)
        for method,args,reason in [
            ("transferSubtree",{"id":"t3","projectId":"p3"},"LAST_CHILD_REVIEW"),
            ("transferSubtree",{"id":"b1","projectId":None},"UNKNOWN_PROJECT"),
            ("transferSubtree",{"id":"b1","projectId":"p1"},"NO_CHANGE"),
            ("deleteProjectToProject",{"id":"p1","projectId":"p3","confirmed":False},"CONFIRM_REQUIRED")]:
            with self.assertRaisesRegex(store.Error,reason):
                self.a.submit("PROJECTS",method,2,old["digest"],args)
            self.assertEqual(store.read(self.file),old)
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.a.submit("PROJECTS","transferSubtree",1,self.initial["digest"],{"id":"b1","projectId":"p3"})
        for phase in ("after_assignments","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                mutate_project(self.file,2,old["digest"],"deleteProjectToProject",
                               {"id":"p1","projectId":"p3","confirmed":True},1800000000100,phase)
            self.assertEqual(store.read(self.file),old)

if __name__=="__main__":unittest.main(verbosity=2)
