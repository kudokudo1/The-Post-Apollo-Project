import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / "scripts/forest/cherry_text_file.py"

class CherryTextFile(unittest.TestCase):
    def call(self, url, **fields):
        p = subprocess.run([sys.executable, "-I", "-B", str(SCRIPT)],
                           input=json.dumps({"url":url, **fields})+"\n", text=True,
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

    def test_selection_identity(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root/"selected"
            directory.mkdir()
            path = directory/"text.txt"
            path.write_bytes(b"exact")
            receipt = self.call(path.as_uri(), action="inspect")
            self.assertTrue(receipt["ok"])
            self.assertNotIn("text", receipt)
            expected = receipt["identity"]
            self.assertEqual(self.call(path.as_uri(), action="read", identity=expected),
                             {"ok":True,"text":"exact"})
            alias = root/"alias"
            alias.symlink_to(directory, target_is_directory=True)
            self.assertFalse(self.call((alias/"text.txt").as_uri())["ok"])
            self.assertFalse(self.call((alias/"text.txt").as_uri(), action="inspect")["ok"])
            self.assertFalse(self.call(directory.as_uri()+"/../selected/text.txt")["ok"])
            other = directory/"other.txt"
            other.write_bytes(b"exact")
            self.assertFalse(self.call(other.as_uri(), action="read", identity=expected)["ok"])
            path.rename(directory/"retained.txt")
            path.write_bytes(b"exact")
            self.assertEqual(self.call(path.as_uri(), action="read", identity=expected),
                             {"ok":False,"code":"SELECTION_CHANGED"})
            expected = self.call(path.as_uri(), action="inspect")["identity"]
            path.write_bytes(b"changed!")
            self.assertFalse(self.call(path.as_uri(), action="read", identity=expected)["ok"])
            expected = self.call(path.as_uri(), action="inspect")["identity"]
            directory.rename(root/"old-directory")
            directory.mkdir()
            # Same file inode under replacement directory is still a different
            # selected path chain.
            os.link(root/"old-directory"/"text.txt", path)
            self.assertFalse(self.call(path.as_uri(), action="read", identity=expected)["ok"])

    def test_boundary(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"limit.md"
            text = "é"*2048
            path.write_bytes(text.encode("utf-8"))
            self.assertEqual(self.call(path.as_uri()), {"ok":True,"text":text})

if __name__ == "__main__":
    unittest.main()
