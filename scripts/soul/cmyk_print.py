#!/usr/bin/python3
"""Bounded CMYK8 print separations and ICC-managed sRGB/RGBA soft proof.

A separation is never reconstructed from a display RGB image. All operations
consume exact, profile-bearing CMYK channel bytes; an RGB proof is derived,
never authoritative. An optional separate straight alpha plane is admitted;
complex layered compositing is not.
"""
import hashlib
import io
import os
from pathlib import Path
import tempfile
import warnings

MAX_PROFILE = 4 * 1024 * 1024
MAX_PIXELS = 4_194_304
MAX_SIDE = 8192
MAX_BYTES = 64 * 1024 * 1024
INTENT = 1  # ICC relative colorimetric


class Refused(ValueError):
    pass


def need(ok, reason):
    if not ok:
        raise Refused(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def geometry(width, height):
    need(type(width) is int and type(height) is int and 1 <= width <= MAX_SIDE and 1 <= height <= MAX_SIDE and width * height <= MAX_PIXELS, "PRINT_CMYK_PIXEL_LIMIT")


def valid_dpi(dpi):
    need(type(dpi) is int and 1 <= dpi <= 2400, "PRINT_CMYK_DPI")


def channels(value):
    need(type(value) in (list, tuple) and len(value)==4 and all(type(v) is int and 0<=v<=255 for v in value), "PRINT_CMYK_CHANNELS")
    return tuple(value)


def profile(raw):
    from PIL import ImageCms
    need(type(raw) is bytes and 128 <= len(raw) <= MAX_PROFILE and int.from_bytes(raw[:4], "big")==len(raw) and raw[16:20]==b"CMYK" and raw[36:40]==b"acsp", "PRINT_CMYK_ICC_INVALID")
    try:
        p=ImageCms.getOpenProfile(io.BytesIO(raw))
        need(p.profile.xcolor_space.strip()=="CMYK", "PRINT_CMYK_ICC_INVALID")
        transform=ImageCms.buildTransformFromOpenProfiles(p,ImageCms.createProfile("sRGB"),"CMYK","RGB",renderingIntent=INTENT)
    except (OSError, ValueError, ImageCms.PyCMSError):
        raise Refused("PRINT_CMYK_ICC_TRANSFORM_REFUSED") from None
    return transform


def profile_label(raw):
    from PIL import ImageCms
    profile(raw)
    value=ImageCms.getProfileName(ImageCms.getOpenProfile(io.BytesIO(raw)))
    return "".join(c for c in value.strip() if c.isprintable())[:96] or "CMYK ICC"

def decode(raw, expected_profile=None):
    from PIL import Image
    need(type(raw) is bytes and 0 < len(raw) <= MAX_BYTES, "PRINT_CMYK_SOURCE_LIMIT")
    with warnings.catch_warnings():
        warnings.simplefilter("error", Image.DecompressionBombWarning)
        with Image.open(io.BytesIO(raw),formats=("TIFF",)) as im:
            geometry(*im.size)
            need(im.mode=="CMYK" and getattr(im,"n_frames",1)==1 and im.tag_v2.get(262)==5 and im.tag_v2.get(258)==(8,8,8,8),"PRINT_CMYK_SEPARATIONS_REQUIRED")
            raw_profile=im.info.get("icc_profile")
            profile(raw_profile)
            need(expected_profile is None or sha(raw_profile)==expected_profile,"PRINT_CMYK_PROFILE_CHANGED")
            im.load()
            pixels=im.copy()
    return pixels,raw_profile


def encode(pixels, raw_profile, dpi):
    valid_dpi(dpi)
    geometry(*pixels.size)
    need(pixels.mode=="CMYK","PRINT_CMYK_SEPARATIONS_REQUIRED")
    profile(raw_profile)
    out=io.BytesIO()
    # A clean single-page separated image: retain channel bytes and exact ICC,
    # deliberately do not retain arbitrary original EXIF or source filenames.
    pixels.save(out,format="TIFF",compression="tiff_deflate",icc_profile=raw_profile,dpi=(dpi,dpi))
    raw=out.getvalue()
    need(0 < len(raw) <= MAX_BYTES,"PRINT_CMYK_SOURCE_LIMIT")
    return raw


def proof(pixels,raw_profile):
    from PIL import ImageCms
    need(pixels.mode=="CMYK","PRINT_CMYK_SEPARATIONS_REQUIRED")
    geometry(*pixels.size)
    return ImageCms.applyTransform(pixels,profile(raw_profile))


def proof_png(pixels,raw_profile):
    from PIL.PngImagePlugin import PngInfo
    with proof(pixels,raw_profile) as display:
        out=io.BytesIO()
        # Standard sRGB display samples, not the CMYK ICC embedded in an RGB
        # PNG. The actual CMYK profile is retained in the separate TIFF source.
        meta=PngInfo();meta.add(b"sRGB",bytes([INTENT]))
        display.save(out,format="PNG",icc_profile=None,pnginfo=meta)
        return out.getvalue()


def create(width,height,dpi,raw_profile,ink):
    from PIL import Image
    geometry(width,height)
    valid_dpi(dpi)
    with Image.new("CMYK",(width,height),channels(ink)) as pixels:
        return encode(pixels,raw_profile,dpi),proof_png(pixels,raw_profile)


def patch(raw, expected_profile, dpi, rect, ink):
    pixels,raw_profile=decode(raw,expected_profile)
    with pixels:
        need(isinstance(rect,(tuple,list)) and len(rect)==4 and all(type(v) is int for v in rect),"PRINT_CMYK_PATCH_RECT")
        x,y,w,h=rect
        need(x>=0 and y>=0 and w>0 and h>0 and x+w<=pixels.width and y+h<=pixels.height,"PRINT_CMYK_PATCH_RECT")
        pixels.paste(channels(ink),(x,y,x+w,y+h))
        return encode(pixels,raw_profile,dpi),proof_png(pixels,raw_profile)


def coverage_patch(raw,expected_profile,dpi,rect,ink,coverage):
    from PIL import Image
    pixels,raw_profile=decode(raw,expected_profile)
    with pixels:
        need(isinstance(rect,(list,tuple)) and len(rect)==4 and all(type(v) is int for v in rect),"PRINT_CMYK_PATCH_RECT")
        x,y,w,h=rect
        need(x>=0 and y>=0 and 0<w<=512 and 0<h<=512 and x+w<=pixels.width and y+h<=pixels.height,"PRINT_CMYK_STROKE_LIMIT")
        need(type(coverage) is bytes and len(coverage)==w*h,"PRINT_CMYK_COVERAGE_BYTES")
        with Image.frombytes("L",(w,h),coverage) as alpha:
            # Each physical separation is interpolated by the same native
            # brush coverage. No RGB color conversion is part of this edit.
            pixels.paste(channels(ink),(x,y,x+w,y+h),alpha)
        return encode(pixels,raw_profile,dpi),proof_png(pixels,raw_profile)


def write_new(path,raw,expected_profile):
    # Refuse prior to touching a chosen destination if source/profile invalid.
    pixels,_=decode(raw,expected_profile)
    pixels.close()
    return write_new_bytes(path,raw)


def write_new_bytes(path,raw):
    need(type(raw) is bytes and 0<len(raw)<=MAX_BYTES,"PRINT_CMYK_SOURCE_LIMIT")
    path=Path(path)
    if not path.suffix:
        path=path.with_suffix(".tiff")
    need(path.suffix.lower() in (".tif",".tiff"),"PRINT_CMYK_EXTENSION")
    need(not path.exists() and not path.is_symlink(),"PRINT_CMYK_DESTINATION_EXISTS")
    fd,tmp=tempfile.mkstemp(prefix=".soul-cmyk-",dir=path.parent)
    try:
        with os.fdopen(fd,"wb") as out:
            out.write(raw);out.flush();os.fsync(out.fileno())
        os.link(tmp,path,follow_symlinks=False)
    finally:
        os.unlink(tmp)
    return path.name


def alpha_png(alpha):
    geometry(*alpha.size)
    need(alpha.mode=="L","PRINT_CMYK_ALPHA_REQUIRED")
    out=io.BytesIO()
    alpha.save(out,format="PNG")
    return out.getvalue()


def decode_alpha(raw,size):
    from PIL import Image
    need(type(raw) is bytes and 0<len(raw)<=MAX_BYTES,"PRINT_CMYK_ALPHA_LIMIT")
    with Image.open(io.BytesIO(raw),formats=("PNG",)) as image:
        need(image.mode=="L" and image.size==size and getattr(image,"n_frames",1)==1,"PRINT_CMYK_ALPHA_REQUIRED")
        image.load()
        return image.copy()


def transparent_proof(pixels,icc,alpha):
    from PIL.PngImagePlugin import PngInfo
    need(alpha.mode=="L" and alpha.size==pixels.size,"PRINT_CMYK_ALPHA_REQUIRED")
    with proof(pixels,icc) as display:
        display.putalpha(alpha)
        out=io.BytesIO()
        meta=PngInfo();meta.add(b"sRGB",bytes([INTENT]))
        display.save(out,format="PNG",icc_profile=None,pnginfo=meta)
        return out.getvalue()


def create_transparent(width,height,dpi,icc):
    from PIL import Image
    geometry(width,height)
    with Image.new("CMYK",(width,height),(0,0,0,0)) as pixels,Image.new("L",(width,height),0) as alpha:
        return encode(pixels,icc,dpi),transparent_proof(pixels,icc,alpha),alpha_png(alpha)


def transparent_edit(raw,expected_profile,dpi,alpha_raw,rect,ink,coverage=None,erase=False):
    pixels,icc=decode(raw,expected_profile)
    with pixels,decode_alpha(alpha_raw,pixels.size) as alpha:
        need(type(erase) is bool and (ink is None if erase else channels(ink) is not None),"PRINT_CMYK_CHANNELS")
        need(type(rect) in (list,tuple) and len(rect)==4 and all(type(v) is int for v in rect),"PRINT_CMYK_PATCH_RECT")
        x,y,w,h=rect
        need(x>=0 and y>=0 and w>0 and h>0 and x+w<=pixels.width and y+h<=pixels.height,"PRINT_CMYK_PATCH_RECT")
        if coverage is None:
            need(not erase,"PRINT_CMYK_COVERAGE_BYTES")
            pixels.paste(channels(ink),(x,y,x+w,y+h))
            alpha.paste(255,(x,y,x+w,y+h))
        else:
            need(w<=512 and h<=512 and type(coverage) is bytes and len(coverage)==w*h,"PRINT_CMYK_COVERAGE_BYTES")
            # Source-over in the actual straight CMYK channels. Use integer
            # premultiplied numerators with one final round, never RGB.
            # Destination-out changes alpha only, leaving hidden ink exact.
            p=pixels.load();a=alpha.load()
            for j in range(h):
                for i in range(w):
                    s=coverage[j*w+i]
                    if not s:continue
                    pos=(x+i,y+j);d=a[pos]
                    if erase:a[pos]=(d*(255-s)+127)//255;continue
                    denom=s*255+d*(255-s)
                    old=p[pos]
                    p[pos]=tuple((v*s*255+b*d*(255-s)+denom//2)//denom for v,b in zip(ink,old))
                    a[pos]=(denom+127)//255
        return encode(pixels,icc,dpi),transparent_proof(pixels,icc,alpha),alpha_png(alpha)


def alpha_tiff(raw,expected_profile,dpi,alpha_raw,flatten=False):
    """TIFF 6.0 separated CMYK, fifth unassociated-alpha sample (338=2).
    Uses standard little-endian IFD and a single bounded uncompressed strip;
    explicitly flatten to uninked white for opaque-only print workflows.
    """
    import struct
    from PIL import Image
    valid_dpi(dpi)
    need(type(flatten) is bool,"PRINT_CMYK_EXPORT_MODE")
    pixels,icc=decode(raw,expected_profile)
    with pixels,decode_alpha(alpha_raw,pixels.size) as alpha:
        if flatten:
            with Image.new("CMYK",pixels.size,(0,0,0,0)) as opaque:
                opaque.paste(pixels,(0,0),alpha)
                return encode(opaque,icc,dpi)
        # No unsupported Pillow CMYKA mode: write straight sample bytes and
        # standard TIFF fields explicitly, not an RGBA conversion.
        w,h=pixels.size
        planes=pixels.split()
        try:
            samples=bytearray(w*h*5)
            for n,plane in enumerate(planes):samples[n::5]=plane.tobytes()
            samples[4::5]=alpha.tobytes()
        finally:
            for plane in planes:plane.close()
        short=lambda *v:struct.pack("<"+"H"*len(v),*v)
        long=lambda *v:struct.pack("<"+"I"*len(v),*v)
        fields={256:(4,1,long(w)),257:(4,1,long(h)),258:(3,5,short(8,8,8,8,8)),259:(3,1,short(1)),262:(3,1,short(5)),273:(4,1,long(0)),277:(3,1,short(5)),278:(4,1,long(h)),279:(4,1,long(len(samples))),282:(5,1,long(dpi,1)),283:(5,1,long(dpi,1)),284:(3,1,short(1)),296:(3,1,short(2)),332:(3,1,short(1)),338:(3,1,short(2)),34675:(7,len(icc),icc)}
        extra=bytearray();start=8+2+12*len(fields)+4
        for tag,(kind,count,data) in sorted(fields.items()):
            if len(data)>4:
                offset=start+len(extra);extra.extend(data)
                if len(extra)%2:extra.append(0)
                fields[tag]=(kind,count,long(offset))
        fields[273]=(4,1,long(start+len(extra)))
        out=b"II"+short(42)+long(8)+short(len(fields))+b"".join(short(tag,kind)+long(count)+data.ljust(4,b"\0") for tag,(kind,count,data) in sorted(fields.items()))+long(0)+extra+samples
        need(len(out)<=MAX_BYTES,"PRINT_CMYK_SOURCE_LIMIT")
        return out


MAX_STACK_LAYERS=8
MAX_STACK_SAMPLES=8_388_608


def compose_layers(layers,expected_profile,dpi):
    """Normal source-over across ordered same-ICC CMYK separation rasters.

    Each source is (TIFF bytes, independent alpha PNG or None, visible, opacity).
    None is the legacy opaque plane. The result is derived immutable CMYK and
    alpha; source planes remain untouched. One ICC transform occurs afterwards.
    Bounded total sample work, including hidden layers during verification.
    """
    from PIL import Image
    need(type(layers) is list and 1<=len(layers)<=MAX_STACK_LAYERS,"PRINT_CMYK_STACK_LIMIT")
    valid_dpi(dpi)
    accum=None;alpha=None;icc=None
    try:
        for raw,alpha_raw,visible,opacity in layers:
            need(type(visible) is bool and type(opacity) is int and 0<=opacity<=100,"PRINT_CMYK_LAYER_OPACITY")
            pixels,layer_icc=decode(raw,expected_profile)
            with pixels:
                if accum is None:
                    need(pixels.width*pixels.height*len(layers)<=MAX_STACK_SAMPLES,"PRINT_CMYK_STACK_WORK_LIMIT")
                    accum=Image.new("CMYK",pixels.size,(0,0,0,0))
                    alpha=Image.new("L",pixels.size,0);icc=layer_icc
                need(pixels.size==accum.size and layer_icc==icc,"PRINT_CMYK_LAYER_PROFILE_OR_GEOMETRY")
                with (decode_alpha(alpha_raw,pixels.size) if alpha_raw is not None else Image.new("L",pixels.size,255)) as source_alpha:
                    if not visible or not opacity:continue
                    # Native straight channel operations. Exact integer alpha
                    # quantization is shared with transparent stroke editing.
                    if opacity!=100:source_alpha.paste(source_alpha.point([(v*opacity+50)//100 for v in range(256)]))
                    if source_alpha.getextrema()==(255,255):
                        accum.paste(pixels);alpha.paste(255,(0,0,alpha.width,alpha.height));continue
                    if source_alpha.getextrema()==(0,0):continue
                    if alpha.getextrema()==(0,0):
                        accum.paste(pixels);alpha.paste(source_alpha);continue
                    p=pixels.load();a=source_alpha.load();out=accum.load();dest=alpha.load()
                    for y in range(pixels.height):
                        for x in range(pixels.width):
                            s=a[x,y]
                            if not s:continue
                            d=dest[x,y]
                            if s==255 or d==0:out[x,y]=p[x,y];dest[x,y]=s;continue
                            n=s*255+d*(255-s)
                            out[x,y]=tuple((c*s*255+b*d*(255-s)+n//2)//n for c,b in zip(p[x,y],out[x,y]))
                            dest[x,y]=(n+127)//255
        return encode(accum,icc,dpi),transparent_proof(accum,icc,alpha),alpha_png(alpha)
    finally:
        if accum is not None:accum.close()
        if alpha is not None:alpha.close()
