"""Actual local archive + durable SQLite, no host data or network."""
import collections
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

SCRIPT=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"
sys.path.insert(0,str(SCRIPT.parent))
import canvas_archive as A
import timelapse_journal as J

def checkpoint(i):
    mark={"kind":"stroke","tool":"pen","color":"#%06x"%i,"width":1,"opacity":100,"points":[[1,1],[2,2]]}
    layer={"id":"layer-1","opacity":100,"blendMode":"normal","folderId":"","refs":[0]}
    return {"version":1,"enabled":True,"paused":False,"marks":[mark],"frames":[{"width":64,"height":64,"paperColor":None,"layers":[layer],"folders":[]}]}

def document(receipt):
    return {"version":1,"name":"Long artwork","x":0,"y":0,"size":64,"worldWidth":64,"worldHeight":64,"camera":{"x":0,"y":0,"zoom":1},"content":[],"layers":[{"id":"layer-1","name":"Artwork","visible":True,"opacity":100,"content":[]}],"selectedLayerId":"layer-1","nextLayerId":2,"timelapse":receipt}

class Timeline(unittest.TestCase):
    def test_long_stream_cold_resume_exact_and_reserve(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{"XDG_DATA_HOME":td}):
            env=dict(os.environ)
            start=time.monotonic()
            with subprocess.Popen([sys.executable,"-B",str(SCRIPT),"--timelapse-stream"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True,env=env) as proc:
                def call(req):
                    proc.stdin.write(json.dumps(req)+"\n");proc.stdin.flush()
                    result=json.loads(proc.stdout.readline())
                    self.assertTrue(result["ok"],result)
                    return result
                receipt=call({"operation":"timelapse-start","checkpoint":checkpoint(0)})["receipt"]
                for i in range(1,2055):
                    receipt=call({"operation":"timelapse-append","receipt":receipt,"checkpoint":checkpoint(i)})["receipt"]
                    if i==512:prefix=receipt.copy()
                self.assertEqual(receipt["frameCount"],2055)
                self.assertEqual(call({"operation":"timelapse-append","receipt":receipt,"checkpoint":checkpoint(2054)})["receipt"],receipt)
                self.assertEqual(call({"operation":"timelapse-frame","receipt":prefix,"index":512})["record"],checkpoint(512))
                proc.stdin.close();self.assertEqual(proc.wait(timeout=5),0)
            root=A.folder(False);owner=A.timeline_owner(root);path=owner.path(receipt["sessionId"])
            self.assertGreater(path.stat().st_size,128000)
            with sqlite3.connect(path) as conn:self.assertEqual(conn.execute("SELECT count(*) FROM marks").fetchone()[0],2055)
            self.assertEqual(owner.status(prefix),receipt)
            self.assertEqual(owner.frame(receipt,0)["record"],checkpoint(0))
            self.assertEqual(owner.frame(receipt,2054)["record"],checkpoint(2054))
            with self.assertRaises(J.Refused):owner.append(prefix,checkpoint(2055))
            usage=collections.namedtuple("Usage","total used free")
            blocked=J.Journal(root,owner.validate,usage=lambda _:usage(10**10,10**10-100,100))
            with self.assertRaisesRegex(J.Refused,"DISK_RESERVE"):blocked.append(receipt,checkpoint(2055))
            self.assertEqual(owner.status(receipt),receipt)
            saved=A.run({"operation":"save","source":None,"document":document(receipt)})["entry"]
            reopened=A.run({"operation":"open","ref":saved["ref"]})["entry"]
            self.assertEqual(reopened["document"]["timelapse"],receipt)
            new=owner.append(receipt,checkpoint(2055))
            self.assertEqual(new["frameCount"],2056)
            self.assertEqual(owner.frame(receipt,2054)["record"],checkpoint(2054))
            self.assertEqual(owner.frame(new,2055)["record"],checkpoint(2055))
            self.assertEqual(owner.status(receipt),new)
            print(f"SOUL_TIMELAPSE_LONG_PASS 2056 ordered checkpoints/marks, {path.stat().st_size} bytes, {time.monotonic()-start:.2f}s, cold prefix + reserve + resume")

    def test_real_folder_mask_mark_pool_and_cold_read(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{"XDG_DATA_HOME":td}):
            record=checkpoint(0x112233)
            record["marks"].append(dict(checkpoint(0)["marks"][0],color="#000000"))
            frame=record["frames"][0]
            frame["layers"][0]["folderId"]="folder-1"
            frame["folders"]=[dict(id="folder-1",parentId="",opacity=100,blendMode="normal",maskRefs=[1])]
            result=A.run({"operation":"timelapse-start","checkpoint":record})
            self.assertTrue(result["ok"],result)
            receipt=result["receipt"];owner=A.timeline_owner(A.folder(False))
            self.assertEqual(owner.frame(receipt,0)["record"],record)
            legacy=dict(record,enabled=False)
            migrated=A.run({"operation":"timelapse-start","legacy":legacy,"checkpoint":record})
            self.assertTrue(migrated["ok"],migrated)
            self.assertEqual(owner.frame(migrated["receipt"],0)["record"],record)
            bad=json.loads(json.dumps(record));bad["frames"][0]["folders"][0]["maskRefs"]=[0]
            with self.assertRaises(A.Refused):A.timelapse_record(bad,single=True)

    def test_legacy_conversion_and_corruption_refusal(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{"XDG_DATA_HOME":td}):
            first,second=checkpoint(1),checkpoint(2)
            legacy={"version":1,"enabled":False,"paused":False,"marks":first["marks"]+second["marks"],"frames":[first["frames"][0],second["frames"][0]]}
            legacy["frames"][1]["layers"][0]["refs"]=[1]
            original=json.dumps(legacy)
            result=A.run({"operation":"timelapse-start","legacy":legacy,"checkpoint":checkpoint(3)})
            self.assertTrue(result["ok"],result)
            self.assertEqual(json.dumps(legacy),original)
            r=result["receipt"];owner=A.timeline_owner(A.folder(False))
            self.assertEqual(r["frameCount"],3)
            self.assertEqual(owner.frame(r,0)["record"],checkpoint(1))
            self.assertEqual(owner.frame(r,1)["record"],checkpoint(2))
            self.assertEqual(owner.frame(r,2)["record"],checkpoint(3))
            bad=dict(r,headSha256="a"*64)
            with self.assertRaises(J.Refused):owner.status(bad)
            path=owner.path(r["sessionId"])
            with sqlite3.connect(path) as conn:conn.execute("UPDATE frames SET body=? WHERE idx=0",(b"{}",))
            with self.assertRaisesRegex(J.Refused,"CORRUPT"):owner.frame(r,0)
            self.assertEqual(owner.frame(r,2)["record"],checkpoint(3))

if __name__=="__main__":unittest.main()
