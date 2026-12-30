import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT=Path(__file__).resolve().parents[2]/"scripts/soul/canvas_archive.py"


class CanvasArchiveTest(unittest.TestCase):
    def test_roundtrip_cas_copy_and_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            env=dict(os.environ,XDG_DATA_HOME=td)
            def call(req):
                proc=subprocess.run([sys.executable,"-B",str(SCRIPT)],input=json.dumps(req)+"\n",
                                    text=True,capture_output=True,env=env,check=True)
                return json.loads(proc.stdout)
            doc={"version":1,"name":"Sky","x":20,"y":30,"size":120,"worldWidth":960,"worldHeight":720,
                 "camera":{"x":10.25,"y":11.5,"zoom":1.25},"content":[]}
            self.assertEqual(call({"operation":"list"})["entries"],[])
            self.assertFalse((Path(td)/"post-apollo").exists())
            first=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertEqual(first["document"],doc)
            self.assertEqual(call({"operation":"open","ref":first["ref"]})["entry"],first)
            doc["name"]="Updated"
            second=call({"operation":"save","source":first["ref"],"document":doc})["entry"]
            self.assertEqual(second["ref"]["id"],first["ref"]["id"])
            self.assertEqual(second["ref"]["revision"],2)
            self.assertEqual(call({"operation":"save","source":first["ref"],"document":doc})["reason"],"STALE_DOCUMENT")
            self.assertEqual(call({"operation":"open","ref":first["ref"]})["reason"],"STALE_DOCUMENT")
            copy=call({"operation":"save","source":None,"document":doc})["entry"]
            self.assertNotEqual(copy["ref"]["id"],second["ref"]["id"])
            self.assertEqual(len(call({"operation":"list"})["entries"]),2)
            bad=dict(doc,content=[{"type":"unknown"}])
            self.assertEqual(call({"operation":"save","source":None,"document":bad})["reason"],"CONTENT_NOT_SUPPORTED")
            rect=dict(doc,version=2,width=2480,height=3508,worldWidth=8000,worldHeight=8000,metadata={"dpi":300,"unit":"in","colorExpression":"CMYK","project":3,"paperColor":"#f5e8d0"})
            del rect["size"]
            typed=call({"operation":"save","source":None,"document":rect})["entry"]
            self.assertEqual(call({"operation":"open","ref":typed["ref"]})["entry"]["document"],rect)
            for bad in (dict(rect,metadata=dict(rect["metadata"],dpi=0)),dict(rect,metadata=dict(rect["metadata"],paperColor="blue"))):
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])
            root=Path(td)/"post-apollo/soul/canvases"
            (root/("a"*32+".json")).symlink_to(root/(copy["ref"]["id"]+".json"))
            self.assertFalse(call({"operation":"list"})["ok"])
            self.assertEqual(call({"operation":"open","ref":copy["ref"]})["entry"],copy)


if __name__=="__main__":
    unittest.main()
