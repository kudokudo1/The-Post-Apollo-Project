"""Real LCMS proof and actual separated TIFF, no embedded test profile."""
import io
import time
import os
from pathlib import Path
import sys
import json
import base64
import subprocess
from unittest.mock import patch
import tempfile
import unittest
from PIL import Image,ImageCms
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import cmyk_print as P


class PrintCmykTest(unittest.TestCase):
    def setUp(self):
        profile=Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc"))
        self.assertTrue(profile.is_file(),"install system Ghostscript CMYK profile for real ICC test")
        self.icc=profile.read_bytes()
    def test_actual_channels_proof_patch_and_tiff(self):
        raw,png=P.create(12,10,300,self.icc,(160,20,70,45))
        pixels,embedded=P.decode(raw,P.sha(self.icc))
        self.assertEqual(embedded,self.icc)
        self.assertEqual(pixels.getpixel((1,1)),(160,20,70,45))
        # Little CMS creates an sRGB profile with a current timestamp; the
        # stored display proof must not inherit that generated ICC payload.
        time.sleep(1.1)
        self.assertEqual(png,P.proof_png(pixels,self.icc))
        with Image.open(io.BytesIO(png)) as preview:
            t=ImageCms.buildTransformFromOpenProfiles(ImageCms.getOpenProfile(io.BytesIO(self.icc)),ImageCms.createProfile("sRGB"),"CMYK","RGB",renderingIntent=1)
            expected=ImageCms.applyTransform(pixels,t)
            self.assertEqual(preview.mode,"RGB")
            self.assertEqual(preview.info.get("srgb"),1)
            self.assertNotIn("icc_profile",preview.info)
            self.assertEqual(preview.tobytes(),expected.tobytes())
        changed,proof=P.patch(raw,P.sha(self.icc),300,(3,2,5,6),(1,135,255,2))
        result,_=P.decode(changed,P.sha(self.icc))
        self.assertEqual(result.getpixel((4,3)),(1,135,255,2))
        self.assertEqual(result.getpixel((0,0)),(160,20,70,45))
        self.assertEqual(pixels.getpixel((4,3)),(160,20,70,45))
        self.assertNotEqual(png,proof)
        with tempfile.TemporaryDirectory() as td:
            path=Path(td)/"actual.tiff"
            self.assertEqual(P.write_new(path,changed,P.sha(self.icc)),"actual.tiff")
            self.assertEqual(path.read_bytes(),changed)
            with Image.open(path) as im:
                self.assertEqual(im.mode,"CMYK");self.assertEqual(im.info["icc_profile"],self.icc)
                self.assertEqual(im.info["dpi"],(300.0,300.0));self.assertEqual(im.getpixel((4,3)),(1,135,255,2))
            with self.assertRaises(P.Refused):P.write_new(path,raw,P.sha(self.icc))
            self.assertEqual(path.read_bytes(),changed)
    def test_existing_archive_owner_cold_proof_patch_and_exact_source(self):
        import canvas_archive as archive
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{"XDG_DATA_HOME":td}):
            def call(req):
                process=subprocess.run([sys.executable,"-B",archive.__file__],input=json.dumps(req)+"\n",text=True,capture_output=True,check=True)
                return json.loads(process.stdout)
            raw,png=P.create(12,10,300,self.icc,(25,50,75,100))
            created=archive.admit_print_pair(raw,png,300);mark=created["image"]
            layer={"id":"layer-1","name":"CMYK","visible":True,"opacity":100,"content":[mark]}
            doc={"version":2,"name":"Print","x":0,"y":0,"width":12,"height":10,"worldWidth":64,"worldHeight":64,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":300,"colorExpression":"CMYK","unit":"px","project":1,"paperColor":None},"content":[],"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2}
            saved=call({"operation":"save","source":None,"document":doc});self.assertTrue(saved["ok"],saved)
            opened=call({"operation":"open","ref":saved["entry"]["ref"]});self.assertEqual(opened["entry"]["document"],doc)
            self.assertIn(mark["sha256"],opened["assetSources"])
            patched=call({"operation":"patch-print-cmyk","image":mark,"rect":[2,2,4,4],"ink":[20,40,60,80]});self.assertTrue(patched["ok"],patched)
            nextmark=patched["image"]
            self.assertEqual(mark["cmyk"]["profileSha256"],nextmark["cmyk"]["profileSha256"])
            self.assertNotEqual(mark["cmyk"]["sourceSha256"],nextmark["cmyk"]["sourceSha256"])
            root=archive.folder(False)
            a,_=P.decode(archive.read_print_source(root,mark));b,_=P.decode(archive.read_print_source(root,nextmark))
            self.assertEqual(a.getpixel((3,3)),(25,50,75,100));self.assertEqual(b.getpixel((3,3)),(20,40,60,80))
            same=dict(doc,layers=[dict(layer,content=[nextmark])])
            nextsaved=call({"operation":"save","source":saved["entry"]["ref"],"document":same});self.assertTrue(nextsaved["ok"],nextsaved)
            self.assertEqual(nextsaved["entry"]["ref"]["id"],saved["entry"]["ref"]["id"])
            self.assertEqual(call({"operation":"open","ref":nextsaved["entry"]["ref"]})["entry"]["document"],same)
            for bad in (dict(same,layers=[dict(layer,opacity=70)]),dict(same,layers=[layer,dict(layer,id="layer-2")],nextLayerId=3),dict(same,metadata=dict(same["metadata"],colorExpression="RGB")),dict(same,width=11),dict(same,layers=[dict(layer,content=[dict(mark,cmyk=dict(mark["cmyk"],dpi=96))])])):
                self.assertFalse(call({"operation":"save","source":None,"document":bad})["ok"])
            wrong=bytearray(archive.read_print_source(root,nextmark));wrong[-1]^=1
            path=archive.asset_folder(root,False)/(nextmark["cmyk"]["sourceSha256"]+".tiff")
            path.write_bytes(wrong)
            self.assertFalse(call({"operation":"open","ref":nextsaved["entry"]["ref"]})["ok"])
    def test_exact_native_alpha_coverage_on_opaque_separations(self):
        raw,_=P.create(12,10,300,self.icc,(40,80,120,160))
        # 0, 128, 255 coverage; uncovered source stays exactly unchanged.
        changed,proof=P.coverage_patch(raw,P.sha(self.icc),300,(2,2,3,1),(200,160,120,80),bytes([0,128,255]))
        pixels,_=P.decode(changed)
        self.assertEqual(pixels.getpixel((2,2)),(40,80,120,160))
        self.assertEqual(pixels.getpixel((3,2)),(120,120,120,120))
        self.assertEqual(pixels.getpixel((4,2)),(200,160,120,80))
        self.assertEqual(pixels.getpixel((5,2)),(40,80,120,160))
        with self.assertRaises(P.Refused):P.coverage_patch(raw,P.sha(self.icc),300,(2,2,3,1),(200,160,120,80),bytes([255]))
        import canvas_archive as archive
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{"XDG_DATA_HOME":td}):
            original,png=P.create(12,10,300,self.icc,(40,80,120,160))
            created=archive.admit_print_pair(original,png,300)
            processed=archive.run({"operation":"stroke-print-cmyk","image":created["image"],"rect":[2,2,3,1],"ink":[200,160,120,80],"coverage":base64.b64encode(bytes([0,128,255])).decode()})
            newer,_=P.decode(archive.read_print_source(archive.folder(False),processed["image"]))
            self.assertEqual(newer.tobytes(),pixels.tobytes())
    def test_refuse_rgb_wrong_profile_bad_channels_rect_and_limits(self):
        wrong=ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
        with self.assertRaises(P.Refused):P.create(12,10,300,wrong,(0,0,0,0))
        with self.assertRaises(P.Refused):P.create(12,10,300,self.icc,(256,0,0,0))
        with self.assertRaises(P.Refused):P.create(8192,8192,300,self.icc,(0,0,0,0))
        original,_=P.create(12,10,300,self.icc,(0,0,0,0))
        with self.assertRaises(P.Refused):P.patch(original,"0"*64,300,(0,0,1,1),(0,0,0,0))
        with self.assertRaises(P.Refused):P.patch(original,P.sha(self.icc),300,(11,9,2,2),(0,0,0,0))
        out=io.BytesIO();Image.new("RGB",(12,10)).save(out,format="TIFF",icc_profile=wrong)
        with self.assertRaises(P.Refused):P.decode(out.getvalue())


if __name__=="__main__":
    unittest.main()
