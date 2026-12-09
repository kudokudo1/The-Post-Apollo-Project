"""Restricted media policy for Notes attachment candidate. No I/O."""
import os, stat, struct, zlib, re
import xml.etree.ElementTree as ET
from pathlib import Path
MAX_BYTES = 2 * 1024 * 1024
class MediaRejected(ValueError):
    pass

MAX_DIM=1024  # SVG profile remains unchanged
MAX_PNG_DIM=4096
MAX_PNG_PIXELS=8_388_608
def reject():
    raise MediaRejected("MEDIA_REJECTED")

def png(raw):
    if not raw.startswith(b"\x89PNG\r\n\x1a\n"): reject()
    pos=8; data=[]; dims=None; ended=False; closed_data=False; metadata=set()
    while pos<len(raw):
        if pos+12>len(raw): reject()
        n,kind=struct.unpack(">I4s",raw[pos:pos+8])
        if n>MAX_BYTES or pos+12+n>len(raw): reject()
        chunk=raw[pos+8:pos+8+n]
        if zlib.crc32(kind+chunk)!=struct.unpack(">I",raw[pos+8+n:pos+12+n])[0]: reject()
        pos+=12+n
        if kind==b"IHDR" and dims is None and pos==33 and n==13:
            w,h,depth,color,comp,filt,inter=struct.unpack(">IIBBBBB",chunk)
            if not (0<w<=MAX_PNG_DIM and 0<h<=MAX_PNG_DIM and w*h<=MAX_PNG_PIXELS and depth==8 and color in (2,6) and comp==filt==inter==0): reject()
            dims=(w,h,3 if color==2 else 4)
        elif kind==b"IDAT" and dims and not ended and not closed_data: data.append(chunk)
        elif kind in (b"sRGB",b"gAMA",b"cHRM",b"pHYs",b"sBIT",b"tIME") and dims and not ended:
            # Bounded standard metadata; no compressed profiles, text,
            # animation, or unknown chunk types.
            if kind in metadata: reject()
            metadata.add(kind)
            if data:
                if kind!=b"tIME": reject()
                closed_data=True
            if kind==b"sRGB" and (n!=1 or chunk[0]>3): reject()
            if kind==b"gAMA" and (n!=4 or int.from_bytes(chunk,"big")==0): reject()
            if kind==b"cHRM" and n!=32: reject()
            if kind==b"pHYs" and (n!=9 or chunk[8]>1): reject()
            if kind==b"sBIT" and (n!=dims[2] or any(v<1 or v>8 for v in chunk)): reject()
            if kind==b"tIME" and (n!=7 or not 1<=chunk[2]<=12 or not 1<=chunk[3]<=31 or chunk[4]>23 or chunk[5]>59 or chunk[6]>60): reject()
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


def normalize_raster(kind,raw):
    """Decode a selected JPEG/WebP into the existing inert PNG storage format.
    Optional system Pillow; no downloads, no automatic installation.
    Keep the source file untouched and discard metadata from the stored copy.
    """
    if kind not in ("jpg","jpeg","webp") or type(raw) is not bytes or not 0<len(raw)<=MAX_BYTES:
        reject()
    try:
        from PIL import Image
    except ImportError:
        raise MediaRejected("IMAGE_DECODER_UNAVAILABLE") from None
    import io,warnings
    expected="WEBP" if kind=="webp" else "JPEG"
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error",Image.DecompressionBombWarning)
            with Image.open(io.BytesIO(raw),formats=[expected]) as image:
                w,h=image.size
                if image.format!=expected or not (0<w<=MAX_PNG_DIM and 0<h<=MAX_PNG_DIM and w*h<=MAX_PNG_PIXELS):
                    reject()
                if getattr(image,"n_frames",1)!=1 or getattr(image,"is_animated",False):
                    reject()
                image.load()
                mode="RGBA" if "A" in image.getbands() or "transparency" in image.info else "RGB"
                # A fresh pixel-only image prevents metadata propagation.
                pixels=Image.frombytes(mode,image.size,image.convert(mode).tobytes())
                output=io.BytesIO()
                pixels.save(output,format="PNG",compress_level=6)
                result=output.getvalue()
        if len(result)>MAX_BYTES:
            raise MediaRejected("NORMALIZED_IMAGE_TOO_LARGE")
        validate("png",result)
        return result
    except MediaRejected:
        raise
    except (OSError,ValueError,OverflowError,SyntaxError,Image.DecompressionBombError,Image.DecompressionBombWarning):
        reject()
