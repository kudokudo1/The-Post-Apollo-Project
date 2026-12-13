import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/forest/cherry_text_file.py"

class CherryTextFile(unittest.TestCase):
    def call(self, url):
        p = subprocess.run([sys.executable, "-I", "-B", str(SCRIPT)],
                           input=json.dumps({"url":url})+"\n", text=True,
                           capture_output=True, timeout=5)
        result = json.loads(p.stdout)
        self.assertEqual(p.returncode, 0 if result["ok"] else 1)
        return result

    def test_exact_text(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"space ü.txt"
            raw = "\ufeffFirst\r\n第二\nLast\r"
            path.write_bytes(raw.encode("utf-8"))
            self.assertEqual(self.call(path.as_uri()), {"ok":True,"text":raw})

    def test_refusals(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name, data in [("large.txt", b"x"*4097), ("invalid.txt", b"\xff"),
                               ("control.txt", b"a\x00b"), ("image.svg", b"<svg/>")]:
                path = root/name
                path.write_bytes(data)
                self.assertFalse(self.call(path.as_uri())["ok"])
            target = root/"safe.txt"
            target.write_text("hello")
            link = root/"link.txt"
            link.symlink_to(target)
            self.assertFalse(self.call(link.as_uri())["ok"])
            fifo = root/"fifo.txt"
            os.mkfifo(fifo)
            self.assertFalse(self.call(fifo.as_uri())["ok"])
            directory = root/"directory.txt"
            directory.mkdir()
            self.assertFalse(self.call(directory.as_uri())["ok"])
            self.assertFalse(self.call(target.as_uri()+"?x=1")["ok"])
            self.assertFalse(self.call("https://example.invalid/a.txt")["ok"])

    def test_boundary(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"limit.md"
            text = "é"*2048
            path.write_bytes(text.encode("utf-8"))
            self.assertEqual(self.call(path.as_uri()), {"ok":True,"text":text})

if __name__ == "__main__":
    unittest.main()
