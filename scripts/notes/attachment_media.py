"""Restricted media policy for Notes attachment candidate. No I/O."""
import os, stat, struct, zlib, re
import xml.etree.ElementTree as ET
from pathlib import Path
MAX_BYTES = 256 * 1024
class MediaRejected(ValueError):
    pass

MAX_DIM=1024
def reject():
    raise MediaRejected("MEDIA_REJECTED")

def png(raw):
    if not raw.startswith(b"\x89PNG\r\n\x1a\n"): reject()
    pos=8; data=[]; dims=None; ended=False
    while pos<len(raw):
        if pos+12>len(raw): reject()
        n,kind=struct.unpack(">I4s",raw[pos:pos+8])
        if n>MAX_BYTES or pos+12+n>len(raw): reject()
        chunk=raw[pos+8:pos+8+n]
        if zlib.crc32(kind+chunk)!=struct.unpack(">I",raw[pos+8+n:pos+12+n])[0]: reject()
        pos+=12+n
        if kind==b"IHDR" and dims is None and pos==33 and n==13:
            w,h,depth,color,comp,filt,inter=struct.unpack(">IIBBBBB",chunk)
            if not (0<w<=MAX_DIM and 0<h<=MAX_DIM and depth==8 and color in (2,6) and comp==filt==inter==0): reject()
            dims=(w,h,3 if color==2 else 4)
        elif kind==b"IDAT" and dims and not ended: data.append(chunk)
        elif kind==b"IEND" and dims and data and n==0 and pos==len(raw): ended=True
        else: reject()
    if not ended: reject()
    w,h,bpp=dims; stride=w*bpp+1; size=stride*h
    try:
        d=zlib.decompressobj()
        pixels=d.decompress(b"".join(data),size+1)
    except zlib.error: reject()
    if len(pixels)!=size or not d.eof or d.unused_data or d.unconsumed_tail or any(pixels[i]>4 for i in range(0,size,stride)): reject()

def svg(raw):
    # No declarations, entities, CSS, URLs, transforms, or arbitrary namespaces.
    if b"<!" in raw or b"<?" in raw: reject()
    try: root=ET.fromstring(raw.decode("utf-8","strict"))
    except (ValueError,ET.ParseError): reject()
    ns="{http://www.w3.org/2000/svg}"
    def number(s):
        if not re.fullmatch(r"[0-9]{1,4}",s): reject()
        n=int(s)
        if n>MAX_DIM: reject()
        return n
    if root.tag!=ns+"svg" or set(root.attrib)!={"width","height"}: reject()
    if not number(root.attrib["width"]) or not number(root.attrib["height"]): reject()
    if len(root)>128 or (root.text or "").strip(): reject()
    for el in root:
        if el.tag!=ns+"rect" or set(el.attrib)!={"x","y","width","height","fill"} or len(el) or (el.text or "").strip() or (el.tail or "").strip(): reject()
        for k in ("x","y","width","height"): number(el.attrib[k])
        if not re.fullmatch(r"#[0-9a-fA-F]{6}",el.attrib["fill"]): reject()


def validate(kind,raw):
    if type(raw) is not bytes or not 0<len(raw)<=MAX_BYTES: reject()
    if kind=="png": png(raw)
    elif kind=="svg": svg(raw)
    else: reject()
