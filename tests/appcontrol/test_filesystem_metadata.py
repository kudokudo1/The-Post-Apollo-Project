#!/usr/bin/env python3
"""Exercise exact shared collector function without host mount or device writes."""
import ast
import glob
import json
import os
import pathlib
import re
import struct
import unittest
from unittest.mock import patch
from uuid import UUID

ROOT = pathlib.Path(__file__).resolve().parents[2]
src = (ROOT / "services/system/SystemTelemetry.qml").read_text()
script = json.loads(re.search(r"function monitorScript\(\) \{\s*return (.*);", src).group(1))
tree = ast.parse(script)
fn = next(node for node in tree.body if isinstance(node, ast.FunctionDef)
          and node.name == "storage_metadata_volumes")
fsid = UUID("aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")
base = "/sys/fs/btrfs/" + str(fsid)
mountinfo = ("20 1 0:31 / /var rw - btrfs /dev/nvme0n1p3 rw\n"
             "21 1 0:31 / /var/home rw - btrfs /dev/nvme0n1p3 rw\n"
             "22 1 8:1 / /other rw - ext4 /dev/sda1 rw")

class StorageMetadata(unittest.TestCase):
    def sample(self, *, taken=497329111040, metadata_flags=4, missing=False, ioctl_fail=False):
        readings = {
            "/proc/self/mountinfo": mountinfo,
            "/proc/self/fdinfo/42":"mnt_id:\t20",
            base+"/allocation/metadata/bytes_used":"12878659584",
            base+"/allocation/metadata/total_bytes":"13421772800",
            base+"/allocation/metadata/flags":str(metadata_flags),
            base+"/devinfo/1/missing":"1" if missing else "0",
        }
        ns = {"glob":glob, "os":os, "re":re,
              "read_text":lambda path, default="":readings.get(path, default)}
        exec(compile(ast.Module(body=[fn],type_ignores=[]),"<collector>","exec"),ns)
        def ioctl(fd, command, buf, mutate):
            if command == 0x8400941f:
                struct.pack_into("=QQ16s",buf,0,1,1,fsid.bytes)
            elif command == 0xd000941e:
                if ioctl_fail:
                    raise OSError("fixture unavailable")
                struct.pack_into("=Q16sQQ",buf,0,1,b"\0"*16,taken,497330159616)
            else:
                raise AssertionError(command)
        def paths(pattern):
            if pattern.endswith("/devices/*"): return [base+"/devices/nvme0n1p3"]
            if pattern.endswith("/devinfo/*"): return [base+"/devinfo/1"]
            raise AssertionError(pattern)
        with patch("os.open",return_value=42),patch("os.close"),patch("fcntl.ioctl",side_effect=ioctl), \
             patch("glob.glob",side_effect=paths),patch("os.path.realpath",return_value="/sys/devices/nvme0n1/nvme0n1p3"), \
             patch("os.path.isfile",return_value=True):
            return ns["storage_metadata_volumes"]()

    def test_exact_logical_physical_and_deduplication(self):
        [v] = self.sample()
        self.assertEqual(v["mount"],"/var")
        self.assertEqual(v["mountId"],20)
        self.assertEqual(v["devices"],["nvme0n1","nvme0n1p3"])
        self.assertEqual(v["state"],"available")
        self.assertEqual(v["usedBytes"],12878659584)
        self.assertEqual(v["allocatedBytes"],13421772800)
        self.assertEqual(v["unallocatedBytes"],1048576)
        self.assertEqual(v["physicalTotalBytes"],497330159616)
    def test_real_zero_and_unavailable_are_distinct(self):
        self.assertEqual(self.sample(taken=497330159616)[0]["unallocatedBytes"],0)
        for v in (self.sample(missing=True)[0],self.sample(ioctl_fail=True)[0]):
            self.assertEqual(v["state"],"available")
            self.assertIsNone(v["unallocatedBytes"])
            self.assertIsNone(v["physicalTotalBytes"])
    def test_mixed_group_not_metadata_only(self):
        [v]=self.sample(metadata_flags=5)
        self.assertEqual(v["state"],"unavailable")
        self.assertIsNone(v["usedBytes"])
        self.assertIsNone(v["allocatedBytes"])
        self.assertEqual(v["unallocatedBytes"],1048576)
        self.assertEqual(v["physicalTotalBytes"],497330159616)

if __name__ == "__main__":
    unittest.main()
