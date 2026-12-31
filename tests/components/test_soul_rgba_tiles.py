"""Actual guarded owner, A4 immutable lossless RGBA tile revisions."""
import base64, copy, os, tempfile, sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
import rgba_tile_store as RGBA
from cmyk_print import Refused

with tempfile.TemporaryDirectory() as tmp:
    os.environ["XDG_DATA_HOME"]=tmp
    w,h=2480,3508
    def patch(basis,rect,rgba):
        return owner.run({"operation":"patch-rgba-tiled","basis":basis,"width":w,"height":h,"rect":rect,"rgba":base64.b64encode(rgba).decode()})
    rect=[1278,1790,4,4]
    a=patch(None,rect,bytes((229,19,45,128))*16)["mark"]
    assert len(a["tiles"])==140
    b=patch(a,rect,bytes((37,79,163,73))*16)["mark"]
    assert sum(x!=y for x,y in zip(a["tiles"],b["tiles"]))==4
    store=RGBA.RgbaStore(owner.asset_folder(owner.folder(False),False))
    ma,mb=store.manifest(a),store.manifest(b)
    for x,y in ((1279,1791),(1280,1791),(1279,1792),(1280,1792)):
        i=y//256*10+x//256
        with store.tile(ma,i) as tile:assert tile.getpixel((x%256,y%256))==(229,19,45,128)
        with store.tile(mb,i) as tile:assert tile.getpixel((x%256,y%256))==(37,79,163,73)
    assert patch(b,rect,bytes((37,79,163,73))*16)["mark"]==b
    forged=copy.deepcopy(b);forged["tiles"][0]["x"]=1
    for basis,region,pixels in ((forged,rect,bytes(64)),(b,[0,0,513,1],bytes(2052)),(b,rect,bytes(63))):
        try:patch(basis,region,pixels)
        except (Refused,owner.Refused):pass
        else:raise AssertionError("invalid input admitted")
    # Masked patch does not re-encode untouched source pixels from lossy
    # premultiplied display reads.
    c=store.patch(a,rect,bytes((1,2,3,255))*16,bytes([255]+[0]*15))
    mc=store.manifest(c)
    with store.tile(mc,69) as tile: pass
    i=1790//256*10+1278//256
    with store.tile(mc,i) as tile:
        assert tile.getpixel((1278%256,1790%256))==(1,2,3,255)
        assert tile.getpixel((1279%256,1790%256))==(229,19,45,128)
    # Original immutable tile remains readable after another logical edit.
    assert store.manifest(a)==ma
print("SOUL_RGBA_TILES_PASS A4 exact 4-tile seams, preserved straight alpha, immutable revisions, malformed refusal")
