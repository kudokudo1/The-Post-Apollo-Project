import datetime
import importlib.util
import pathlib
import unittest
import shutil
SCRIPT=pathlib.Path(__file__).resolve().parents[2]/"scripts/soul/astroterm_preview.py"
spec=importlib.util.spec_from_file_location("astroterm_preview",SCRIPT)
owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)

class AstroGuideTest(unittest.TestCase):
    def test_exact_vt_positions(self):
        sample="\x1b[2;3H∙\x1b[2C●\x1b[3;4H•"
        self.assertEqual(owner.frame(sample.encode()),[[round(2.5/96,5),round(1.5/48,5),1],[round(3.5/96,5),round(2.5/48,5),2],[round(5.5/96,5),round(1.5/48,5),4]])
        for lat,lon,utc in [(91,0,"2026-12-30T00:00:00"),(0,0,"bad")]:
            with self.assertRaises(ValueError):owner.sample(lat,lon,utc)
    @unittest.skipUnless(shutil.which("astroterm"),"local AstroTerm executable not installed")
    def test_actual_local_source(self):
        a=owner.sample(0,0,"2026-12-30T00:00:00")
        self.assertGreater(len(a),100)
        for _ in range(4):self.assertEqual(a,owner.sample(0,0,"2026-12-30T00:00:00"))
        self.assertNotEqual(a,owner.sample(40,-75,"2026-12-30T03:00:00"))
        live=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
        self.assertGreater(len(owner.sample(0,0,live)),100)
if __name__=="__main__":unittest.main()
