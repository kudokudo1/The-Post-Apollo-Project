#!/usr/bin/python3
"""Immutable tiled CMYK8 + independent straight alpha under the canvas owner.

This source engine does not install a new writer or mutate an existing canvas.
Callers hold the existing canvas archive owner lock while admitting manifests.
A manifest is a stable snapshot: all referenced blobs remain immutable. No GC.
"""
import hashlib
import io
import json
import os
from pathlib import Path
import re
import stat
import struct
import tempfile
import zlib

import cmyk_print as Print

TILE=256
MAX_PAGE_PIXELS=16_000_000
MAX_SIDE=8192
MAX_FILES=32768
MAX_STORAGE=512*1024*1024
MAX_STACK_LAYERS=8
MAX_STACK_PIXELS=64_000_000
MAX_MANIFEST=512*1024
MAX_TILE_BYTES=TILE*TILE*5+4096
DIGEST=re.compile(r"^[a-f0-9]{64}$")

def need(ok,reason):Print.need(ok,reason)
def sha(data):return hashlib.sha256(data).hexdigest()
def canon(value):return json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=True).encode("ascii")
def geometry(w,h):need(type(w) is int and type(h) is int and 1<=w<=MAX_SIDE and 1<=h<=MAX_SIDE and w*h<=MAX_PAGE_PIXELS,"PRINT_TILE_PAGE_LIMIT")
def dimensions(w,h,idx):
    cols=(w+TILE-1)//TILE;rows=(h+TILE-1)//TILE
    need(type(idx) is int and 0<=idx<cols*rows,"PRINT_TILE_INDEX")
    x=(idx%cols)*TILE;y=(idx//cols)*TILE
    return x,y,min(TILE,w-x),min(TILE,h-y)

def encode_tile(w,h,raw):
    need(type(raw) is bytes and 1<=w<=TILE and 1<=h<=TILE and len(raw)==w*h*5,"PRINT_TILE_PIXELS")
    return b"PCT1"+struct.pack("<HH",w,h)+zlib.compress(raw,6)

def decode_tile(data,w,h):
    need(type(data) is bytes and 8<len(data)<=MAX_TILE_BYTES and data[:4]==b"PCT1" and struct.unpack("<HH",data[4:8])==(w,h),"PRINT_TILE_HEADER")
    n=w*h*5;decoder=zlib.decompressobj()
    try:raw=decoder.decompress(data[8:],n+1)
    except zlib.error:raise Print.Refused("PRINT_TILE_COMPRESSION") from None
    need(len(raw)==n and decoder.eof and not decoder.unconsumed_tail and not decoder.unused_data,"PRINT_TILE_COMPRESSION")
    return raw

def pixel_ink(raw,offset):return tuple(raw[offset:offset+4])
def paint_pixel(dest,s,ink,erase):
    """Integer straight source-over, or destination-out; preserve hidden ink."""
    d=dest[4]
    if not s:return dest
    if erase:return dest[:4]+bytes([(d*(255-s)+127)//255])
    n=s*255+d*(255-s)
    return bytes([(a*s*255+b*d*(255-s)+n//2)//n for a,b in zip(ink,dest[:4])]+[(n+127)//255])

class TileStore:
    def __init__(self,asset_root,create=False):
        parent=Path(asset_root)
        self._secure_dir(parent)
        self.root=parent/"print-tiles-v1"
        if create and not self.root.exists():self.root.mkdir(mode=0o700)
        self._secure_dir(self.root)

    @staticmethod
    def _secure_dir(path):
        st=path.lstat()
        need(stat.S_ISDIR(st.st_mode) and st.st_uid==os.getuid() and not st.st_mode&0o022,"UNSAFE_PRINT_TILE_STORAGE")

    def _path(self,digest,kind):
        need(isinstance(digest,str) and DIGEST.fullmatch(digest) and kind in ("icc","tile","manifest","png","stack"),"PRINT_TILE_ID")
        return self.root/(digest+"."+kind)

    def _read(self,digest,kind,limit):
        path=self._path(digest,kind);fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW)
        try:
            st=os.fstat(fd)
            need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and 0<st.st_size<=limit,"PRINT_TILE_STORAGE")
            with os.fdopen(fd,"rb",closefd=False) as f:data=f.read(limit+1)
            need(len(data)==st.st_size and sha(data)==digest,"PRINT_TILE_DIGEST")
            return data
        finally:os.close(fd)

    def _admit(self,blobs):
        """One bounded content-addressed batch; caller holds archive lock."""
        pending={}
        for kind,data in blobs:
            digest=sha(data);path=self._path(digest,kind)
            if path.exists() or path.is_symlink():self._read(digest,kind,len(data))
            else:pending[path]=data
        entries=list(self.root.iterdir())
        for path in entries:
            st=path.lstat()
            need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid(),"UNSAFE_PRINT_TILE_STORAGE")
        need(len(entries)+len(pending)<=MAX_FILES and sum(p.lstat().st_size for p in entries)+sum(len(v) for v in pending.values())<=MAX_STORAGE,"PRINT_TILE_STORAGE_LIMIT")
        # Manifest is last in batch; interrupted immutable tiles are safe,
        # not a partially published source. Never overwrite any old revision.
        for path,data in sorted(pending.items(),key=lambda p:{"manifest":1,"stack":2}.get(p[0].suffix.lstrip("."),0)):
            fd,tmp=tempfile.mkstemp(prefix=".tile-",dir=self.root)
            try:
                with os.fdopen(fd,"wb") as f:f.write(data);f.flush();os.fsync(f.fileno())
                os.link(tmp,path,follow_symlinks=False)
            finally:os.unlink(tmp)
        fd=os.open(self.root,os.O_DIRECTORY|os.O_NOFOLLOW)
        try:os.fsync(fd)
        finally:os.close(fd)

    def _receipt(self,manifest):
        return {"version":1,"manifestSha256":sha(canon(manifest)),"width":manifest["width"],"height":manifest["height"],"dpi":manifest["dpi"],"profileSha256":manifest["profileSha256"]}

    def create(self,w,h,dpi,icc,ink=(0,0,0,0),alpha=0):
        geometry(w,h);Print.valid_dpi(dpi);ink=Print.channels(ink);Print.profile(icc)
        need(type(alpha) is int and 0<=alpha<=255,"PRINT_TILE_ALPHA")
        manifest={"version":1,"width":w,"height":h,"dpi":dpi,"profileSha256":sha(icc),"tileSize":TILE,"tiles":[]}
        unique={}
        for idx in range(((w+TILE-1)//TILE)*((h+TILE-1)//TILE)):
            _,_,tw,th=dimensions(w,h,idx)
            key=(tw,th)
            if key not in unique:unique[key]=encode_tile(tw,th,bytes(ink+(alpha,))*tw*th)
            manifest["tiles"].append(sha(unique[key]))
        self._admit([("icc",icc)]+[("tile",b) for b in unique.values()]+[("manifest",canon(manifest))])
        return self._receipt(manifest)

    def manifest(self,receipt,verify=False):
        need(type(receipt) is dict and set(receipt)=={"version","manifestSha256","width","height","dpi","profileSha256"} and type(receipt["version"]) is int and receipt["version"]==1,"PRINT_TILE_RECEIPT")
        raw=self._read(receipt["manifestSha256"],"manifest",MAX_MANIFEST)
        try:m=json.loads(raw)
        except (ValueError,UnicodeError):raise Print.Refused("PRINT_TILE_MANIFEST") from None
        need(type(m) is dict and set(m)=={"version","width","height","dpi","profileSha256","tileSize","tiles"} and type(m["version"]) is int and m["version"]==1 and type(m["tileSize"]) is int and m["tileSize"]==TILE and canon(m)==raw,"PRINT_TILE_MANIFEST")
        geometry(m["width"],m["height"]);Print.valid_dpi(m["dpi"])
        need(self._receipt(m)==receipt and type(m["tiles"]) is list and len(m["tiles"])==((m["width"]+TILE-1)//TILE)*((m["height"]+TILE-1)//TILE),"PRINT_TILE_RECEIPT")
        need(all(isinstance(v,str) and DIGEST.fullmatch(v) for v in m["tiles"]),"PRINT_TILE_ID")
        Print.profile(self.profile(m))
        if verify:
            seen=set()
            for i,digest in enumerate(m["tiles"]):
                _,_,w,h=dimensions(m["width"],m["height"],i)
                key=(digest,w,h)
                if key not in seen:self.tile(m,i);seen.add(key)
        return m

    def profile(self,m):return self._read(m["profileSha256"],"icc",Print.MAX_PROFILE)

    def tile(self,m,idx):
        _,_,w,h=dimensions(m["width"],m["height"],idx)
        return decode_tile(self._read(m["tiles"][idx],"tile",MAX_TILE_BYTES),w,h)

    def patch(self,receipt,rect,ink,coverage,erase=False):
        m=self.manifest(receipt)
        need(type(rect) in (tuple,list) and len(rect)==4 and all(type(v) is int for v in rect),"PRINT_TILE_RECT")
        x,y,w,h=rect
        need(0<=x and 0<=y and 1<=w<=512 and 1<=h<=512 and x+w<=m["width"] and y+h<=m["height"],"PRINT_TILE_RECT")
        need(type(coverage) is bytes and len(coverage)==w*h and type(erase) is bool,"PRINT_TILE_COVERAGE")
        if erase:need(ink is None,"PRINT_TILE_ERASE")
        else:ink=Print.channels(ink)
        cols=(m["width"]+TILE-1)//TILE;changed=[]
        for ty in range(y//TILE,(y+h-1)//TILE+1):
            for tx in range(x//TILE,(x+w-1)//TILE+1):
                idx=ty*cols+tx;ox,oy,tw,th=dimensions(m["width"],m["height"],idx)
                old=self.tile(m,idx);out=bytearray(old)
                for py in range(max(y,oy),min(y+h,oy+th)):
                    for px in range(max(x,ox),min(x+w,ox+tw)):
                        s=coverage[(py-y)*w+px-x]
                        if not s:continue
                        at=((py-oy)*tw+px-ox)*5;out[at:at+5]=paint_pixel(old[at:at+5],s,ink,erase)
                if old==out:continue
                blob=encode_tile(tw,th,bytes(out));m["tiles"][idx]=sha(blob);changed.append(("tile",blob))
        if changed:self._admit(changed+[("manifest",canon(m))])
        return self._receipt(m)

    def proof_tile(self,receipt,idx):
        from PIL import Image
        m=self.manifest(receipt);_,_,tw,th=dimensions(m["width"],m["height"],idx);raw=self.tile(m,idx)
        pixels=bytearray(tw*th*4)
        for i in range(4):pixels[i::4]=raw[i::5]
        with Image.frombytes("CMYK",(tw,th),bytes(pixels)) as cmyk,Image.frombytes("L",(tw,th),raw[4::5]) as alpha:
            return Print.transparent_proof(cmyk,self.profile(m),alpha)

    def stack_inputs(self,rows):
        need(type(rows) is list and 1<=len(rows)<=MAX_STACK_LAYERS,"PRINT_TILE_STACK_LIMIT")
        manifests=[];ids=set();basis=None
        for row in rows:
            need(type(row) is dict and set(row)=={"id","receipt","visible","opacity"} and type(row["id"]) is str and re.fullmatch(r"layer-[1-9][0-9]{0,8}",row["id"]) and row["id"] not in ids,"PRINT_TILE_STACK_LAYER")
            need(type(row["visible"]) is bool and type(row["opacity"]) is int and 0<=row["opacity"]<=100,"PRINT_TILE_STACK_OPACITY");ids.add(row["id"])
            m=self.manifest(row["receipt"],verify=True)
            sig=(m["width"],m["height"],m["dpi"],m["profileSha256"])
            if basis is None:
                basis=sig;need(m["width"]*m["height"]*len(rows)<=MAX_STACK_PIXELS,"PRINT_TILE_STACK_LIMIT")
            need(sig==basis,"PRINT_TILE_STACK_PROFILE_OR_GEOMETRY")
            manifests.append(m)
        return manifests

    @staticmethod
    def tile_signature(rows,manifests,idx):
        return tuple((m["tiles"][idx],r["opacity"]) for r,m in zip(rows,manifests) if r["visible"] and r["opacity"])

    def compose_tile(self,rows,manifests,idx):
        """Normal straight channel source-over; one tile working set."""
        _,_,w,h=dimensions(manifests[0]["width"],manifests[0]["height"],idx)
        accum=bytearray(w*h*5);populated=False
        for row,m in zip(rows,manifests):
            opacity=row["opacity"]
            if not row["visible"] or not opacity:continue
            raw=self.tile(m,idx);alpha=raw[4::5]
            if not any(alpha):continue
            if opacity==100 and min(alpha)==255:
                accum[:]=raw;populated=True;continue
            if not populated:
                accum[:]=raw
                if opacity!=100:accum[4::5]=bytes((v*opacity+50)//100 for v in alpha)
                populated=True;continue
            for j,a in enumerate(alpha):
                s=(a*opacity+50)//100
                if not s:continue
                at=j*5;accum[at:at+5]=paint_pixel(bytes(accum[at:at+5]),s,raw[at:at+4],False)
        return bytes(accum)

    def stack_record(self,digest,expected_rows=None):
        raw=self._read(digest,"stack",MAX_MANIFEST)
        try:entry=json.loads(raw)
        except (ValueError,UnicodeError):raise Print.Refused("PRINT_TILE_STACK_RECEIPT") from None
        need(type(entry) is dict and set(entry)=={"version","layers","composite"} and type(entry["version"]) is int and entry["version"]==1 and canon(entry)==raw,"PRINT_TILE_STACK_RECEIPT")
        if expected_rows is not None:need(entry["layers"]==expected_rows,"PRINT_TILE_STACK_BASIS_CHANGED")
        matrices=self.stack_inputs(entry["layers"]);composite=self.manifest(entry["composite"],verify=True)
        need((composite["width"],composite["height"],composite["dpi"],composite["profileSha256"])==tuple(matrices[0][k] for k in ("width","height","dpi","profileSha256")),"PRINT_TILE_STACK_PROFILE_OR_GEOMETRY")
        return entry,matrices,composite

    def compose_stack(self,rows,previous=None):
        matrices=self.stack_inputs(rows);base=matrices[0]
        previous_entry=previous_inputs=previous_result=None
        if previous is not None:
            previous_entry,previous_inputs,previous_result=self.stack_record(previous)
            need(tuple(previous_result[k] for k in ("width","height","dpi","profileSha256"))==tuple(base[k] for k in ("width","height","dpi","profileSha256")),"PRINT_TILE_STACK_PROFILE_OR_GEOMETRY")
        composite={k:base[k] for k in ("version","width","height","dpi","profileSha256","tileSize")};composite["tiles"]=[]
        blobs=[];cache={}
        for idx in range(len(base["tiles"])):
            _,_,w,h=dimensions(base["width"],base["height"],idx);signature=self.tile_signature(rows,matrices,idx)
            key=(w,h,signature)
            if previous_entry is not None and signature==self.tile_signature(previous_entry["layers"],previous_inputs,idx):
                output=previous_result["tiles"][idx]
            elif key in cache:output=cache[key]
            else:
                blob=encode_tile(w,h,self.compose_tile(rows,matrices,idx));output=sha(blob);blobs.append(("tile",blob));cache[key]=output
            composite["tiles"].append(output)
        receipt=self._receipt(composite)
        entry={"version":1,"layers":rows,"composite":receipt};stack_digest=sha(canon(entry))
        self._admit(blobs+[("manifest",canon(composite)),("stack",canon(entry))])
        return receipt,stack_digest

    def verify_stack(self,digest,rows,receipt):
        """Cold verification independently recomputes each unique input tile
        arrangement and compares actual straight channel/alpha bytes."""
        entry,matrices,composite=self.stack_record(digest,rows)
        need(entry["composite"]==receipt,"PRINT_TILE_STACK_COMPOSITE_CHANGED")
        checked=set()
        for idx in range(len(composite["tiles"])):
            _,_,w,h=dimensions(composite["width"],composite["height"],idx)
            key=(w,h,self.tile_signature(rows,matrices,idx),composite["tiles"][idx])
            if key not in checked:
                need(self.compose_tile(rows,matrices,idx)==self.tile(composite,idx),"PRINT_TILE_STACK_COMPOSITE_MISMATCH")
                checked.add(key)

    def image_record(self,receipt,admit=True,stack_digest=None):
        """Exact manifest plus derived per-tile ICC proof receipts. No full
        page PNG is created or retained. Asset paths are owner-returned only."""
        from PIL import Image,ImageCms
        m=self.manifest(receipt,verify=True);icc=self.profile(m);transform=Print.profile(icc)
        unique={};tiles=[];blobs=[]
        for idx,digest in enumerate(m["tiles"]):
            x,y,tw,th=dimensions(m["width"],m["height"],idx)
            key=(digest,tw,th)
            if key not in unique:
                raw=self.tile(m,idx);pixels=bytearray(tw*th*4)
                for i in range(4):pixels[i::4]=raw[i::5]
                from PIL.PngImagePlugin import PngInfo
                with Image.frombytes("CMYK",(tw,th),bytes(pixels)) as cmyk,Image.frombytes("L",(tw,th),raw[4::5]) as alpha,ImageCms.applyTransform(cmyk,transform) as proof:
                    proof.putalpha(alpha);out=io.BytesIO();meta=PngInfo();meta.add(b"sRGB",bytes([Print.INTENT]));proof.save(out,format="PNG",icc_profile=None,pnginfo=meta)
                png=out.getvalue();unique[key]=sha(png);blobs.append(("png",png))
            tiles.append({"sha256":unique[key],"x":x,"y":y,"width":tw,"height":th})
        if admit:self._admit(blobs)
        else:
            for kind,png in blobs:self._read(sha(png),kind,len(png))
        record={"kind":"image","sha256":receipt["manifestSha256"],"width":m["width"],"height":m["height"],"cmyk":{"version":3,"sourceSha256":receipt["manifestSha256"],"profileSha256":m["profileSha256"],"profileName":Print.profile_label(icc),"dpi":m["dpi"],"tileProofs":tiles}}
        if stack_digest is not None:record["cmyk"]["stackSha256"]=stack_digest
        return record,{v["sha256"]:self._path(v["sha256"],"png").as_uri() for v in tiles}

    def open_image(self,record):
        """Read-only cold validation. Compare decoded ICC proof samples,
        not encoder-version-specific PNG compression bytes."""
        from PIL import Image,ImageCms
        q=record["cmyk"];receipt={"version":1,"manifestSha256":q["sourceSha256"],"width":record["width"],"height":record["height"],"dpi":q["dpi"],"profileSha256":q["profileSha256"]}
        m=self.manifest(receipt,verify=True);icc=self.profile(m);transform=Print.profile(icc)
        need(record["sha256"]==receipt["manifestSha256"] and Print.profile_label(icc)==q["profileName"] and len(q["tileProofs"])==len(m["tiles"]),"PRINT_TILE_PROOF_MISMATCH")
        checked=set();paths={}
        for i,t in enumerate(q["tileProofs"]):
            x,y,w,h=dimensions(m["width"],m["height"],i)
            need((t["x"],t["y"],t["width"],t["height"])==(x,y,w,h),"PRINT_TILE_PROOF_MISMATCH")
            key=(m["tiles"][i],t["sha256"],w,h)
            if key not in checked:
                raw=self.tile(m,i);pixels=bytearray(w*h*4)
                for n in range(4):pixels[n::4]=raw[n::5]
                png=self._read(t["sha256"],"png",MAX_TILE_BYTES*2)
                with Image.frombytes("CMYK",(w,h),bytes(pixels)) as cmyk,Image.frombytes("L",(w,h),raw[4::5]) as alpha,ImageCms.applyTransform(cmyk,transform) as expected,Image.open(io.BytesIO(png),formats=("PNG",)) as actual:
                    expected.putalpha(alpha)
                    need(actual.size==expected.size and actual.mode=="RGBA" and actual.tobytes()==expected.tobytes(),"PRINT_TILE_PROOF_MISMATCH")
                checked.add(key)
            paths[t["sha256"]]=self._path(t["sha256"],"png").as_uri()
        return receipt,paths

    def export(self,receipt,path,flatten=False):
        """Stream native separated TIFF strips, bounded by a single tile row."""
        need(type(flatten) is bool,"PRINT_TILE_EXPORT")
        m=self.manifest(receipt,verify=True);icc=self.profile(m);w,h,dpi=m["width"],m["height"],m["dpi"]
        path=Path(path)
        if not path.suffix:path=path.with_suffix(".tiff")
        need(path.suffix.lower() in (".tiff",".tif") and not path.exists() and not path.is_symlink(),"PRINT_CMYK_DESTINATION_EXISTS")
        channels=4 if flatten else 5;cols=(w+TILE-1)//TILE;rows=(h+TILE-1)//TILE
        short=lambda *v:struct.pack("<"+"H"*len(v),*v)
        long=lambda *v:struct.pack("<"+"I"*len(v),*v)
        counts=[w*min(TILE,h-y*TILE)*channels for y in range(rows)]
        fields={256:(4,1,long(w)),257:(4,1,long(h)),258:(3,channels,short(*([8]*channels))),259:(3,1,short(1)),262:(3,1,short(5)),273:(4,rows,long(*([0]*rows))),277:(3,1,short(channels)),278:(4,1,long(TILE)),279:(4,rows,long(*counts)),282:(5,1,long(dpi,1)),283:(5,1,long(dpi,1)),284:(3,1,short(1)),296:(3,1,short(2)),332:(3,1,short(1)),34675:(7,len(icc),icc)}
        if not flatten:fields[338]=(3,1,short(2))
        start=8+2+12*len(fields)+4
        extra=bytearray();offsets_index=None
        for tag,(kind,count,data) in sorted(fields.items()):
            if len(data)>4:
                offset=start+len(extra)
                if tag==273:offsets_index=len(extra)
                extra.extend(data)
                if len(extra)%2:extra.append(0)
                fields[tag]=(kind,count,long(offset))
        at=start+len(extra);offsets=[]
        for n in counts:offsets.append(at);at+=n
        if offsets_index is None:fields[273]=(4,1,long(offsets[0]))
        else:extra[offsets_index:offsets_index+4*rows]=long(*offsets)
        header=b"II"+short(42)+long(8)+short(len(fields))+b"".join(short(tag,kind)+long(count)+data.ljust(4,b"\0") for tag,(kind,count,data) in sorted(fields.items()))+long(0)+extra
        fd,tmp=tempfile.mkstemp(prefix=".soul-print-tile-",dir=path.parent)
        try:
            with os.fdopen(fd,"wb") as out:
                out.write(header)
                for row in range(rows):
                    tiles=[]
                    for col in range(cols):
                        idx=row*cols+col
                        _,_,tw,th=dimensions(w,h,idx);tiles.append((tw,self.tile(m,idx)))
                    for y in range(min(TILE,h-row*TILE)):
                        scan=bytearray()
                        for tw,data in tiles:
                            src=data[y*tw*5:(y+1)*tw*5]
                            if flatten:
                                for i in range(0,len(src),5):scan.extend((v*src[i+4]+127)//255 for v in src[i:i+4])
                            else:scan.extend(src)
                        out.write(scan)
                out.flush();os.fsync(out.fileno())
            os.link(tmp,path,follow_symlinks=False)
        finally:os.unlink(tmp)
        return path.name
