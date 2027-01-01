"""Bounded board-space affine selection on immutable raw RGBA tile receipts.

No full-page raster, no compositor readback, no alternate writer. Caller holds
the existing archive lock and publishes all returned layer receipts together.
"""
from bisect import bisect_right
from collections import defaultdict
from functools import lru_cache
import math
from PIL import Image
import cmyk_tile_store as Common
import rgba_tile_store as Rgba
from cmyk_print import need

MAX_RUNS = 32768
MAX_LAYERS = 8
MAX_WORK = 64_000_000
MAX_STAGED = 64 * 1024 * 1024
TILE = Common.TILE

def selection(w,h,runs,matrix):
    Common.geometry(w,h)
    need(type(runs) is list and 0 < len(runs) <= MAX_RUNS,"RGBA_AFFINE_SELECTION")
    rows=defaultdict(list); prior=(-1,-1); pixels=0
    for r in runs:
        need(type(r) is dict and set(r)=={"x","y","w"} and all(type(v) is int for v in r.values()),"RGBA_AFFINE_RUN")
        x,y,n=r["x"],r["y"],r["w"]
        need(0<=x<x+n<=w and 0<=y<h and (y>prior[0] or y==prior[0] and x>prior[1]),"RGBA_AFFINE_RUN")
        prior=(y,x+n);rows[y].append((x,x+n));pixels+=n
    need(pixels<=w*h,"RGBA_AFFINE_SELECTION")
    need(type(matrix) is dict and set(matrix)=={"a","b","c","d","tx","ty"} and all(type(v) in (int,float) and math.isfinite(v) for v in matrix.values()),"RGBA_AFFINE_MATRIX")
    a,b,c,d,tx,ty=(matrix[k] for k in ("a","b","c","d","tx","ty"))
    det=a*d-b*c
    need(max(abs(a),abs(b),abs(c),abs(d))<=512 and max(abs(tx),abs(ty))<=4_000_000 and abs(det)>=1e-8,"RGBA_AFFINE_MATRIX")
    x0=min(r["x"] for r in runs);x1=max(r["x"]+r["w"] for r in runs);y0=runs[0]["y"];y1=runs[-1]["y"]+1
    corners=[(a*x+c*y+tx,b*x+d*y+ty) for x,y in ((x0,y0),(x1,y0),(x1,y1),(x0,y1))]
    need(all(-.00001<=x<=w+.00001 and -.00001<=y<=h+.00001 for x,y in corners),"RGBA_AFFINE_OUTSIDE_PAGE")
    starts={y:[x for x,_ in spans] for y,spans in rows.items()}
    translation=a==d==1 and b==c==0 and tx==int(tx) and ty==int(ty)
    def inverse(x,y):
        xx=x+.5-tx;yy=y+.5-ty
        return math.floor((d*xx-c*yy)/det),math.floor((-b*xx+a*yy)/det)
    def contains(x,y):
        row=rows.get(y)
        if not row:return False
        i=bisect_right(starts[y],x)-1
        return i>=0 and x<row[i][1]
    if translation:
        output=[{"x":r["x"]+int(tx),"y":r["y"]+int(ty),"w":r["w"]} for r in runs]
    else:
        out_x0=max(0,math.floor(min(x for x,_ in corners)));out_x1=min(w,math.ceil(max(x for x,_ in corners)))
        out_y0=max(0,math.floor(min(y for _,y in corners)));out_y1=min(h,math.ceil(max(y for _,y in corners)))
        output=[]
        for y in range(out_y0,out_y1):
            start=None
            for x in range(out_x0,out_x1):
                inside=contains(*inverse(x,y))
                if inside and start is None:start=x
                if not inside and start is not None:
                    output.append({"x":start,"y":y,"w":x-start});start=None
                need(len(output)<=MAX_RUNS,"RGBA_AFFINE_OUTPUT_COMPLEXITY")
            if start is not None:output.append({"x":start,"y":y,"w":out_x1-start})
    need(0<len(output)<=MAX_RUNS,"RGBA_AFFINE_EMPTY_OR_COMPLEX")
    return output,inverse,translation

