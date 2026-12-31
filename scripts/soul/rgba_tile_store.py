#!/usr/bin/python3
"""Ordinary RGB(A) raster tiles owned by the existing canvas archive.

The PNG tile is the actual lossless straight RGBA source, not a proof of a
different color space. Reuse the guarded immutable blob admission/lock
pattern of CMYK; no independent writer or implicit garbage collection.
"""
import io
import json
import os
from pathlib import Path
import warnings
from PIL import Image
from PIL.PngImagePlugin import PngInfo
import cmyk_tile_store as Common
from cmyk_print import need, Refused

TILE=Common.TILE
MAX_PAGE_PIXELS=Common.MAX_PAGE_PIXELS
MAX_LAYERS=32
MAX_BOARD_PIXELS=128_000_000
MAX_PATCH=512
MAX_TILE_PNG=512*1024

class RgbaStore(Common.TileStore):
    def __init__(self,asset_root,create=False):
        parent=Path(asset_root);self._secure_dir(parent)
        self.root=parent/"rgba-tiles-v1"
        if create and not self.root.exists():self.root.mkdir(mode=0o700)
        self._secure_dir(self.root)

    @staticmethod
    def encode(im):
        need(im.mode=="RGBA" and 1<=im.width<=TILE and 1<=im.height<=TILE,"RGBA_TILE_GEOMETRY")
        out=io.BytesIO();meta=PngInfo();meta.add(b"sRGB",bytes([0]));im.save(out,format="PNG",pnginfo=meta,icc_profile=None)
        raw=out.getvalue();need(len(raw)<=MAX_TILE_PNG,"RGBA_TILE_BYTES")
        return raw

    @staticmethod
    def decode(raw,w,h):
        with warnings.catch_warnings():
            warnings.simplefilter("error",Image.DecompressionBombWarning)
            with Image.open(io.BytesIO(raw),formats=("PNG",)) as im:
                need(im.mode=="RGBA" and im.size==(w,h) and getattr(im,"n_frames",1)==1,"RGBA_TILE_GEOMETRY")
                im.load();return im.copy()

    def mark(self,m):
        return {"kind":"rgba-tiled","version":1,"sha256":Common.sha(Common.canon(m)),"width":m["width"],"height":m["height"],
                "tiles":[dict(zip(("x","y","width","height"),Common.dimensions(m["width"],m["height"],i)),sha256=d) for i,d in enumerate(m["tiles"])]}

    def create(self,w,h):
        Common.geometry(w,h)
        m={"version":1,"width":w,"height":h,"tileSize":TILE,"tiles":[]}
        unique={}
        for i in range(((w+TILE-1)//TILE)*((h+TILE-1)//TILE)):
            _,_,tw,th=Common.dimensions(w,h,i)
            if (tw,th) not in unique:
                with Image.new("RGBA",(tw,th)) as im:unique[(tw,th)]=self.encode(im)
            m["tiles"].append(Common.sha(unique[(tw,th)]))
        self._admit([("png",v) for v in unique.values()]+[("manifest",Common.canon(m))])
        return self.mark(m)

    def manifest(self,mark,verify=True):
        validate_mark(mark)
        raw=self._read(mark["sha256"],"manifest",Common.MAX_MANIFEST)
        try:m=json.loads(raw)
        except (ValueError,UnicodeError):raise Refused("RGBA_TILE_MANIFEST") from None
        need(type(m) is dict and set(m)=={"version","width","height","tileSize","tiles"} and type(m["version"]) is int and m["version"]==1 and m["tileSize"]==TILE and Common.canon(m)==raw,"RGBA_TILE_MANIFEST")
        Common.geometry(m["width"],m["height"])
        need(type(m["tiles"]) is list and all(isinstance(d,str) and Common.DIGEST.fullmatch(d) for d in m["tiles"]) and self.mark(m)==mark,"RGBA_TILE_RECEIPT")
        if verify:
            seen=set()
            for i,d in enumerate(m["tiles"]):
                _,_,w,h=Common.dimensions(m["width"],m["height"],i);key=(d,w,h)
                if key not in seen:
                    with self.tile(m,i):pass
                    seen.add(key)
        return m

    def tile(self,m,i):
        _,_,w,h=Common.dimensions(m["width"],m["height"],i)
        return self.decode(self._read(m["tiles"][i],"png",MAX_TILE_PNG),w,h)

    def paths(self,mark):
        self.manifest(mark,True)
        return {t["sha256"]:self._path(t["sha256"],"png").as_uri() for t in mark["tiles"]}

    def patch(self,mark,rect,rgba,mask=None):
        m=self.manifest(mark,True)
        need(type(rect) in (list,tuple) and len(rect)==4 and all(type(x) is int for x in rect),"RGBA_TILE_RECT")
        x,y,w,h=rect
        need(0<=x and 0<=y and 1<=w<=MAX_PATCH and 1<=h<=MAX_PATCH and x+w<=m["width"] and y+h<=m["height"],"RGBA_TILE_RECT")
        need(type(rgba) is bytes and len(rgba)==w*h*4,"RGBA_TILE_PIXELS")
        need(mask is None or type(mask) is bytes and len(mask)==w*h and all(v in (0,255) for v in mask),"RGBA_TILE_MASK")
        cols=(m["width"]+TILE-1)//TILE;changed=[]
        with Image.frombytes("RGBA",(w,h),rgba) as patch:
            for ty in range(y//TILE,(y+h-1)//TILE+1):
                for tx in range(x//TILE,(x+w-1)//TILE+1):
                    i=ty*cols+tx;ox,oy,tw,th=Common.dimensions(m["width"],m["height"],i)
                    left,top,right,bottom=max(x,ox),max(y,oy),min(x+w,ox+tw),min(y+h,oy+th)
                    with self.tile(m,i) as tile,patch.crop((left-x,top-y,right-x,bottom-y)) as part:
                        before=tile.tobytes()
                        if mask is None:tile.paste(part,(left-ox,top-oy))
                        else:
                            with Image.frombytes('L',(w,h),mask) as coverage,coverage.crop((left-x,top-y,right-x,bottom-y)) as changed_mask:
                                tile.paste(part,(left-ox,top-oy),changed_mask)
                        if tile.tobytes()==before:continue
                        raw=self.encode(tile);m["tiles"][i]=Common.sha(raw);changed.append(("png",raw))
        if changed:self._admit(changed+[("manifest",Common.canon(m))])
        return self.mark(m)


def validate_mark(mark):
    need(type(mark) is dict and set(mark)=={"kind","version","sha256","width","height","tiles"} and mark["kind"]=="rgba-tiled" and type(mark["version"]) is int and mark["version"]==1 and type(mark["sha256"]) is str and Common.DIGEST.fullmatch(mark["sha256"]),"RGBA_TILE_RECEIPT")
    w,h=mark["width"],mark["height"];Common.geometry(w,h)
    entries=mark["tiles"];need(type(entries) is list and len(entries)==((w+TILE-1)//TILE)*((h+TILE-1)//TILE),"RGBA_TILE_RECEIPT")
    for i,t in enumerate(entries):
        need(type(t) is dict and set(t)=={"sha256","x","y","width","height"} and type(t["sha256"]) is str and Common.DIGEST.fullmatch(t["sha256"]) and all(type(t[k]) is int for k in ("x","y","width","height")) and tuple(t[k] for k in ("x","y","width","height"))==Common.dimensions(w,h,i),"RGBA_TILE_RECEIPT")
    return mark
