"""The owned Files listing witness and folder worker agree on exact metadata."""
from decimal import Decimal
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[2]


class ShelfStorageProtocol(unittest.TestCase):
    def test_immediate_listing_carries_exact_current_parent_and_folder_revision(self):
        with tempfile.TemporaryDirectory() as fixture:
            home = Path(fixture)
            listed = home/"Music"
            selected = listed/"-Synthetic Tuple"
            selected.mkdir(parents=True)
            (selected/"fake-audio.wav").write_bytes(bytes(1024))
            raw = subprocess.check_output(["find", str(listed), "-mindepth", "0", "-maxdepth", "1",
                                           "-printf", "%y\\0%f\\0%p\\0%s\\0%M\\0%T@\\0%D\\0%i\\0%C@\\0"])
            vals = raw.rstrip(b"\0").split(b"\0")
            self.assertEqual(len(vals),18)
            parent,folder = ([os.fsdecode(val) for val in vals[i:i+9]] for i in (0,9))
            self.assertEqual(parent[:3],["d","Music",str(listed)])
            self.assertEqual(folder[:3],["d","-Synthetic Tuple",str(selected)])
            self.assertNotIn(b"fake-audio.wav", raw)
            stamp = int(Decimal(folder[8])*1000000000)
            args = [sys.executable, "-B", str(REPO/"scripts/credenza_folder_size.py"),
                    "--parent="+parent[2], "--parent-dev="+parent[6], "--parent-ino="+parent[7],
                    "--name="+folder[1], "--dev="+folder[6], "--ino="+folder[7], "--ctime-ns="+str(stamp),
                    "--max-entries=10","--max-ms=1200"]
            env={**os.environ,"HOME":str(home)}
            before = json.loads(subprocess.check_output(args, env=env))
            self.assertEqual((before["state"],before["path"],before["entries"],before["files"]),
                             ("ready",str(selected),1,1))
            self.assertEqual(before["basis"],"allocated")
            (selected/"later").write_text("modifies the selected folder revision")
            after = json.loads(subprocess.check_output(args, env=env))
            self.assertEqual(after["state"],"stale")


if __name__=="__main__":
    unittest.main()
