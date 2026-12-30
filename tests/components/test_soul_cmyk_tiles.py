"""Actual A4 tile ownership/delta retention, exact native streamed TIFF."""
import base64
import ctypes as C
import ctypes.util
import io
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from PIL import Image

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as Owner
import cmyk_print as Print
import cmyk_tile_store as Tiles

class PrintTiles(unittest.TestCase):
    def setUp(self):
        self.icc=Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc")).read_bytes()

    def test_a4_owner_delta_stream_and_cold(self):
        with tempfile.TemporaryDirectory() as d,patch.dict(os.environ,{"XDG_DATA_HOME":d}):
            init=Owner.create_tiled_print(2480,3508,300,self.icc,(0,0,0,0),True)
            original=init["image"]
            self.assertEqual(len(original["cmyk"]["tileProofs"]),140)
            self.assertEqual(len(init["assetSources"]),4)
            rec=Owner.run({"operation":"stroke-print-cmyk","image":original,"rect":[254,254,4,4],"ink":[200,50,25,100],"coverage":base64.b64encode(bytes([128]*16)).decode()})
            root=Owner.folder(False);store=Tiles.TileStore(Owner.asset_folder(root,False))
            old,_=store.open_image(original);new,_=store.open_image(rec["image"])
            before=store.manifest(old,True);after=store.manifest(new,True)
            self.assertEqual(sum(a!=b for a,b in zip(before["tiles"],after["tiles"])),4)
            self.assertEqual(store.tile(before,0),bytes(256*256*5))
            def pixel(x,y,m=after):
                idx=y//256*10+x//256;ox,oy,w,h=Tiles.dimensions(2480,3508,idx)
                at=((y-oy)*w+x-ox)*5
                return tuple(store.tile(m,idx)[at:at+5])
            self.assertEqual(pixel(255,255),(200,50,25,100,128))
            self.assertEqual(pixel(256,256),(200,50,25,100,128))
            self.assertEqual(pixel(200,200),(0,0,0,0,0))
            proof=Image.open(io.BytesIO(store.proof_tile(new,0)))
            self.assertEqual(proof.getpixel((255,255))[3],128)
            self.assertEqual(proof.getpixel((255,255))[:3],Print.proof(Image.new("CMYK",(1,1),(200,50,25,100)),self.icc).getpixel((0,0)))
            # Real output from the existing owner export route. The picker is
            # isolated; independent native libtiff validates the streamed data.
            path=Path(d)/"a4.tiff"
            with patch.object(Owner,"choose_print_file",return_value=path):
                self.assertTrue(Owner.run({"operation":"export-print-cmyk","image":rec["image"],"name":"A4"})["ok"])
            self.assertGreater(path.stat().st_size,2480*3508*5)
            lib=C.CDLL(C.util.find_library("tiff"));lib.TIFFOpen.restype=C.c_void_p;lib.TIFFOpen.argtypes=[C.c_char_p,C.c_char_p]
            lib.TIFFClose.argtypes=[C.c_void_p];lib.TIFFGetField.argtypes=[C.c_void_p,C.c_uint32];lib.TIFFGetField.restype=C.c_int
            lib.TIFFReadScanline.argtypes=[C.c_void_p,C.c_void_p,C.c_uint32,C.c_uint16];lib.TIFFReadScanline.restype=C.c_int
            handle=lib.TIFFOpen(os.fsencode(path),b"r");self.assertTrue(handle)
            try:
                size=C.c_uint32();self.assertEqual(lib.TIFFGetField(handle,256,C.byref(size)),1);self.assertEqual(size.value,2480)
                self.assertEqual(lib.TIFFGetField(handle,257,C.byref(size)),1);self.assertEqual(size.value,3508)
                profile=C.c_void_p();self.assertEqual(lib.TIFFGetField(handle,34675,C.byref(size),C.byref(profile)),1);self.assertEqual(C.string_at(profile,size.value),self.icc)
                samples=C.c_uint16();extras=C.POINTER(C.c_uint16)()
                self.assertEqual(lib.TIFFGetField(handle,338,C.byref(samples),C.byref(extras)),1);self.assertEqual((samples.value,extras[0]),(1,2))
                row=(C.c_ubyte*(2480*5))()
                for y in (255,256,3507):
                    self.assertEqual(lib.TIFFReadScanline(handle,row,y,0),1)
                    for x in (0,255,256,2479):self.assertEqual(tuple(row[x*5:x*5+5]),pixel(x,y))
            finally:lib.TIFFClose(handle)
            flattened=Path(d)/"opaque.tif";store.export(new,flattened,True)
            with Image.open(flattened) as image:
                self.assertEqual(image.mode,"CMYK");self.assertEqual(image.info["icc_profile"],self.icc);self.assertEqual(image.info["dpi"],(300.0,300.0))
                self.assertEqual(image.getpixel((255,255)),(100,25,13,50))
            layer={"id":"layer-1","name":"A4","visible":True,"opacity":100,"content":[rec["image"]]}
            doc={"version":2,"name":"A4","x":0,"y":0,"width":2480,"height":3508,"worldWidth":3000,"worldHeight":4000,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":300,"colorExpression":"CMYK","unit":"px","project":1,"paperColor":None},"layers":[layer],"selectedLayerId":"layer-1","nextLayerId":2,"content":[]}
            saved=Owner.run({"operation":"save","source":None,"document":doc})
            reopened=Owner.run({"operation":"open","ref":saved["entry"]["ref"]})
            self.assertEqual(reopened["entry"]["document"],doc);self.assertEqual(reopened["assetSources"],rec["assetSources"])
            self.assertEqual(store.open_image(original)[0],old) # history still pinned

    def test_a4_tiled_normal_stack_incremental_and_separated_export(self):
        with tempfile.TemporaryDirectory() as d,patch.dict(os.environ,{"XDG_DATA_HOME":d}):
            base=Owner.create_tiled_print(2480,3508,300,self.icc,(0,0,0,0),True)["image"]
            base=Owner.run({"operation":"stroke-print-cmyk","image":base,"rect":[254,254,4,4],"ink":[100,0,0,10],"coverage":base64.b64encode(bytes([128]*16)).decode()})["image"]
            rows=[{"id":"layer-1","image":base,"visible":True,"opacity":100}]
            def edit(rows,action,id,value,previous=None):
                return Owner.run({"operation":"edit-print-stack","layers":json.loads(json.dumps(rows)),"action":action,"id":id,"value":value,"previous":previous})
            added=edit(rows,"add","layer-2",None)
            root=Owner.folder(False);store=Tiles.TileStore(Owner.asset_folder(root,False))
            # Spy on exact tile compositor: no unaffected page tile is
            # recomposed in the existing owner transaction.
            visits=[];original=Tiles.TileStore.compose_tile
            def traced(owner,rows,matrices,idx):
                visits.append(idx);return original(owner,rows,matrices,idx)
            with patch.object(Tiles.TileStore,"compose_tile",traced):
                painted=edit(added["layers"],"stroke","layer-2",{"rect":[254,254,4,4],"ink":[0,200,0,90],"coverage":base64.b64encode(bytes([128]*16)).decode()},added["composite"])
            self.assertEqual(set(visits),{0,1,10,11})
            self.assertLessEqual(len(visits),4)
            half=edit(painted["layers"],"opacity","layer-2",50,painted["composite"])
            receipt,_=store.open_image(half["composite"]);m=store.manifest(receipt,True)
            n=64*255+128*(255-64)
            expected=tuple((v*64*255+b*128*(255-64)+n//2)//n for v,b in zip((0,200,0,90),(100,0,0,10)))+((n+127)//255,)
            for x,y in ((255,255),(256,256)):
                idx=y//256*10+x//256;ox,oy,w,h=Tiles.dimensions(2480,3508,idx);offset=((y-oy)*w+x-ox)*5
                self.assertEqual(tuple(store.tile(m,idx)[offset:offset+5]),expected)
            self.assertEqual(half["layers"][0]["image"],base)
            # Exact current composite—not individual RGB proofs or a source
            # layer—is the real separated streaming output.
            path=Path(d)/"tiled-stack.tiff"
            with patch.object(Owner,"choose_print_file",return_value=path):
                self.assertTrue(Owner.run({"operation":"export-print-cmyk","image":half["composite"],"name":"Stacked A4"})["ok"])
            lib=C.CDLL(C.util.find_library("tiff"));lib.TIFFOpen.restype=C.c_void_p;lib.TIFFOpen.argtypes=[C.c_char_p,C.c_char_p]
            lib.TIFFClose.argtypes=[C.c_void_p];lib.TIFFReadScanline.argtypes=[C.c_void_p,C.c_void_p,C.c_uint32,C.c_uint16];lib.TIFFReadScanline.restype=C.c_int
            handle=lib.TIFFOpen(os.fsencode(path),b"r");self.assertTrue(handle)
            try:
                row=(C.c_ubyte*(2480*5))();self.assertEqual(lib.TIFFReadScanline(handle,row,256,0),1)
                self.assertEqual(tuple(row[256*5:257*5]),expected)
            finally:lib.TIFFClose(handle)
            layers=[{"id":l["id"],"name":l["id"],"visible":l["visible"],"opacity":l["opacity"],"content":[l["image"]]} for l in half["layers"]]
            doc={"version":2,"name":"Stacked A4","x":0,"y":0,"width":2480,"height":3508,"worldWidth":3000,"worldHeight":4000,"camera":{"x":0,"y":0,"zoom":1},"metadata":{"dpi":300,"colorExpression":"CMYK","unit":"px","project":1,"paperColor":None},"layers":layers,"selectedLayerId":"layer-2","nextLayerId":3,"content":[],"printComposite":half["composite"]}
            saved=Owner.run({"operation":"save","source":None,"document":doc})
            self.assertEqual(Owner.run({"operation":"open","ref":saved["entry"]["ref"]})["entry"]["document"],doc)
            # Prior receipt must bind exact input rows, not an arbitrary
            # composite. Cold persistence independently refuses a forged
            # content-addressed stack manifest despite valid source planes.
            with self.assertRaises(ValueError):edit(half["layers"],"opacity","layer-2",25,added["composite"])
            inputs,_=Owner.tile_stack_inputs(store,half["layers"])
            wrong,_=store.open_image(added["composite"])
            forged={"version":1,"layers":inputs,"composite":wrong};raw=Tiles.canon(forged);store._admit([("stack",raw)])
            wrong_image,paths=store.image_record(wrong,stack_digest=Tiles.sha(raw))
            with self.assertRaises(ValueError):Owner.run({"operation":"save","source":None,"document":dict(doc,printComposite=wrong_image)})

    def test_many_edit_manifests_delta_retained_no_destructive_gc(self):
        with tempfile.TemporaryDirectory() as d:
            store=Tiles.TileStore(d,True)
            initial=store.create(2480,3508,300,self.icc);history=[initial]
            for i in range(90):
                next=store.patch(history[-1],[1260,1790,1,1],[i+1,0,0,0],bytes([255]))
                history.append(next)
            first=store.manifest(initial,True);last=store.manifest(history[-1],True)
            self.assertEqual(sum(a!=b for a,b in zip(first["tiles"],last["tiles"])),1)
            for receipt in history[::10]:store.manifest(receipt,True)
            self.assertLess(sum(p.stat().st_size for p in store.root.iterdir()),2_000_000)
            self.assertEqual(len(list(store.root.glob("*.manifest"))),91)
            self.assertEqual(len(list(store.root.glob("*.icc"))),1)
            with self.assertRaises(ValueError):store.create(8192,8192,300,self.icc)
            with self.assertRaises(ValueError):store.patch(history[-1],[2480,0,1,1],(0,0,0,0),bytes([255]))
            poisoned=store.root/(last["tiles"][0]+".tile");poisoned.write_bytes(b"corrupt")
            with self.assertRaises(ValueError):store.manifest(initial,True)

if __name__=="__main__":unittest.main()
