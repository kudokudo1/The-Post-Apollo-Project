#!/usr/bin/env python3
"""Narrow Fedora system home alias + descriptor path custody; no host writes."""
import os
from pathlib import Path
import stat
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_archive as archive
import profile_store_candidate as owner

def attributes(uid,mode):return SimpleNamespace(st_uid=uid,st_mode=mode)

class Alias(unittest.TestCase):
    def canonical(self,target="var/home",uid=0,root_mode=stat.S_IFDIR|0o755,
                  base="/home/testuser/.local/share",trusted=True):
        def lstat(path):
            if path=="/":return attributes(0,root_mode)
            if path=="/home":return attributes(uid,stat.S_IFLNK|0o777)
            raise AssertionError(path)
        with patch.object(archive.os,"lstat",side_effect=lstat),patch.object(archive.os,"readlink",return_value=target),patch.object(archive,"trusted_system_home",return_value=trusted):
            return archive.canonical_system_home_alias(base)
    def test_only_known_root_owned_system_alias(self):
        expected="/var/home/testuser/.local/share"
        self.assertEqual(self.canonical(),expected)
        self.assertEqual(self.canonical("/var/home"),expected)
        for target in ("../var/home","/var/mnt/home","var/home/","/tmp/home"):
            self.assertEqual(self.canonical(target),"/home/testuser/.local/share")
        self.assertEqual(self.canonical(uid=1000),"/home/testuser/.local/share")
        self.assertEqual(self.canonical(trusted=False),"/home/testuser/.local/share")
        self.assertEqual(self.canonical(root_mode=stat.S_IFDIR|0o777),"/home/testuser/.local/share")
        self.assertEqual(self.canonical(base="/home-else/testuser"),"/home-else/testuser")
        self.assertEqual(self.canonical(base=expected),expected)
    def test_controlled_alias_and_actual_nofollow_owner_walk(self):
        logical=self.canonical()
        with tempfile.TemporaryDirectory(prefix="archive-alias-") as temp:
            root=Path(temp)
            actual=root/"var/home/testuser"
            actual.mkdir(parents=True)
            fd=os.open(root,os.O_DIRECTORY|os.O_RDONLY)
            try:
                uid=os.getuid()
                assert archive.verify_home_ancestry(fd,"testuser",uid,uid)
                assert not archive.verify_home_ancestry(fd,"testuser",uid+1,uid)
                assert not archive.verify_home_ancestry(fd,"testuser",uid,uid+1)
                (root/"var").chmod(0o777)
                assert not archive.verify_home_ancestry(fd,"testuser",uid,uid)
                (root/"var").chmod(0o755)
                (actual.parent/"linked-user").symlink_to(actual,target_is_directory=True)
                assert not archive.verify_home_ancestry(fd,"linked-user",uid,uid)
            finally:
                os.close(fd)
            (root/"home").symlink_to(root/"var/home",target_is_directory=True)
            alias=root/"home/testuser/.local/share/post-apollo/hologram"
            canonical=root/logical.lstrip("/")/"post-apollo/hologram"
            bad=archive.read_snapshot(str(alias))
            self.assertEqual((bad["userStatus"],bad["archiveReason"]),("unavailable","UNSAFE_PATH_COMPONENT"))
            self.assertEqual(archive.read_snapshot(str(canonical))["userStatus"],"empty")
            self.assertFalse(canonical.exists())
            draft=owner.seed_palette(2);draft["id"]="creation-station-draft"
            result=archive.save(str(canonical),{"operation":"save","displayName":"Original Post Apollo",
                "draft":draft,"sourceKind":"original","sourceRef":None,"extraCount":0,"expected":None})
            self.assertEqual(result["displayName"],"Original Post Apollo")
            self.assertEqual(archive.read_snapshot(str(canonical))["userStatus"],"ready")
            self.assertEqual(archive.read_snapshot(str(alias))["archiveReason"],"UNSAFE_PATH_COMPONENT")
            # Any linked component INSIDE canonical home is still refused.
            (actual/"linked-data").symlink_to(actual/".local/share",target_is_directory=True)
            linked=actual/"linked-data/post-apollo/hologram"
            self.assertEqual(archive.read_snapshot(str(linked))["archiveReason"],"UNSAFE_PATH_COMPONENT")
            # Existing owner-state failure returns bounded causal detail, not
            # a path or the profile contents.
            (canonical/"state.json").write_text("{}")
            unavailable=archive.read_snapshot(str(canonical))
            self.assertEqual(unavailable["userStatus"],"unavailable")
            self.assertEqual(unavailable["archiveReason"],"INVALID_STATE")

if __name__=="__main__":unittest.main()