def tile_spans(runs,w):
    cols=(w+TILE-1)//TILE
    out=defaultdict(list)
    for r in runs:
        x,y,end=r["x"],r["y"],r["x"]+r["w"]
        while x<end:
            stop=min(end,(x//TILE+1)*TILE)
            out[y//TILE*cols+x//TILE].append((x,y,stop-x));x=stop
    return out

def transform_layers(store,w,h,rows,runs,matrix):
    """Compute every independent layer before admitting any new manifests."""
    Common.geometry(w,h)
    need(type(rows) is list and 1<=len(rows)<=MAX_LAYERS,"RGBA_AFFINE_LAYERS")
    ids=[]
    for row in rows:
        need(type(row) is dict and set(row)=={"id","basis"} and type(row["id"]) is str and 0<len(row["id"])<=128 and row["id"] not in ids,"RGBA_AFFINE_LAYER")
        ids.append(row["id"]);Rgba.validate_mark(row["basis"])
        need((row["basis"]["width"],row["basis"]["height"])==(w,h),"RGBA_AFFINE_LAYER_GEOMETRY")
    need(w*h*len(rows)<=Rgba.MAX_BOARD_PIXELS,"RGBA_AFFINE_BOARD_LIMIT")
    output,inverse,translation=selection(w,h,runs,matrix)
    cut=tile_spans(runs,w);put=tile_spans(output,w);affected=sorted(set(cut)|set(put))
    need((sum(r["w"] for r in runs)+sum(r["w"] for r in output))*len(rows)<=MAX_WORK,"RGBA_AFFINE_WORK_LIMIT")
    manifests=[store.manifest(row["basis"],True) for row in rows]
    cols=(w+TILE-1)//TILE;pending={};staged_bytes=0;results=[]
    def stage(kind,raw):
        nonlocal staged_bytes
        key=(kind,Common.sha(raw))
        if key not in pending:
            staged_bytes+=len(raw);need(staged_bytes<=MAX_STAGED,"RGBA_AFFINE_STAGING_LIMIT")
            pending[key]=raw
        return key[1]
    for row,base in zip(rows,manifests):
        # Always read from the immutable original, never from a partially cut
        # destination or another layer. Cache only a fixed number of raw tiles.
        m=dict(base,tiles=list(base["tiles"]))
        @lru_cache(maxsize=16)
        def raw(index):
            with store.tile(base,index) as im:return im.tobytes()
        def read_pixel(x,y):
            index=y//TILE*cols+x//TILE;ox,oy,tw,_=Common.dimensions(w,h,index)
            i=((y-oy)*tw+x-ox)*4
            return raw(index)[i:i+4]
        for index in affected:
            ox,oy,tw,th=Common.dimensions(w,h,index);before=raw(index)
            dst=bytearray(before)
            for x,y,n in cut.get(index,[]):
                i=((y-oy)*tw+x-ox)*4;dst[i:i+n*4]=bytes(n*4)
            overlay=bytearray(tw*th*4)
            for x,y,n in put.get(index,[]):
                i=((y-oy)*tw+x-ox)*4
                if translation:
                    sx,sy=inverse(x,y);end=sx+n
                    while sx<end:
                        stop=min(end,(sx//TILE+1)*TILE)
                        src=sy//TILE*cols+sx//TILE;ax,ay,aw,_=Common.dimensions(w,h,src)
                        j=((sy-ay)*aw+sx-ax)*4;count=(stop-sx)*4
                        overlay[i:i+count]=raw(src)[j:j+count];i+=count;sx=stop
                else:
                    for xx in range(x,x+n):
                        sx,sy=inverse(xx,y);overlay[i:i+4]=read_pixel(sx,sy);i+=4
            # Exact straight RGBA source-over on destination after the cut;
            # preserve transparent hidden bytes outside the explicit changes.
            with Image.frombytes("RGBA",(tw,th),bytes(dst)) as lower,Image.frombytes("RGBA",(tw,th),bytes(overlay)) as upper,Image.alpha_composite(lower,upper) as im:
                if im.tobytes()==before:continue
                data=Rgba.RgbaStore.encode(im);m["tiles"][index]=stage("png",data)
        raw.cache_clear()
        stage("manifest",Common.canon(m));results.append({"id":row["id"],"basis":row["basis"]["sha256"],"mark":store.mark(m)})
    store._admit([(kind,raw) for (kind,_),raw in pending.items()])
    paths={}
    for result in results:paths.update(store.paths(result["mark"]))
    return {"ok":True,"layers":results,"selectionRuns":output,"assetSources":paths}
