"""Service transport dependency and real packet/observation regression."""
import importlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import time
import statistics
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from test_task_shared_projection_r3l1 import local_state,store
from task_records import transport,observation
from TaskHierarchyBackupR3n1 import observe
from TaskProjectProcessHostR3k import unique,snapshot
from TaskProjectDirectHostR3i import DirectHost
from task_records.projection import project

def many_projects():
    """Exactly 12 isolated local projects, 180 ordinary tasks, flat per project."""
    s=local_state();m=s["model"];p0=m["projects"][0];t0=m["tasks"][0]
    m["projects"]=[{**p0,"id":f"p{i}","name":f"Project {i}"} for i in range(1,13)]
    m["tasks"]=[{**t0,"id":f"t{i}","projectId":f"p{(i-1)//15+1}","title":f"Task {i}"} for i in range(1,181)]
    m["nextId"]=181;m["nextProjectId"]=13
    s["buckets"]=[];s["origins"]=[]
    s["placements"]=sorted([{"id":f"t{i}","parentId":None,"position":(i-1)%15}
                            for i in range(1,181)],key=lambda x:x["id"])
    return s

def independent_packet(result,file,day):
    """Prior independent projector, including separate DB/history readback per project."""
    view=project(result,day)
    p={k:view[k] for k in ("revision","digest","snapshot")}
    p["folders"]={}
    for row in result["state"]["model"]["projects"]:
        ident=row["id"]
        p["folders"][ident]={**snapshot(DirectHost(file,ident)),"projectId":ident}
    before=observation.observe(file)
    assert before["result"]==result
    p["historyDigest"]=before["historyDigest"]
    return p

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
    def test_single_observed_snapshot_exact_multi_project_receipts(self):
        with tempfile.TemporaryDirectory() as tmp:
            file=Path(tmp)/"hierarchy-r3c2.db";initial=store.initialize(file,many_projects())
            DirectHost(file,"p1").execute(1,initial["digest"],{"action":"done","id":"t1"})
            committed=store.read(file)
            expected=independent_packet(committed,file,"2026-12-13")
            before=observation.observe(file)
            with patch.object(transport,"observe",wraps=observation.observe) as witness:
                with patch.object(DirectHost,"snapshot",side_effect=AssertionError("repeated DB snapshot")), \
                     patch.object(DirectHost,"history_status",side_effect=AssertionError("repeated history read")):
                    exact=transport.packet(committed,file,"2026-12-13")
                self.assertEqual(witness.call_count,1)
            self.assertEqual(exact,expected)
            self.assertEqual(len(exact["folders"]),12)
            self.assertTrue(all(f["undo"]==1 and f["redo"]==0 and len(f["state"]["nodes"])==15
                                for f in exact["folders"].values()))
            self.assertEqual(observation.observe(file),before)
            with self.assertRaisesRegex(store.Error,"READBACK_CHANGED"):
                transport.packet(initial,file,"2026-12-13")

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
