#!/usr/bin/python3
"""Bounded, opaque CMYK8 print separations and ICC-managed sRGB soft proof.

A separation is never reconstructed from a display RGB image. All operations
consume exact, profile-bearing CMYK channel bytes; an RGB proof is derived,
never authoritative. Alpha/complex layered compositing is not admitted here.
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
