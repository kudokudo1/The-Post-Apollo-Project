"""Real schema-3 online backup, history parity and non-destructive rollback review."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchyBackupR3n1 import copy_database,observe,legacy_rollback_review,MARKER
from TaskHierarchySourceBackupR3c3 import paths,write_new,digest,migrate
from TaskHierarchySqliteR3c2 import connect,Error,m10l
from TaskSharedAdmissionR3l3 import SharedAdmission
from test_task_hierarchy_source_backup_r3c3 import legacy

class Backup(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory(prefix="tasks-r3l3-");self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name);write_new(self.root/"R3L3_TEST_ONLY",MARKER)
        self.source,self.backup,self.db,self.receipt,self.recovered=paths(self.root)
        self.raw=legacy(3);write_new(self.source,self.raw);self.sha=digest(self.raw)
        migrate(self.root,self.sha);self.a=SharedAdmission(self.db)
    def target(self,name):
        d=self.root/("tasks-r3l3-"+name);d.mkdir(mode=0o700)
        write_new(d/"R3L3_TEST_ONLY",MARKER)
        return d/"hierarchy-r3c2.db"
    def send(self,surface,method,args):
        r=observe(self.db)["result"]
        return self.a.submit(surface,method,r["state"]["revision"],r["digest"],args)
    def copy(self,src,dst,phase=None):
        p=observe(src);r=p["result"]
        return copy_database(src,dst,r["state"]["revision"],r["digest"],p["historyDigest"],phase)
    def test_wal_backup_and_independent_restore(self):
        # Keep a reader open before writes so SQLite cannot discard their WAL.
        reader=connect(self.db)
        try:
            reader.execute("BEGIN");reader.execute("SELECT revision FROM meta").fetchone()
            self.send("NOTES","importNoteTasks",{"batch":{"ok":True,"version":1,"noteId":"n2","revision":1,
                      "items":[{"title":"New checklist","done":True,"occurrence":1}]}})
            self.send("PROJECTS","createProject",{"name":"Next"})
            self.send("PROJECTS","assignTaskProject",{"taskId":"t2","projectId":"p2"})
            self.a.project_edit("p1",3,observe(self.db)["result"]["digest"],{"action":"create","kind":"folder","parent":None,"title":"Folder"})
            current=observe(self.db)
            wal=Path(str(self.db)+"-wal")
            self.assertTrue(wal.exists() and wal.stat().st_size>0)
            backup=self.target("backup");receipt=self.copy(self.db,backup)
            self.assertTrue(receipt["verifiedCopy"]);self.assertFalse(receipt["writeReady"])
            self.assertEqual(observe(backup),current)
        finally:reader.close()
        restored=self.target("restored");self.copy(backup,restored)
        self.assertEqual(observe(restored),current)
        # The restored copy can use its recovered history; other copies remain
        # unchanged. No original JSON or source DB is overwritten.
        a=SharedAdmission(restored);r=current["result"]
        p=a.recovery_preview(r["state"]["revision"],r["digest"],"undoShared")
        undo=a.submit("RECOVERY","undoShared",p["revision"],p["digest"],
                      {"confirmed":True,"targetDigest":p["targetDigest"]})
        self.assertFalse(undo["state"]["buckets"])
        self.assertEqual(observe(backup),current);self.assertEqual(observe(self.db),current)
        self.assertEqual(self.source.read_bytes(),self.raw);self.assertEqual(self.backup.read_bytes(),self.raw)
    def test_stale_and_exclusive_destination(self):
        dst=self.target("backup");p=observe(self.db)
        with self.assertRaisesRegex(Error,"STALE_BACKUP_BASELINE"):
            copy_database(self.db,dst,0,p["result"]["digest"],"0"*64)
        self.assertFalse(dst.exists())
        self.copy(self.db,dst)
        with self.assertRaises(FileExistsError):self.copy(self.db,dst)
        self.assertEqual(observe(dst),p)
    def test_corrupt_history_refusal(self):
        self.send("HUB","renameTask",{"id":"t1","title":"Changed"})
        dst=self.target("backup");self.copy(self.db,dst)
        con=connect(dst,write=True)
        try:con.execute("UPDATE direct_history SET digest=?",("0"*64,))
        finally:con.close()
        restored=self.target("restored")
        with self.assertRaisesRegex(Error,"HISTORY_DIGEST_MISMATCH"):self.copy(dst,restored)
        self.assertFalse(restored.exists())
    def test_interrupted_copy_retains_evidence(self):
        dst=self.target("backup");p=observe(self.db)
        with self.assertRaises(m10l.InterruptedCommit):self.copy(self.db,dst,"after_copy")
        self.assertTrue(dst.exists())
        self.assertEqual(observe(dst),p);self.assertEqual(observe(self.db),p)
        with self.assertRaises(FileExistsError):self.copy(self.db,dst)
    def test_old_json_rollback_refuses_even_after_undo(self):
        self.assertEqual(legacy_rollback_review(self.root,self.sha),
                         {"eligible":True,"restore":False,"reason":"OPERATOR_REVIEW_REQUIRED"})
        r=self.send("HUB","renameTask",{"id":"t1","title":"Changed"})
        p=self.a.recovery_preview(1,r["digest"],"undoShared")
        self.a.submit("RECOVERY","undoShared",1,r["digest"],{"confirmed":True,"targetDigest":p["targetDigest"]})
        self.assertEqual(legacy_rollback_review(self.root,self.sha)["reason"],"POST_CUTOVER_CHANGES_OR_HISTORY")
        self.assertFalse(self.recovered.exists());self.assertEqual(self.source.read_bytes(),self.raw)
if __name__=="__main__":unittest.main(verbosity=2)
