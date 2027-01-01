#!/usr/bin/env python3
"""Actual directory entries, stale identity, mount/permission boundaries and budgets."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from argparse import Namespace
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/credenza_folder_contents.py"
sys.path.insert(0,str(SCRIPT.parent))
import credenza_folder_contents as counts


class Contents(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.parent=Path(self.tmp.name)/"external"
        self.parent.mkdir()
        self.target=self.parent/"Album"
        self.target.mkdir()

    def request(self,target=None,parent=None,**extra):
        target=target or self.target
        parent=parent or self.parent
        p,t=parent.stat(),target.lstat()
        args=dict(parent=str(parent),name=target.name,parent_dev=p.st_dev,
                  parent_ino=p.st_ino,dev=t.st_dev,ino=t.st_ino,
                  ctime_ns=t.st_ctime_ns,max_entries=10000,max_ms=600)
        args.update(extra)
        return args

    def run_count(self,args=None):
        args=args or self.request()
        command=[sys.executable,"-B",str(SCRIPT)]
        for k,v in args.items():
            command.extend(["--"+k.replace("_","-"),str(v)])
        return json.loads(subprocess.check_output(command,text=True,timeout=4,
                          env={**os.environ,"HOME":str(Path(self.tmp.name)/"other-home")}))

    def test_external_immediate_no_descendants_or_link_following(self):
        nested=self.target/"Deep"
        nested.mkdir()
        (nested/"not-counted").write_text("fictional")
        (self.target/"file").write_text("fictional")
        (self.target/"alias").symlink_to(nested)
        os.mkfifo(self.target/"fifo")
        result=self.run_count()
        self.assertEqual((result["state"],result["items"],result["folders"],result["entries"]),
                         ("ready",4,1,4))
        self.assertNotIn("bytes",result)

    def test_empty_and_budget_exact_then_partial(self):
        self.assertEqual((self.run_count()["items"],self.run_count()["folders"]),(0,0))
        for i in range(4):
            (self.target/str(i)).mkdir()
        self.assertEqual(self.run_count(self.request(max_entries=4))["state"],"ready")
        result=self.run_count(self.request(max_entries=2))
        self.assertEqual((result["state"],result["items"],result["folders"],result["limited"]),
                         ("partial",2,2,True))

    def test_changed_revision_and_replacement_never_count_stale(self):
        args=self.request()
        (self.target/"new").touch()
        self.assertEqual(self.run_count(args)["state"],"stale")
        args=self.request()
        self.target.rename(self.parent/"old")
        self.target.mkdir()
        self.assertEqual(self.run_count(args)["state"],"stale")
        (self.target/"fresh").mkdir()
        self.assertEqual(self.run_count()["folders"],1)

    def test_selected_link_and_parent_alias_are_not_followed(self):
        alias=self.parent/"Alias"
        alias.symlink_to(self.target)
        self.assertEqual(self.run_count(self.request(target=alias))["state"],"stale")
        parent_alias=self.parent.parent/"parent-alias"
        parent_alias.symlink_to(self.parent)
        result=self.run_count(self.request(target=parent_alias/"Album",parent=parent_alias))
        self.assertIn(result["state"],("stale","error"))

    def test_access_denied_and_foreign_mount_are_honest(self):
        args=Namespace(**self.request())
        with patch.object(counts.os,"scandir",side_effect=PermissionError("denied")):
            self.assertEqual(counts.count(args)["state"],"error")
        real_mount=counts.mount_id
        inode=self.target.stat().st_ino
        def simulated_mount(fd):
            value=real_mount(fd)
            return value+1 if os.fstat(fd).st_ino==inode else value
        with patch.object(counts,"mount_id",side_effect=simulated_mount):
            result=counts.count(args)
            self.assertEqual((result["state"],result["items"],result["reason"]),("error",0,"mount_boundary"))

    def test_many_actual_folder_receipts_and_changed_count(self):
        for i in range(28):
            child=self.parent/f"Folder-{i:02}"
            child.mkdir()
            for j in range(i%4):
                (child/f"D{j}").mkdir()
            receipt=self.run_count(self.request(target=child))
            self.assertEqual((receipt["state"],receipt["items"],receipt["folders"]),
                             ("ready",i%4,i%4))
        row=self.parent/"Folder-27"
        original=self.request(target=row)
        (row/"new").touch()
        self.assertEqual(self.run_count(original)["state"],"stale")
        self.assertEqual(self.run_count(self.request(target=row))["items"],4)


if __name__=="__main__":
    unittest.main()
