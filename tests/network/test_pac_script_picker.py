#!/usr/bin/python3
"""Local file source admission only; no PAC execution or fetching."""
import pathlib,sys,tempfile,unittest,os
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/"scripts/network"))
from pac_script_picker import read_script,MAX_BYTES

class Picker(unittest.TestCase):
    def test_exact_unicode_and_crlf(self):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)/"fixture.pac";raw="function FindProxyForURL() {\r\n return \"DIRECT\";\r\n} // π\r\n".encode("utf-8");p.write_bytes(raw)
            self.assertEqual(read_script(str(p)),{"ok":True,"script":raw.decode(),"bytes":len(raw)})
    def test_bounds_and_invalid_text(self):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)/"fixture.pac";p.write_bytes(b"x"*MAX_BYTES);self.assertEqual(read_script(str(p))["bytes"],MAX_BYTES)
            for raw in (b"x"*(MAX_BYTES+1),b"\xff",b"x\x00"):
                p.write_bytes(raw)
                with self.assertRaises((ValueError,UnicodeError)):read_script(str(p))
    def test_refuse_symlinks_directory_and_fifo(self):
        with tempfile.TemporaryDirectory() as d:
            root=pathlib.Path(d);p=root/"fixture.pac";p.write_text("local only");link=root/"link.pac";link.symlink_to(p)
            alias=root/"alias";alias.symlink_to(root,target_is_directory=True)
            fifo=root/"fifo.pac";os.mkfifo(fifo)
            for path in (link,alias/"fixture.pac",root,fifo):
                with self.assertRaises((ValueError,OSError)):read_script(str(path))
    def test_refuse_nonlocal_or_traversal(self):
        for path in ("https://example.invalid/a.pac","relative.pac","/x/../other.pac","/"):
            with self.assertRaises(ValueError):read_script(path)
if __name__=="__main__":unittest.main()
