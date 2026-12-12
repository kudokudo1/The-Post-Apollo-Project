"""R3l.1: read-only consumer policy rehearsal on a single disposable authority."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
import TaskHierarchySqliteR3c2 as store
from TaskHierarchySourceBackupR3c3 import legacy_projection
from TaskProjectDirectHostR3i import DirectHost
from test_task_hierarchy_sqlite_r3c2 import baseline

def project(result):
    s=result["state"]
    # No projection may quietly discard remote project identity or custom fields.
    store.check(all(p["family"]=="normal" and not p["fields"] for p in s["model"]["projects"])
                and not s["model"]["operations"]
                and all(not t["values"] and t["remote"] is None for t in s["model"]["tasks"]),
                "UNREPRESENTABLE_SHARED_MODEL")
    payload={"document":legacy_projection(s),"revision":s["revision"],"digest":result["digest"]}
    p=subprocess.run(["node","tests/tasks/fixtures/shared_projection_r3l1.cjs"],
                     input=json.dumps(payload),text=True,capture_output=True,check=True,timeout=10)
    return json.loads(p.stdout)

def local_state():
    s=baseline()
    s["model"]["projects"]=s["model"]["projects"][:1]
    s["model"]["projects"][0]["fields"]=[]
    s["model"]["tasks"]=s["model"]["tasks"][:3]
    s["model"]["tasks"][0]["values"]={}
    s["model"]["tasks"][0]["dueDate"]="2026-12-12"
    s["model"]["operations"]=[]
    s["placements"]=[p for p in s["placements"] if p["id"]!="t4"]
    return s

class SharedProjection(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l1-")
        self.addCleanup(tmp.cleanup)
        self.file=Path(tmp.name)/"hierarchy-r3c2.db"
        self.initial=store.initialize(self.file,local_state())
        self.host=DirectHost(self.file,"p1")

    def observe(self):
        result=store.read(self.file)
        view=project(result)
        self.assertEqual((view["revision"],view["digest"]),(result["state"]["revision"],result["digest"]))
        self.assertFalse(view["snapshot"]["writable"])
        self.assertEqual(view["hub"]["items"],view["projects"]["items"])
        self.assertEqual(store.read(self.file),result)
        return result,view

    def edit(self,command):
        before=store.read(self.file)
        reply=self.host.execute(before["state"]["revision"],before["digest"],command)
        result,view=self.observe()
        self.assertEqual(reply["revision"],view["revision"])
        self.assertEqual(reply["digest"],view["digest"])
        self.assertEqual(result["state"]["origins"],self.initial["state"]["origins"])
        return result,view

    def test_shared_rename_complete_and_reopen(self):
        _,v=self.observe()
        self.assertEqual(v["today"]["dueToday"],1)
        self.assertEqual(v["hub"]["remaining"],3)
        self.assertEqual(v["planner"]["agenda"][0]["title"],"Task 1")
        _,v=self.edit({"action":"rename","id":"t1","title":"Shared title"})
        self.assertEqual(v["today"]["rows"][1]["title"],"Shared title")
        self.assertEqual(v["planner"]["agenda"][0]["title"],"Shared title")
        self.assertEqual(next(t for t in v["hub"]["items"] if t["id"]=="t1")["title"],"Shared title")
        result,v=self.edit({"action":"done","id":"t1"})
        self.assertEqual(v["today"]["completedDueToday"],1)
        self.assertEqual(v["planner"]["agenda"][0]["done"],True)
        self.assertEqual(v["hub"]["remaining"],2)
        self.assertEqual(v["projects"]["projects"][0]["completed"],1)
        self.host=DirectHost(self.file,"p1")
        self.assertEqual(self.observe(),(result,v))
        self.assertEqual(legacy_projection(result["state"])["tasks"][0]["noteOrigin"],
                         {"noteId":"n1","title":"Imported","occurrence":1})

    def test_stale_edit_does_not_publish(self):
        self.edit({"action":"rename","id":"t1","title":"Fresh"})
        before=self.observe()
        with self.assertRaisesRegex(store.Error,"STALE_BASELINE"):
            self.host.execute(1,self.initial["digest"],{"action":"rename","id":"t1","title":"Stale"})
        self.assertEqual(self.observe(),before)

    def test_hierarchy_move_keeps_flat_view(self):
        _,before=self.observe()
        _,after=self.edit({"action":"move","id":"t1","target":"b2","zone":"inside"})
        self.assertEqual(after["snapshot"],before["snapshot"])
        self.assertEqual(after["revision"],before["revision"]+1)
        self.assertNotEqual(after["digest"],before["digest"])

    def test_unsupported_model_refused(self):
        other={"state":baseline(),"digest":"unused"}
        with self.assertRaisesRegex(store.Error,"UNREPRESENTABLE_SHARED_MODEL"):
            project(other)

if __name__=="__main__":unittest.main(verbosity=2)
