import base64
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import unittest
import zlib

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/forest/cherry_attachment_media.py"

def png():
    def chunk(kind, data):
        return struct.pack(">I", len(data))+kind+data+struct.pack(">I", zlib.crc32(kind+data))
    return (b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB",1,1,8,2,0,0,0))
            +chunk(b"IDAT", zlib.compress(b"\x00\xff\x00\x00"))+chunk(b"IEND", b""))

class CherryMedia(unittest.TestCase):
    def call(self, kind, raw):
        request = {"kind":kind,"data":base64.b64encode(raw).decode("ascii")}
        p = subprocess.run([sys.executable,"-I","-B",str(SCRIPT)], input=json.dumps(request)+"\n",
                           text=True,capture_output=True,timeout=8)
        result=json.loads(p.stdout)
        self.assertEqual(p.returncode, 0 if result["ok"] else 1)
        return result

    def test_static_svg_and_png(self):
        vector=b'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><rect width="20" height="20" fill="#f00"/></svg>'
        for kind,raw,mime in [("svg",vector,"image/svg+xml"),("png",png(),"image/png")]:
            with self.subTest(kind=kind):
                result=self.call(kind,raw)
                self.assertTrue(result["ok"])
                self.assertEqual(result["mime"],mime)
                self.assertEqual(base64.b64decode(result["data"]),raw)
                self.assertEqual(result["source_sha256"],hashlib.sha256(raw).hexdigest())
                self.assertEqual(result["preview_sha256"],result["source_sha256"])

    def test_refuse_active_or_unbounded_media(self):
        root=b'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">'
        for raw in [root+b'<script>bad()</script></svg>',
                    root+b'<image href="https://example.invalid/x"/></svg>',
                    root+b'<rect width="10" height="10" fill="url(https://example.invalid/x)"/></svg>',
                    b'<!DOCTYPE svg>'+root+b'</svg>',
                    root+b'<animate attributeName="x"/></svg>',
                    b'x'*(2*1024*1024+1)]:
            result=self.call("svg",raw)
            self.assertEqual(result,{"ok":False,"code":"MEDIA_NOT_ADMITTED"})
        self.assertFalse(self.call("svg",png())["ok"])
        self.assertFalse(self.call("png",b"not an image")["ok"])
        self.assertFalse(self.call("pdf",b"%PDF")["ok"])

if __name__=="__main__":
    unittest.main()
