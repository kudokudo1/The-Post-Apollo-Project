import sys
import tempfile
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskProjectDirectHostR3i import DirectHost
from TaskHierarchySqliteR3c2 import initialize,read,Error
from test_task_hierarchy_sqlite_r3c2 import baseline

class DirectTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.file=Path(self.tmp.name)/"hierarchy-r3c2.db"
        initialize(self.file,baseline())
        self.host=DirectHost(self.file,"p1")
    def apply(self,**q):
        s=self.host.snapshot()
        return self.host.execute(s["revision"],s["digest"],q)
    def test_create_move_rename_complete_reopen(self):
        old=read(self.file)["state"]
        self.apply(action="create",kind="folder",parent="b1",title="Nested")
        self.apply(action="create",kind="task",parent="b3",title="New task")
        self.apply(action="move",id="t1",target="b3",zone="inside")
        self.apply(action="move",id="t1",target="t5",zone="before")
        self.apply(action="rename",id="t5",title="Renamed")
        result=self.apply(action="done",id="t5")
        self.assertEqual(DirectHost(self.file,"p1").snapshot(),result)
        nodes={n["id"]:n for n in result["state"]["nodes"]}
        self.assertTrue(nodes["t5"]["done"])
        self.assertEqual(nodes["t1"]["parent"],"b3")
        self.assertEqual(nodes["t5"]["title"],"Renamed")
        self.assertEqual([n["id"] for n in result["state"]["nodes"] if n["parent"]=="b3"],["t1","t5"])
        new=read(self.file)["state"]
        self.assertEqual(new["origins"],old["origins"])
        self.assertEqual(new["model"]["operations"],old["model"]["operations"])
        self.assertEqual(new["model"]["projects"],old["model"]["projects"])
        self.assertEqual(next(t for t in new["model"]["tasks"] if t["id"]=="t4"),old["model"]["tasks"][3])
        self.assertEqual(next(t for t in new["model"]["tasks"] if t["id"]=="t1"),old["model"]["tasks"][0])
    def test_stale_and_invalid_preserve_state(self):
        old=self.host.snapshot()
        self.apply(action="rename",id="b1",title="Changed")
        before=read(self.file)
        with self.assertRaisesRegex(Error,"STALE_BASELINE"):
            self.host.execute(old["revision"],old["digest"],{"action":"done","id":"t1"})
        for q in [{"action":"move","id":"b1","target":"t1","zone":"inside"},
                  {"action":"done","id":"t4"},{"action":"remove","id":"b1"},
                  {"action":"move","id":"t2","target":"t3","zone":"inside"}]:
            with self.assertRaises(Error):self.apply(**q)
            self.assertEqual(read(self.file),before)
    def test_direct_group_conversion_and_last_child(self):
        self.apply(action="done",id="t1")
        self.apply(action="move",id="t3",target="t1",zone="inside")
        snap=self.host.snapshot()
        nodes={n["id"]:n for n in snap["state"]["nodes"]}
        self.assertEqual(nodes["t3"]["parent"],"t1")
        self.assertTrue(nodes["t1"]["done"])  # stored leaf bit retained
        self.assertFalse(nodes["t2"]["done"])
        self.apply(action="move",id="t3",target="b2",zone="inside")
        final=self.host.snapshot()
        nodes={n["id"]:n for n in final["state"]["nodes"]}
        self.assertEqual(nodes["t3"]["parent"],"b2")
        self.assertTrue(nodes["t1"]["done"])
        self.assertEqual(DirectHost(self.file,"p1").snapshot(),final)
        self.assertEqual(read(self.file)["state"]["origins"],baseline()["origins"])
    def test_direct_move_no_partial_change_on_invalid_cycle(self):
        before=read(self.file)
        with self.assertRaises(Error):
            self.apply(action="move",id="t2",target="t3",zone="inside")
        self.assertEqual(read(self.file),before)
    def test_remote_scope_refused(self):
        with self.assertRaisesRegex(Error,"LOCAL_PROJECT_REQUIRED"):DirectHost(self.file,"p2").snapshot()

if __name__=="__main__":unittest.main(verbosity=2)
