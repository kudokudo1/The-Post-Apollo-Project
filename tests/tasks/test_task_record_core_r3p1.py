"""Production-facing module placement, unchanged explicit fixture authority."""
import importlib
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
FIXTURES=ROOT/"tests/tasks/fixtures"
PROJECTS=ROOT/"services/projects"
sys.path.insert(0,str(FIXTURES))
from test_task_shared_projection_r3l1 import local_state

NAMES=("TaskHierarchySqliteR3c2","TaskHierarchyTransactionsR3c2b",
       "TaskLifecycleSqliteR3c2c","TaskHierarchyHistoryR3i4","TaskProjectLifecycleR3l5")

class RecordCore(unittest.TestCase):
    def test_canonical_module_identity(self):
        for name in NAMES:
            fixture=importlib.import_module(name)
            canonical=importlib.import_module("task_records."+name)
            self.assertIs(fixture,canonical,name)
            self.assertEqual(Path(canonical.__file__).resolve().parent,PROJECTS/"task_records")
        from task_records import TaskHierarchySqliteR3c2 as store
        from task_records import TaskLifecycleSqliteR3c2c as lifecycle
        from task_records import TaskHierarchyHistoryR3i4 as history
        self.assertIs(store.m10l,lifecycle.m10l)
        self.assertIs(store.m10l,history.m10l)
    def test_legacy_direct_file_loader_forwards_to_canonical(self):
        # Earlier R3c.2 tests retain the object returned by module_from_spec.
        # Reassigning sys.modules alone cannot update that reference.
        for name in NAMES:
            canonical=importlib.import_module("task_records."+name)
            alias="_r3p1_direct_"+name
            spec=importlib.util.spec_from_file_location(alias,FIXTURES/(name+".py"))
            module=importlib.util.module_from_spec(spec)
            spec.loader.exec_module(module)
            self.assertNotIn(alias,sys.modules)
            for attr in ("read","mutate","recover","initialize","m10l","Error"):
                if hasattr(canonical,attr):
                    self.assertIs(getattr(module,attr),getattr(canonical,attr),(name,attr))
    def test_import_without_test_tree_or_default_data(self):
        code="""import importlib,sys
from pathlib import Path
sys.path.insert(0,sys.argv[1])
for name in sys.argv[2:]:
    module=importlib.import_module("task_records."+name)
    assert Path(module.__file__).parent==Path(sys.argv[1])/"task_records"
assert not any("tests/tasks" in p for p in sys.path)
assert not any("tests/tasks" in str(getattr(m,"__file__","")) for m in list(sys.modules.values()))
"""
        with tempfile.TemporaryDirectory() as tmp:
            p=subprocess.run([sys.executable,"-B","-I","-c",code,str(PROJECTS),*NAMES],
                             cwd=tmp,capture_output=True,text=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(list(Path(tmp).iterdir()),[])
    def test_same_transaction_and_history_through_service_import(self):
        from task_records import TaskHierarchySqliteR3c2 as store
        from task_records import TaskLifecycleSqliteR3c2c as lifecycle
        from task_records import TaskHierarchyHistoryR3i4 as history
        with tempfile.TemporaryDirectory() as tmp:
            file=Path(tmp)/"hierarchy-r3c2.db"
            first=store.initialize(file,local_state())
            r=lifecycle.mutate(file,first["state"]["revision"],first["digest"],
               {"action":"renameTask","id":"t1","title":"Service core transaction","nowMs":1800000000100},record_history=True)
            self.assertEqual(store.read(file),r)
            self.assertEqual(r["state"]["revision"],2)
            self.assertEqual(history.available(file),{"undo":1,"redo":0})
            self.assertEqual(r["state"]["origins"],first["state"]["origins"])
            with self.assertRaisesRegex(store.Error,"EXPLICIT_TEST_PATH_REQUIRED"):
                store.initialize(Path(tmp)/"apollo-tasks.db",local_state())
            self.assertFalse((Path(tmp)/"apollo-tasks.db").exists())
if __name__=="__main__":unittest.main(verbosity=2)
