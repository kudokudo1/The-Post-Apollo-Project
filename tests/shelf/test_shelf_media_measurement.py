#!/usr/bin/env python3
"""Actual optional Media listing witnesses and bounded selected totals."""
from decimal import Decimal
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[2]

class MediaMeasurement(unittest.TestCase):
    def test_real_selected_measurement_and_stale_receipt(self):
        with tempfile.TemporaryDirectory() as fixture:
            home=Path(fixture); parent=home/"Music"; album=parent/"Album"; nested=album/"Deep"
            nested.mkdir(parents=True)
            a=album/"first.wav"; b=nested/"second.png"
            a.write_bytes(b"fictional audio"*1000); b.write_bytes(b"fictional image"*2000)
            outside=home/"Private";outside.mkdir();(outside/"not-observed").write_bytes(b"private fixture")
            (album/"Alias").symlink_to(outside)
            env={**os.environ,"HOME":str(home)}
            cmd=[sys.executable,"-B",str(ROOT/"scripts/media/credenza_media_browse.py"),str(parent)]
            raw=subprocess.check_output(cmd,env=env)
            self.assertEqual(len(raw.rstrip(b"\0").split(b"\0")),16)
            witnessed=subprocess.check_output(cmd[:-1]+["--measurement-witness",str(parent)],env=env)
            fields=witnessed.rstrip(b"\0").split(b"\0")
            self.assertEqual(len(fields),18)
            p,r=([os.fsdecode(f) for f in fields[i:i+9]] for i in (0,9))
            self.assertEqual((p[0],p[2],r[1]),("P",str(parent),"Album"))
            self.assertNotIn(b"second.png",witnessed)
            stamp=int(Decimal(r[8])*1000000000)
            self.assertEqual(stamp,album.stat().st_ctime_ns)
            args=[sys.executable,"-B",str(ROOT/"scripts/credenza_folder_size.py"),
                  "--parent="+p[2],"--parent-dev="+p[6],"--parent-ino="+p[7],
                  "--name="+r[1],"--dev="+r[6],"--ino="+r[7],"--ctime-ns="+str(stamp),
                  "--max-entries=10000","--max-ms=1200"]
            result=json.loads(subprocess.check_output(args,env=env))
            self.assertEqual((result["state"],result["files"],result["folders"]),("ready",2,1))
            self.assertEqual(result["bytes"],(a.stat().st_blocks+b.stat().st_blocks)*512)
            partial=json.loads(subprocess.check_output(args[:-2]+["--max-entries=1","--max-ms=1200"],env=env))
            self.assertEqual(partial["state"],"partial")
            (album/"later").write_text("changed folder")
            stale=json.loads(subprocess.check_output(args,env=env))
            self.assertEqual(stale["state"],"stale")
if __name__=="__main__":unittest.main()
