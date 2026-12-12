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
                  {"action":"done","id":"t4"},{"action":"remove","id":"t4"},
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
    def test_progress_preference_persists_and_is_independent(self):
        before=read(self.file)["state"]
        result=self.apply(action="progress",id="b1")
        self.assertEqual(DirectHost(self.file,"p1").snapshot(),result)
        nodes={n["id"]:n for n in result["state"]["nodes"]}
        self.assertFalse(nodes["b1"]["showProgress"])
        self.assertTrue(nodes["b2"]["showProgress"])
        new=read(self.file)["state"]
        self.assertEqual(new["model"]["tasks"],before["model"]["tasks"])
        self.assertEqual(new["placements"],before["placements"])
        self.assertEqual(new["origins"],before["origins"])
        self.apply(action="rename",id="b1",title="Renamed")
        self.apply(action="create",kind="folder",parent="b1",title="New")
        self.apply(action="move",id="b1",target="b2",zone="inside")
        nodes={n["id"]:n for n in self.host.snapshot()["state"]["nodes"]}
        self.assertFalse(nodes["b1"]["showProgress"])
        self.assertTrue(nodes["b3"]["showProgress"])
        self.apply(action="progress",id="b1")
        self.assertTrue(next(n for n in self.host.snapshot()["state"]["nodes"] if n["id"]=="b1")["showProgress"])
        self.assertNotIn("showProgress",next(b for b in read(self.file)["state"]["buckets"] if b["id"]=="b1"))
    def test_progress_stale_and_fault(self):
        from TaskHierarchyTransactionsR3c2b import mutate
        from TaskHierarchySqliteR3c2 import m10l
        old=self.host.snapshot();before=read(self.file)
        with self.assertRaises(m10l.InterruptedCommit):
            mutate(self.file,old["revision"],old["digest"],{"action":"folderProgress","id":"b1","showProgress":False},"before_commit")
        self.assertEqual(read(self.file),before)
        self.apply(action="progress",id="b1")
        after=read(self.file)
        with self.assertRaisesRegex(Error,"STALE_BASELINE"):
            self.host.execute(old["revision"],old["digest"],{"action":"progress","id":"b1"})
        with self.assertRaises(Error):self.apply(action="progress",id="t1")
        self.assertEqual(read(self.file),after)
    def test_durable_remove_undo_redo(self):
        self.apply(action="progress",id="b1")
        before=read(self.file)["state"]
        self.apply(action="remove",id="b1")
        self.host=DirectHost(self.file,"p1")
        self.assertEqual(self.host.history_status(),{"undo":2,"redo":0})
        self.assertEqual([n["id"] for n in self.host.snapshot()["state"]["nodes"]],["b2"])
        self.apply(action="undo")
        restored=read(self.file)["state"]
        for key in ("buckets","origins","placements"):self.assertEqual(restored[key],before[key])
        self.assertEqual(restored["model"]["tasks"],before["model"]["tasks"])
        self.assertEqual(restored["model"]["operations"],before["model"]["operations"])
        self.apply(action="undo")
        self.assertTrue(next(n for n in self.host.snapshot()["state"]["nodes"] if n["id"]=="b1")["showProgress"])
        self.apply(action="redo");self.apply(action="redo")
        self.assertEqual([n["id"] for n in self.host.snapshot()["state"]["nodes"]],["b2"])
        self.apply(action="undo")
        self.apply(action="rename",id="b1",title="New branch")
        self.assertEqual(self.host.history_status()["redo"],0)
    def test_history_ids_and_external_change(self):
        from TaskHierarchyTransactionsR3c2b import mutate
        self.apply(action="create",kind="folder",parent=None,title="New")
        self.apply(action="undo")
        self.apply(action="create",kind="folder",parent=None,title="Newer")
        ids=[n["id"] for n in self.host.snapshot()["state"]["nodes"]]
        self.assertIn("b4",ids);self.assertNotIn("b3",ids)
        old=self.host.snapshot()
        mutate(self.file,old["revision"],old["digest"],{"action":"renameBucket","id":"b1","title":"External"})
        before=read(self.file)
        with self.assertRaisesRegex(Error,"HISTORY_BASELINE_CHANGED"):self.apply(action="undo")
        self.assertEqual(read(self.file),before)
    def test_history_atomic_fault(self):
        from TaskHierarchyHistoryR3i4 import recover
        from TaskHierarchySqliteR3c2 import m10l
        self.apply(action="progress",id="b1")
        old=self.host.snapshot();before=read(self.file);h=self.host.history_status()
        with self.assertRaises(m10l.InterruptedCommit):
            recover(self.file,old["revision"],old["digest"],"p1","remove","b1","before_commit")
        self.assertEqual(read(self.file),before)
        self.assertEqual(self.host.history_status(),h)
        with self.assertRaises(m10l.InterruptedCommit):
            recover(self.file,old["revision"],old["digest"],"p1","remove","b1","after_commit")
        self.assertEqual(self.host.history_status()["undo"],2)
        self.apply(action="undo")
        self.assertEqual(read(self.file)["state"]["origins"],before["state"]["origins"])
    def test_remote_scope_refused(self):
        with self.assertRaisesRegex(Error,"LOCAL_PROJECT_REQUIRED"):DirectHost(self.file,"p2").snapshot()

if __name__=="__main__":unittest.main(verbosity=2)
