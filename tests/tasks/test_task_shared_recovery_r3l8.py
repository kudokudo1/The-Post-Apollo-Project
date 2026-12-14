"""Explicit global recovery across the shared local authority."""
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskSharedRecoveryR3l8 import recover_shared
from test_task_shared_projection_r3l1 import local_state,project,store
from test_task_notes_import_r3l6 import batch

class Recovery(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-")
        self.addCleanup(tmp.cleanup)
        root=Path(tmp.name)
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        self.file=root/"hierarchy-r3c2.db"
        self.initial=store.initialize(self.file,local_state())
        self.a=SharedAdmission(self.file)
    def send(self,surface,method,args):
        old=store.read(self.file)
        return self.a.submit(surface,method,old["state"]["revision"],old["digest"],args)
    def review(self,method):
        old=store.read(self.file)
        p=self.a.recovery_preview(old["state"]["revision"],old["digest"],method)
        self.assertFalse(p["writeReady"])
        self.assertEqual(store.read(self.file),old)
        return p
    def restore(self,method):
        p=self.review(method)
        result=self.send("RECOVERY",method,{"confirmed":True,"targetDigest":p["targetDigest"]})
        self.assertEqual(result,store.read(self.file))
        self.assertEqual(result["state"]["revision"],p["revision"]+1)
        return result
    def test_notes_admission_and_global_undo_redo(self):
        b=batch([("Shared",False,1),("Shared",True,2)])
        reply=self.send("NOTES","importNoteTasks",{"batch":b})
        self.assertEqual((reply["added"],reply["skipped"]),(2,0))
        imported=reply["result"]
        self.assertEqual(project(imported)["hub"]["total"],5)
        with self.assertRaisesRegex(store.Error,"ALREADY_IMPORTED"):
            self.send("NOTES","importNoteTasks",{"batch":b})
        with self.assertRaisesRegex(store.Error,"HISTORY_SCOPE"):
            self.a.project_edit("p1",2,imported["digest"],{"action":"undo"})
        undone=self.restore("undoShared")
        self.assertEqual(undone["state"]["origins"],self.initial["state"]["origins"])
        self.assertEqual(project(undone)["hub"]["total"],3)
        self.assertEqual(undone["state"]["model"]["nextId"],imported["state"]["model"]["nextId"])
        redone=self.restore("redoShared")
        self.assertEqual(redone["state"]["origins"],imported["state"]["origins"])
        self.assertEqual(redone["state"]["model"]["tasks"],imported["state"]["model"]["tasks"])
    def test_cross_project_delete_recovery(self):
        self.send("PROJECTS","createProject",{"name":"Destination"})
        before=store.read(self.file)
        deleted=self.send("PROJECTS","deleteProjectToProject",{"id":"p1","projectId":"p3","confirmed":True})
        self.assertEqual([p["id"] for p in deleted["state"]["model"]["projects"]],["p3"])
        restored=self.restore("undoShared")
        for key in ("buckets","origins","placements"):
            self.assertEqual(restored["state"][key],before["state"][key])
        self.assertEqual(restored["state"]["model"]["projects"],before["state"]["model"]["projects"])
        self.assertEqual(restored["state"]["model"]["tasks"],before["state"]["model"]["tasks"])
        redone=self.restore("redoShared")
        self.assertEqual(redone["state"]["placements"],deleted["state"]["placements"])
        self.assertEqual(redone["state"]["model"]["projects"],deleted["state"]["model"]["projects"])
    def test_confirmation_stale_and_fault(self):
        old=self.send("HUB","addTask",{"title":"New"})
        p=self.review("undoShared")
        for args,reason in [({"confirmed":False,"targetDigest":p["targetDigest"]},"CONFIRM_REQUIRED"),
                            ({"confirmed":True,"targetDigest":"wrong"},"RECOVERY_TARGET_CHANGED")]:
            with self.assertRaisesRegex(store.Error,reason):
                self.send("RECOVERY","undoShared",args)
            self.assertEqual(store.read(self.file),old)
        for phase in ("after_clear","before_commit"):
            with self.assertRaises(store.m10l.InterruptedCommit):
                recover_shared(self.file,p["revision"],p["digest"],"undoShared",p["targetDigest"],True,phase)
            self.assertEqual(store.read(self.file),old)
        self.send("HUB","addTask",{"title":"Another"})
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.a.submit("RECOVERY","undoShared",p["revision"],p["digest"],{"confirmed":True,"targetDigest":p["targetDigest"]})
    def test_new_write_invalidates_redo(self):
        self.send("HUB","addTask",{"title":"Old branch"})
        undone=self.restore("undoShared")
        fresh=self.send("HUB","addTask",{"title":"New branch"})
        self.assertGreater(fresh["state"]["model"]["nextId"],undone["state"]["model"]["nextId"])
        with self.assertRaisesRegex(store.Error,"HISTORY_EMPTY"):
            self.review("redoShared")
        self.assertEqual(store.read(self.file),fresh)
if __name__=="__main__":unittest.main(verbosity=2)
