"""Exact multi-layer A4 affine against real immutable guarded RGBA tile store."""
import os,tempfile,sys,copy,time
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
from rgba_tile_store import RgbaStore
from rgba_sparse_affine import transform_layers
from cmyk_print import Refused
from PIL import Image
with tempfile.TemporaryDirectory() as tmp:
    os.environ["XDG_DATA_HOME"]=tmp
    root=owner.folder(True); w,h=2480,3508
    def run(store):
        a=store.create(w,h);b=store.create(w,h)
        # two exact colors cross a source tile boundary and move to another
        # tile; unselected source and destination remain distinct.
        a=store.patch(a,[1278,1790,4,4],bytes((229,19,45,128))*16)
        a=store.patch(a,[1275,1789,1,1],bytes((77,88,99,0)))
        a=store.patch(a,[300,400,2,2],bytes((44,55,66,109))*4)
        b=store.patch(b,[1284,1791,2,2],bytes((13,23,211,73))*4)
        b=store.patch(b,[1540,2047,1,1],bytes((9,19,29,255)))
        b=store.patch(b,[500,600,2,2],bytes((90,12,231,161))*4)
        rows=[{"id":"a","basis":a},{"id":"b","basis":b}]
        def px(mark,x,y):
            m=store.manifest(mark,False);i=y//256*10+x//256
            with store.tile(m,i) as im:return im.getpixel((x%256,y%256))
        runs=[{"x":1277,"y":y,"w":12} for y in range(1789,1795)]
        translate={"a":1,"b":0,"c":0,"d":1,"tx":256,"ty":256}
        q=transform_layers(store,w,h,rows,runs,translate);aa,bb=[v["mark"] for v in q["layers"]]
        assert [v["basis"] for v in q["layers"]]==[a["sha256"],b["sha256"]]
        assert px(aa,1534,2046)==(229,19,45,128) and px(aa,1278,1790)==(0,0,0,0)
        assert px(aa,1275,1789)==(77,88,99,0),px(aa,1275,1789)
        assert px(bb,1541,2048)==(13,23,211,73) and px(bb,1284,1791)==(0,0,0,0)
        # destination source-over with actual raw alpha, not replacement
        with Image.new("RGBA",(1,1),(9,19,29,255)) as lower,Image.new("RGBA",(1,1),(13,23,211,73)) as upper,Image.alpha_composite(lower,upper) as expected:
            assert px(bb,1540,2047)==expected.getpixel((0,0)),px(bb,1540,2047)
        assert px(a,1278,1790)==(229,19,45,128) and px(b,1284,1791)==(13,23,211,73)
        assert q["selectionRuns"]==[dict(r,x=r["x"]+256,y=r["y"]+256) for r in runs]
        # 90 degree pivot, both selected layer receipts and all source pixels.
        rotation={"a":0,"b":1,"c":-1,"d":0,"tx":3075,"ty":511}
        r=transform_layers(store,w,h,rows,runs,rotation);ra,rb=[v["mark"] for v in r["layers"]]
        assert px(ra,1284,1789)==(229,19,45,128)
        assert px(rb,1283,1795)==(13,23,211,73)
        count=len(list(store.root.iterdir()))
        for badrows,badruns,badmatrix in (([rows[0],rows[0]],runs,translate),(rows,runs,dict(translate,tx=9999)),(rows,[runs[0],runs[0]],translate),(rows,runs,dict(translate,a=0)),([rows[0],{"id":"forged","basis":dict(b,sha256="0"*64)}],runs,translate)):
            try:transform_layers(store,w,h,badrows,badruns,badmatrix)
            except (Refused,OSError):pass
            else:raise AssertionError("malformed transaction accepted")
        assert len(list(store.root.iterdir()))==count
        # Whole A4 width and more than 512 pixels tall: source remains sparse,
        # no whole-page pixel buffer required (translation fast path).
        big=[{"x":100,"y":y,"w":2100} for y in range(100,900)]
        started=time.monotonic()
        # Production transformer must never create a whole-page image. This
        # witness rejects any attempted temporary above one 256px tile.
        real_frombytes=Image.frombytes
        def bounded(mode,size,*args,**kwargs):
            assert max(size)<=256,size
            return real_frombytes(mode,size,*args,**kwargs)
        Image.frombytes=bounded
        try:wide=transform_layers(store,w,h,rows,big,dict(translate,tx=100,ty=100))
        finally:Image.frombytes=real_frombytes
        wa,wb=[v["mark"] for v in wide["layers"]]
        assert px(wa,400,500)==(44,55,66,109) and px(wa,300,400)==(0,0,0,0)
        assert px(wb,600,700)==(90,12,231,161) and px(wb,500,600)==(0,0,0,0)
        assert px(wa,1278,1790)==(229,19,45,128)
        assert px(a,300,400)==(44,55,66,109)
        print("SOUL_RGBA_SPARSE_AFFINE_PASS",len(big),"runs",round(time.monotonic()-started,2),"seconds")
    owner.tile_owner(root,run,True,RgbaStore)
