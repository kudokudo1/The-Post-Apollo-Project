import datetime
import importlib.util
import pathlib
import unittest
import shutil
import sys
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/"scripts/soul"))
SCRIPT=pathlib.Path(__file__).resolve().parents[2]/"scripts/soul/astroterm_preview.py"
spec=importlib.util.spec_from_file_location("astroterm_preview",SCRIPT)
owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)

class AstroGuideTest(unittest.TestCase):
    def test_exact_vt_positions(self):
        sample="\x1b[2;3H∙\x1b[2C●\x1b[3;4H•"
        self.assertEqual(owner.frame(sample.encode()),[[round(2.5/96,5),round(1.5/48,5),1],[round(3.5/96,5),round(2.5/48,5),2],[round(5.5/96,5),round(1.5/48,5),4]])
        for lat,lon,utc in [(91,0,"2026-12-30T00:00:00"),(0,0,"bad")]:
            with self.assertRaises(ValueError):owner.sample(lat,lon,utc)
    def test_body_cells_and_overwrite(self):
        text="\x1b[2;3H☉\x1b[3;4H🌖\x1b[3;6H•\x1b[4;8H♀\x1b[4;8H \x1b[5;6H♃\x1b[6;6H♃"
        r=owner.frame(text.encode(),include_bodies=True)
        self.assertEqual(r["stars"],[[round(5.5/96,5),round(2.5/48,5),2]])
        self.assertEqual(r["bodies"],[[round(2.5/96,5),round(1.5/48,5),"sun","☉"],[round(4/96,5),round(2.5/48,5),"moon","🌖"]])
        self.assertIsNone(owner.apparent_arcseconds("sun","2100-01-01T00:00:00"))
        self.assertGreater(owner.apparent_arcseconds("sun","2026-12-30T12:00:00"),1800)
        self.assertNotEqual(owner.apparent_arcseconds("venus","2026-12-30T12:00:00"),owner.apparent_arcseconds("venus","2027-06-30T12:00:00"))
    @unittest.skipUnless(shutil.which("astroterm"),"local AstroTerm executable not installed")
    def test_real_body_positions(self):
        a=owner.sample(0,0,"2026-12-30T12:00:00",True)
        sun=next(p for p in a["bodies"] if p[2]=="sun")
        self.assertEqual(sun[3],"☉")
        self.assertGreater(sun[4],1800)
        b=owner.sample(0,30,"2026-12-30T12:00:00",True)
        self.assertNotEqual(sun[:2],next(p for p in b["bodies"] if p[2]=="sun")[:2])
    @unittest.skipUnless(shutil.which("astroterm"),"local AstroTerm executable not installed")
    def test_actual_local_source(self):
        a=owner.sample(0,0,"2026-12-30T00:00:00")
        self.assertGreater(len(a),100)
        for _ in range(4):self.assertEqual(a,owner.sample(0,0,"2026-12-30T00:00:00"))
        self.assertNotEqual(a,owner.sample(40,-75,"2026-12-30T03:00:00"))
        live=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
        self.assertGreater(len(owner.sample(0,0,live)),100)
if __name__=="__main__":unittest.main()
