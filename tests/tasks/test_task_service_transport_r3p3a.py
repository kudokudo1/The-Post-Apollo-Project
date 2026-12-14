"""Service transport dependency and real packet/observation regression."""
import importlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from test_task_shared_projection_r3l1 import local_state,store
from task_records import transport,observation
from TaskHierarchyBackupR3n1 import observe
from TaskProjectProcessHostR3k import unique,snapshot

class ServiceTransport(unittest.TestCase):
    def test_shared_helpers(self):
        self.assertIs(observe,observation.observe)
        self.assertIs(unique,transport.unique)
        self.assertIs(snapshot,transport.snapshot)
        with self.assertRaisesRegex(store.Error,"DUPLICATE_KEY"):
            unique([("id",1),("id",2)])
    def test_service_packet_outside_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);file=root/"hierarchy-r3c2.db"
            old=store.initialize(file,local_state())
            previous=Path.cwd()
            try:
                os.chdir(root)
                before=observation.observe(file)
                packet=transport.packet(old,file,"2026-12-13")
                self.assertEqual(packet["revision"],old["state"]["revision"])
                self.assertEqual(packet["digest"],old["digest"])
                self.assertEqual(packet["historyDigest"],before["historyDigest"])
                self.assertEqual(set(packet["folders"]),{"p1"})
                self.assertEqual(packet["folders"]["p1"]["projectId"],"p1")
                self.assertFalse(packet["snapshot"]["writable"])
                self.assertEqual(observation.observe(file),before)
            finally:os.chdir(previous)
    def test_isolated_service_import(self):
        code="""import sys
from pathlib import Path
sys.path.insert(0,sys.argv[1])
from task_records import transport,observation
assert not any("tests/tasks" in str(getattr(m,"__file__","")) for m in list(sys.modules.values()))
"""
        with tempfile.TemporaryDirectory() as tmp:
            p=subprocess.run([sys.executable,"-B","-I","-c",code,str(ROOT/"services/projects")],
                             cwd=tmp,capture_output=True,text=True,timeout=10)
            self.assertEqual(p.returncode,0,p.stderr)
            self.assertEqual(list(Path(tmp).iterdir()),[])
if __name__=="__main__":unittest.main(verbosity=2)
