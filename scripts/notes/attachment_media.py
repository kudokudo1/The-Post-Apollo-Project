"""Restricted media policy for Notes attachment candidate. No I/O."""
import os, stat, struct, zlib, re
import xml.etree.ElementTree as ET
from pathlib import Path
MAX_BYTES = 2 * 1024 * 1024
class MediaRejected(ValueError):
    pass

MAX_DIM=1024  # SVG intrinsic dimension cap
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
            if not (0<w<=MAX_PNG_DIM and 0<h<=MAX_PNG_DIM and w*h<=MAX_PNG_PIXELS and depth==8 and color in (0,2,4,6) and comp==filt==inter==0): reject()
            dims=(w,h,{0:1,2:3,4:2,6:4}[color])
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
    # Static vector subset, no resource loading, CSS, scripting, animation,
    # references, filters or embedded images. Preserve admitted bytes.
    xml=re.match(br'^<\?xml version="1\.0"(?: encoding="UTF-8")?\?>[ \t\r\n]*',raw)
    if xml: raw=raw[xml.end():]
    if b"<!" in raw or b"<?" in raw: reject()
    try: root=ET.fromstring(raw.decode("utf-8","strict"))
    except (ValueError,ET.ParseError): reject()
    ns="{http://www.w3.org/2000/svg}"
    scalar=r"[+-]?(?:[0-9]{1,6}(?:\.[0-9]{0,6})?|\.[0-9]{1,6})"
    num=re.compile(scalar)
    def number(s,lo=-16384,hi=16384):
        if not num.fullmatch(s): reject()
        v=float(s)
        if not lo<=v<=hi: reject()
        return v
    def numbers(s,limit):
        if not re.fullmatch(r"[\d\s,.+\-]+",s): reject()
        values=re.split(r"[\s,]+",s.strip())
        if not 1<=len(values)<=limit: reject()
        return [number(v) for v in values]
    def color(s):
        if s not in ("none","black","white","transparent") and not re.fullmatch(r"#[0-9a-fA-F]{3}(?:[0-9a-fA-F]{3})?",s): reject()
    common={"fill","stroke","stroke-width","opacity","fill-opacity","stroke-opacity","stroke-linecap","stroke-linejoin","fill-rule"}
    shapes={"g":set(),"rect":{"x","y","width","height","rx","ry"},
            "circle":{"cx","cy","r"},"ellipse":{"cx","cy","rx","ry"},
            "line":{"x1","x2","y1","y2"},"polyline":{"points"},"polygon":{"points"},"path":{"d"}}
    if root.tag!=ns+"svg" or not set(root.attrib)<=common|{"width","height","viewBox"}: reject()
    dimensions={"width","height"} & set(root.attrib)
    if dimensions and dimensions!={"width","height"}: reject()
    for key in dimensions:
        value=root.attrib[key]
        if number(value[:-2] if value.endswith("px") else value,0,MAX_DIM)<=0: reject()
    if "viewBox" in root.attrib:
        v=numbers(root.attrib["viewBox"],4)
        if len(v)!=4 or min(v[2:])<=0: reject()
        if not dimensions and max(v[2:])>MAX_DIM: reject()
    elif not dimensions: reject()
    # Only local, unique gradient definitions directly under root/defs.
    # No inheritance, arbitrary IDs, hrefs, nested definitions or external paint.
    ids=set()
    defs=[el for el in root if el.tag==ns+"defs"]
    if len(defs)>1: reject()
    def gradient_number(s,lo=0,hi=1):
        if s.endswith("%"): return number(s[:-1],lo*100,hi*100)/100
        return number(s,lo,hi)
    if defs:
        definition=defs[0]
        if definition.attrib or (definition.text or "").strip() or (definition.tail or "").strip() or len(definition)>32: reject()
        for gradient in definition:
            tag=gradient.tag
            coords={"x1","y1","x2","y2"} if tag==ns+"linearGradient" else {"cx","cy","r","fx","fy"} if tag==ns+"radialGradient" else None
            if coords is None or not set(gradient.attrib)<=coords|{"id","gradientUnits"}: reject()
            gid=gradient.get("id","")
            if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_-]{0,63}",gid) or gid in ids: reject()
            ids.add(gid)
            units=gradient.get("gradientUnits","objectBoundingBox")
            if units not in ("objectBoundingBox","userSpaceOnUse"): reject()
            for k in coords & set(gradient.attrib):
                v=gradient.attrib[k]
                if units=="userSpaceOnUse" and not v.endswith("%"): number(v,0 if k=="r" else -16384)
                else: gradient_number(v,0 if k=="r" else -4,4)
            if (gradient.text or "").strip() or (gradient.tail or "").strip() or not 2<=len(gradient)<=32: reject()
            last=-1
            for stop in gradient:
                if stop.tag!=ns+"stop" or len(stop) or (stop.text or "").strip() or (stop.tail or "").strip() or not {"offset","stop-color"}<=set(stop.attrib)<= {"offset","stop-color","stop-opacity"}: reject()
                offset=gradient_number(stop.attrib["offset"])
                if offset<last: reject()
                last=offset
                color(stop.attrib["stop-color"])
                if "stop-opacity" in stop.attrib: number(stop.attrib["stop-opacity"],0,1)
    def paint(v):
        match=re.fullmatch(r"url\(#([A-Za-z_][A-Za-z0-9_-]{0,63})\)",v)
        if match:
            if match[1] not in ids: reject()
        else: color(v)
    def transform(v):
        # At most one of each operation, no compounded ancestor transforms.
        # A scale has operator norm <=8; rotation preserves lengths.
        # Bound translation and pivot displacement independently.
        if len(v)>256: reject()
        pattern=r"(translate|rotate|scale)\(([^()]*)\)"
        matches=list(re.finditer(pattern,v))
        if not 1<=len(matches)<=3: reject()
        if re.sub(pattern,"",v).strip(" \t\r\n,"): reject()
        seen=set()
        end=0
        for match in matches:
            gap=v[end:match.start()]
            if end and not re.fullmatch(r"\s*(?:,\s*)?|\s+",gap): reject()
            if not end and gap.strip(): reject()
            end=match.end()
            op=match[1]
            if op in seen: reject()
            seen.add(op)
            values=numbers(match[2],3)
            if op=="translate":
                if len(values) not in (1,2): reject()
            elif op=="scale":
                if len(values) not in (1,2) or any(not 0.125<=abs(x)<=8 for x in values): reject()
            elif len(values) not in (1,3) or abs(values[0])>360: reject()
        if v[end:].strip(): reject()
    count=0
    geometry_budget=0
    stack=[(root,0,False)]
    while stack:
        el,depth,ancestor_transform=stack.pop()
        if defs and el is defs[0]: continue
        transformed="transform" in el.attrib
        if transformed:
            if ancestor_transform: reject()
            transform(el.attrib["transform"])
        count+=1
        if count>512 or depth>12 or (el.text or "").strip() or (el.tail or "").strip(): reject()
        if el is not root:
            if not el.tag.startswith(ns): reject()
            tag=el.tag[len(ns):]
            if tag not in shapes or not set(el.attrib)<=common|shapes[tag]|{"transform"}: reject()
            if tag!="g" and len(el): reject()
            for k,v in el.attrib.items():
                if k in common or k=="transform": continue
                if k=="d":
                    # Bounded path grammar, including explicit elliptical arc flags.
                    tokens=re.findall(scalar+r"|[MmLlHhVvCcSsQqTtAaZz]",v)
                    if len(v)>16384 or not 1<=len(tokens)<=2048 or not tokens[0] in ("M","m"): reject()
                    if re.sub(scalar+r"|[MmLlHhVvCcSsQqTtAaZz]|[\s,]","",v): reject()
                    geometry_budget+=len(tokens)
                    arity={"M":2,"L":2,"H":1,"V":1,"C":6,"S":4,"Q":4,"T":2,"A":7,"Z":0}
                    i=0
                    while i<len(tokens):
                        command=tokens[i].upper()
                        if command not in arity: reject()
                        i+=1
                        begin=i
                        while i<len(tokens) and num.fullmatch(tokens[i]):
                            number(tokens[i]);i+=1
                        n=i-begin
                        size=arity[command]
                        if (size and (n<size or n%size)) or (not size and n): reject()
                        if command=="A":
                            for j in range(begin,i,7):
                                if not (0<=number(tokens[j])<=4096 and 0<=number(tokens[j+1])<=4096 and abs(number(tokens[j+2]))<=360): reject()
                                if tokens[j+3] not in ("0","1") or tokens[j+4] not in ("0","1"): reject()
                                geometry_budget+=8
                elif k=="points":
                    points=numbers(v,1024)
                    if len(points)<(6 if tag=="polygon" else 4) or len(points)%2: reject()
                    geometry_budget+=len(points)
                else: number(v,0 if k in ("width","height","r","rx","ry") else -16384)
        for k,v in el.attrib.items():
            if k in ("fill","stroke"): paint(v)
            elif k in ("opacity","fill-opacity","stroke-opacity"): number(v,0,1)
            elif k=="stroke-width": number(v,0,128)
            elif k=="stroke-linecap" and v not in ("butt","round","square"): reject()
            elif k=="stroke-linejoin" and v not in ("miter","round","bevel"): reject()
            elif k=="fill-rule" and v not in ("nonzero","evenodd"): reject()
        if geometry_budget>16384: reject()
        stack.extend((child,depth+1,ancestor_transform or transformed) for child in el)

