"""Real disposable file and SQLite migration/recovery tests."""
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
import TaskHierarchySourceBackupR3c3 as migration
from TaskHierarchySqliteR3c2 import read, Error, m10l
from TaskLifecycleSqliteR3c2c import mutate

NOW=1800000000000
def legacy(version=3):
    t={"id":"t1","title":"Task ✦","done":False,"createdAtMs":NOW,"updatedAtMs":NOW}
    if version>=2:t.update(priority="high",description="Original",dueDate="2026-12-10")
    doc={"version":version,"nextId":2,"tasks":[t]}
    if version==3:
        doc.update(nextProjectId=2,projects=[{"id":"p1","name":"Work","createdAtMs":NOW,"updatedAtMs":NOW}])
        t.update(projectId="p1",noteOrigin={"noteId":"n1","title":"Imported","occurrence":1})
    return (json.dumps(doc,ensure_ascii=False,indent=2)+"\n").encode("utf-8")

class Backup(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.source,self.backup,self.db,self.receipt,self.recovered=migration.paths(self.root)
    def seed(self,raw=None):
        raw=legacy() if raw is None else raw
        migration.write_new(self.source,raw)
        return raw,migration.digest(raw)
    def test_versions_exact_backup_and_sqlite_roundtrip(self):
        for version in (1,2,3):
            with self.subTest(version=version),tempfile.TemporaryDirectory() as directory:
                root=Path(directory);source,backup,db,receipt,recovered=migration.paths(root)
                raw=legacy(version);migration.write_new(source,raw)
                info=migration.migrate(root,migration.digest(raw))
                self.assertEqual(source.read_bytes(),raw);self.assertEqual(backup.read_bytes(),raw)
                result=read(db)
                self.assertEqual(result["digest"],info["databaseDigest"])
                self.assertEqual(migration.legacy_projection(result["state"]),migration.plan(raw)["normalized"])
                self.assertFalse(info["writeReady"])
                self.assertEqual(json.loads(receipt.read_bytes()),info)
                migration.recover_copy(root,migration.digest(raw))
                self.assertEqual(recovered.read_bytes(),raw)
    def test_stale_source_refuses_without_artifacts(self):
        self.seed()
        with self.assertRaisesRegex(Error,"STALE_SOURCE"):migration.migrate(self.root,"0"*64)
        self.assertFalse(self.backup.exists());self.assertFalse(self.db.exists())
    def test_invalid_source_refuses_without_artifacts(self):
        raw,h=self.seed(b'{"version":1,"version":1,"nextId":1,"tasks":[]}')
        with self.assertRaisesRegex(Error,"SOURCE_REJECTED"):migration.migrate(self.root,h)
        self.assertFalse(self.backup.exists());self.assertFalse(self.db.exists())
    def test_after_backup_interruption(self):
        raw,h=self.seed()
        with self.assertRaises(m10l.InterruptedCommit):migration.migrate(self.root,h,"after_backup")
        self.assertEqual(self.backup.read_bytes(),raw);self.assertFalse(self.db.exists())
        migration.recover_copy(self.root,h)
        self.assertEqual(self.recovered.read_bytes(),raw);self.assertEqual(self.source.read_bytes(),raw)
    def test_after_database_interruption(self):
        raw,h=self.seed()
        with self.assertRaises(m10l.InterruptedCommit):migration.migrate(self.root,h,"after_database")
        self.assertFalse(self.receipt.exists())
        self.assertEqual(read(self.db)["state"]["revision"],0)
        migration.recover_copy(self.root,h)
        self.assertEqual(self.recovered.read_bytes(),raw)
    def test_newer_database_refuses_recovery(self):
        raw,h=self.seed();info=migration.migrate(self.root,h)
        new=mutate(self.db,0,info["databaseDigest"],{"action":"complete","id":"t1","done":True,"nowMs":NOW+1})
        with self.assertRaisesRegex(Error,"NEWER_DATABASE_REVIEW"):migration.recover_copy(self.root,h)
        self.assertEqual(read(self.db),new);self.assertFalse(self.recovered.exists())
        self.assertEqual(self.source.read_bytes(),raw)
    def test_backup_corruption_and_no_overwrite(self):
        raw,h=self.seed();migration.migrate(self.root,h)
        with self.assertRaisesRegex(Error,"EXISTING_MIGRATION_ARTIFACT"):migration.migrate(self.root,h)
        migration.recover_copy(self.root,h)
        with self.assertRaises(FileExistsError):migration.recover_copy(self.root,h)
        self.backup.write_bytes(b"changed")
        with self.assertRaisesRegex(Error,"BACKUP_DIGEST_MISMATCH"):migration.recover_copy(self.root,h)
        self.assertEqual(self.recovered.read_bytes(),raw)
    def test_symlink_source_refused(self):
        target=self.root/"other.json";migration.write_new(target,legacy())
        self.source.symlink_to(target)
        with self.assertRaises(OSError):migration.migrate(self.root,migration.digest(legacy()))
        self.assertFalse(self.backup.exists())
if __name__=="__main__":unittest.main(verbosity=2)
