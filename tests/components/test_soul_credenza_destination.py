"""Exact first-party directory witness and atomic new-file publication; synthetic only."""
import base64,json,os,subprocess,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_export as e

class CredenzaDestination(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.root=Path(self.temp.name)
        self.folder=self.root/"chosen";self.folder.mkdir()
        self.meta={"format":"png","width":2,"height":2,"dpi":96,"paper":"#123456","name":"Fixture","background":"paper","target":None}
        self.tile={"x":0,"y":0,"width":2,"height":2,"rgba":base64.b64encode(bytes([255,0,0,128,0,0,0,0]*2)).decode()}
    def tearDown(self):self.temp.cleanup()
    def dest(self,name="art.png",folder=None):
        p=folder or self.folder;s=p.stat()
        return {"folder":str(p),"parent":[str(s.st_dev),str(s.st_ino)],"name":name}
    def execute(self,meta):
        stream="\n".join(json.dumps(v) for v in (meta,self.tile,{"end":True}))+"\n"
        result=subprocess.run([sys.executable,"-B",str(ROOT/"scripts/soul/canvas_export.py")],input=stream,text=True,capture_output=True)
        return result.returncode,json.loads(result.stdout)
    def test_real_worker_new_and_known_save(self):
        d=self.dest();code,r=self.execute({**self.meta,"destination":d})
        self.assertEqual(code,0,r);self.assertTrue(r["ok"])
        image=self.folder/"art.png"
        with Image.open(image) as decoded:
            self.assertEqual(decoded.getpixel((1,0)),(18,52,86,255))
        receipt=r["fileTarget"];self.assertEqual(receipt["parent"],d["parent"])
        code,r2=self.execute({**self.meta,"target":receipt});self.assertEqual(code,0,r2)
        self.assertEqual(r2["fileTarget"]["path"],str(image))
        exact=image.read_bytes()
        code,r3=self.execute({**self.meta,"destination":d})
        self.assertNotEqual(code,0);self.assertIn("EXISTS",r3["reason"]);self.assertEqual(image.read_bytes(),exact)
        code,r4=self.execute(self.meta)
        self.assertNotEqual(code,0);self.assertEqual(r4["reason"],"CREDENZA_DESTINATION_REQUIRED")
    def test_refuses_stale_moved_symlink_and_bad_names(self):
        d=self.dest()
        moved=self.root/"moved";self.folder.rename(moved);self.folder.mkdir()
        for bad in (d,{**self.dest(),"name":"../x.png"},{**self.dest(),"name":"bad.jpg"},
                    {**self.dest(),"name":"bad\\x.png"},{**self.dest(),"parent":["0","0"]}):
            code,r=self.execute({**self.meta,"destination":bad});self.assertNotEqual(code,0,r)
        link=self.root/"alias";link.symlink_to(moved,target_is_directory=True)
        code,r=self.execute({**self.meta,"destination":self.dest(folder=link)})
        self.assertNotEqual(code,0);self.assertFalse(list(moved.iterdir()))
        self.assertFalse(list(self.folder.iterdir()))
    def test_collision_and_directory_replacement_during_encoding(self):
        d=self.dest();actual=e.encoded_image
        with Image.new("RGBA",(2,2)) as image:
            def race(meta,picture,out):
                actual(meta,picture,out);(self.folder/d["name"]).write_bytes(b"external")
            with patch.object(e,"encoded_image",race),self.assertRaises(e.Refused):
                e.write_new_selected(d,self.meta,image)
            self.assertEqual((self.folder/d["name"]).read_bytes(),b"external")
            self.assertFalse(list(self.folder.glob(".soul-export-*")))
            moved=self.root/"moved"
            def relocate(meta,picture,out):
                actual(meta,picture,out);self.folder.rename(moved);self.folder.mkdir()
            d=self.dest("after.png")
            with patch.object(e,"encoded_image",relocate),self.assertRaises(e.Refused):
                e.write_new_selected(d,self.meta,image)
            self.assertFalse((moved/"after.png").exists())
            self.assertFalse((self.folder/"after.png").exists())
            self.assertFalse(list(moved.glob(".soul-export-*")))

if __name__=="__main__":unittest.main()
