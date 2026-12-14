"""Verify single command/projection implementations and explicit clock/date."""
import importlib
import os
from pathlib import Path
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from test_task_shared_projection_r3l1 import local_state,store
from TaskHierarchySourceBackupR3c3 import write_new
from task_records.TaskSharedAdmissionR3l3 import SharedAdmission
from task_records.projection import project

class ServiceRoutes(unittest.TestCase):
    def test_single_module_identity(self):
        for name in ("TaskSharedAdmissionR3l3","TaskProjectDirectHostR3i",
                     "TaskNotesImportR3l6","TaskSharedRecoveryR3l8"):
            self.assertIs(importlib.import_module(name),importlib.import_module("task_records."+name))
    def test_commands_and_projection_outside_checkout(self):
        with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as tmp:
            root=Path(tmp)
            write_new(root/"R3L3_TEST_ONLY",b"R3L3_SYNTHETIC_ONLY\n")
            file=root/"hierarchy-r3c2.db"
            first=store.initialize(file,local_state())
            timestamp=1800000012345
            a=SharedAdmission(file,clock=lambda:timestamp)
            previous=Path.cwd()
            try:
                os.chdir(root)
                r=a.submit("HUB","addTask",1,first["digest"],{"title":"Explicit clock"})
                self.assertEqual(r["state"]["model"]["tasks"][-1]["createdAtMs"],timestamp)
                p=project(r,"2026-12-13")
                self.assertFalse(p["snapshot"]["writable"])
                self.assertEqual(p["today"]["overdue"],1)
                folder=a.project_edit("p1",2,r["digest"],{"action":"create","kind":"task","parent":None,"title":"Folder clock"})
                current=store.read(file)
                self.assertEqual(folder["revision"],3)
                self.assertEqual(current["state"]["model"]["tasks"][-1]["createdAtMs"],timestamp+1)
                imported=a.submit("NOTES","importNoteTasks",3,current["digest"],{"batch":{"ok":True,"version":1,
                     "noteId":"n2","revision":1,"items":[{"title":"Outside checkout","done":False,"occurrence":1}]}})
                self.assertEqual(imported["added"],1)
                self.assertEqual(imported["result"]["state"]["revision"],4)
                review=a.recovery_preview(4,imported["result"]["digest"],"undoShared")
                undone=a.submit("RECOVERY","undoShared",4,imported["result"]["digest"],
                    {"confirmed":True,"targetDigest":review["targetDigest"]})
                self.assertEqual(undone["state"]["revision"],5)
                self.assertEqual(undone["state"]["origins"],first["state"]["origins"])
                self.assertEqual(store.read(file),undone)
                with self.assertRaisesRegex(store.Error,"INVALID_CIVIL_DATE"):project(undone,"2026-02-30")
            finally:os.chdir(previous)
    def test_no_production_path(self):
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaisesRegex(store.Error,"FIXTURE_ONLY"):
                SharedAdmission(Path(tmp)/"apollo-tasks.db",clock=lambda:1)
if __name__=="__main__":unittest.main(verbosity=2)
