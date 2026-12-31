#!/usr/bin/python3
"""Only explicit regular local paths; never read certificate or key contents."""
import pathlib,sys,tempfile,unittest,os
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/"scripts/network"))
from enterprise_file_picker import validate
class TestLocalPath(unittest.TestCase):
    def test_regular_and_unicode(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td)/"π.pem";p.write_bytes(b"synthetic")
            self.assertEqual(validate(str(p)),str(p))
    def test_refusals(self):
        with tempfile.TemporaryDirectory() as td:
            r=pathlib.Path(td);p=r/"data.pem";p.write_bytes(b"x")
            link=r/"alias";link.symlink_to(p);fifo=r/"fifo";os.mkfifo(fifo)
            empty=r/"empty";empty.touch();big=r/"big";big.touch();os.truncate(big,16*1024*1024+1)
            for q in (link,fifo,r,empty,big):
                with self.assertRaises((ValueError,OSError)):validate(str(q))
        for p in ("https://example.invalid/a","relative","/x/../a","/"):
            with self.assertRaises(ValueError):validate(p)
if __name__=="__main__":unittest.main()
