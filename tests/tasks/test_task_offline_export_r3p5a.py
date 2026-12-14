"""Actual standalone export conversion, independently verified candidate."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from test_task_hierarchy_source_backup_r3c3 import legacy
from task_records.migration import plan,verify_candidate
from task_records.observation import observe
from task_records.TaskHierarchySqliteR3c2 import Error
HOST=ROOT/"services/projects/TaskOfflineExportMigration.py"

class OfflineExport(unittest.TestCase):
    def run_tool(self,root,raw,hash_value,action="--stage-export"):
        return subprocess.run([sys.executable,"-B","-I",str(HOST),action,str(root),hash_value],
                              cwd=root,input=raw,capture_output=True,timeout=15)
    def test_versions_and_independent_verification(self):
        for version in (1,2,3):
            with self.subTest(version=version),tempfile.TemporaryDirectory(prefix="tasks-migration-stage-") as tmp:
                root=Path(tmp);raw=legacy(version);h=hashlib.sha256(raw).hexdigest()
                p=self.run_tool(root,raw,h);self.assertEqual(p.returncode,0,p.stderr)
                info=json.loads(p.stdout);self.assertFalse(info["writeReady"]);self.assertFalse(info["activationAuthorized"])
                self.assertEqual(info["tasks"],1);self.assertEqual(info["projects"],int(version==3))
                self.assertEqual(info["origins"],int(version==3))
                self.assertEqual((root/"source-export.backup").read_bytes(),raw)
                self.assertEqual(observe(root/"hierarchy-r3c2.db")["result"]["state"],plan(raw)["state"])
                self.assertEqual(verify_candidate(root,h),info)
                q=self.run_tool(root,b"",h,"--verify-candidate");self.assertEqual(q.returncode,0,q.stderr)
                self.assertEqual(json.loads(q.stdout),info)
                self.assertNotEqual(self.run_tool(root,raw,h).returncode,0)
                self.assertFalse((root/"R3L3_TEST_ONLY").exists())
                self.assertFalse((root/"handoff-test.db").exists())
                self.assertFalse((root/"R3N2_TEST_ADMISSION").exists())
                self.assertEqual((root/"source-export.backup").read_bytes(),raw)
    def test_malformed_wrong_digest_and_wrong_destination(self):
        for raw,h in ((legacy(),"0"*64),(b'{"version":1,"version":1,"nextId":1,"tasks":[]}',
                      hashlib.sha256(b'{"version":1,"version":1,"nextId":1,"tasks":[]}').hexdigest())):
            with tempfile.TemporaryDirectory(prefix="tasks-migration-stage-") as tmp:
                root=Path(tmp);p=self.run_tool(root,raw,h)
                self.assertNotEqual(p.returncode,0);self.assertEqual(p.stdout,b"");self.assertEqual(list(root.iterdir()),[])
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);raw=legacy();h=hashlib.sha256(raw).hexdigest()
            self.assertNotEqual(self.run_tool(root,raw,h).returncode,0)
            self.assertEqual(list(root.iterdir()),[])
    def test_changed_candidate_or_backup_refused_without_replacement(self):
        with tempfile.TemporaryDirectory(prefix="tasks-migration-stage-") as tmp:
            root=Path(tmp);raw=legacy();h=hashlib.sha256(raw).hexdigest()
            self.assertEqual(self.run_tool(root,raw,h).returncode,0)
            from task_records.TaskLifecycleSqliteR3c2c import mutate
            db=root/"hierarchy-r3c2.db";first=observe(db)["result"]
            changed=mutate(db,0,first["digest"],{"action":"renameTask","id":"t1","title":"newer","nowMs":1800000000100},record_history=True)
            self.assertNotEqual(self.run_tool(root,b"",h,"--verify-candidate").returncode,0)
            self.assertEqual(observe(db)["result"],changed)
            self.assertEqual((root/"source-export.backup").read_bytes(),raw)
if __name__=="__main__":unittest.main(verbosity=2)