def validate(kind,raw):
    if type(raw) is not bytes or not 0<len(raw)<=MAX_BYTES: reject()
    if kind=="png": png(raw)
    elif kind=="svg": svg(raw)
    else: reject()


def normalize_raster(kind,raw):
    """Decode a selected static raster into the existing inert PNG storage format.
    Optional system Pillow; no downloads, no automatic installation.
    Keep the source file untouched and discard metadata from the stored copy.
    """
    formats={"jpg":"JPEG","jpeg":"JPEG","webp":"WEBP","png":"PNG","gif":"GIF","bmp":"BMP","tif":"TIFF","tiff":"TIFF"}
    if kind not in formats or type(raw) is not bytes or not 0<len(raw)<=MAX_BYTES:
        reject()
    try:
        from PIL import Image
    except ImportError:
        raise MediaRejected("IMAGE_DECODER_UNAVAILABLE") from None
    import io,warnings
    expected=formats[kind]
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

def normalize_selected_png(raw):
    """Preserve existing admitted PNGs; normalize only bounded static variants."""
    try:
        validate("png",raw)
        return raw
    except MediaRejected:
        pass
    if type(raw) is not bytes or not 0<len(raw)<=MAX_BYTES or not raw.startswith(b"\x89PNG\r\n\x1a\n"): reject()
    pos=8; seen=set(); idat=False; closed=False; ended=False; variant=False
    allowed={b"IHDR",b"PLTE",b"tRNS",b"IDAT",b"IEND",b"sRGB",b"gAMA",b"cHRM",b"pHYs",b"sBIT",b"tIME"}
    while pos<len(raw):
        if pos+12>len(raw): reject()
        n,kind=struct.unpack(">I4s",raw[pos:pos+8])
        if n>MAX_BYTES or pos+12+n>len(raw) or kind not in allowed: reject()
        chunk=raw[pos+8:pos+8+n]
        if zlib.crc32(kind+chunk)!=struct.unpack(">I",raw[pos+8+n:pos+12+n])[0]: reject()
        if kind==b"IHDR":
            if pos!=8 or n!=13: reject()
            w,h,depth,color,comp,filt,inter=struct.unpack(">IIBBBBB",chunk)
            depths={0:(1,2,4,8,16),2:(8,16),3:(1,2,4,8),4:(8,16),6:(8,16)}
            if not (0<w<=MAX_PNG_DIM and 0<h<=MAX_PNG_DIM and w*h<=MAX_PNG_PIXELS and depth in depths.get(color,()) and comp==filt==0 and inter in (0,1)): reject()
            variant=depth!=8 or color==3 or inter!=0
        elif b"IHDR" not in seen: reject()
        if kind==b"tRNS": variant=True
        if kind==b"IDAT":
            if closed: reject()
            idat=True
        else:
            if kind in seen: reject()
            if idat: closed=True
            if kind==b"IEND":
                if not idat or n or pos+12!=len(raw): reject()
                ended=True
            elif kind!=b"IHDR" and idat and kind!=b"tIME": reject()
        seen.add(kind)
        pos+=12+n
    if not ended or not variant: reject()
    return normalize_raster("png",raw)
