#!/usr/bin/python3
"""Display-only ICC soft-proof transform authored with Pillow/LittleCMS.

The present RGB compositor describes sRGB samples, not embedded arbitrary RGB
ICC samples. Output is a raw RGB lookup texture, not a converted document.
"""
import base64
import hashlib
import io
import json
import sys
from pathlib import Path

SIZE = 65
COLUMNS = 9
ROWS = 8
MAX_PROFILE = 4 * 1024 * 1024
INTENTS = {
    "perceptual": 0,
    "relative": 1,
    "saturation": 2,
    "absolute": 3,
}

def require(ok, reason):
    if not ok:
        raise ValueError(reason)

def load_icc(uri):
    # Same read-only descriptor walk as existing Soul native CMYK import.
    # Only the exact local URI returned from Credenza is accepted.
    sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
    from credenza_picker_uri import local_path
    path = local_path(uri)
    require(Path(path).suffix.lower() in (".icc", ".icm"), "ICC FILE REQUIRED")
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"hologram"))
    from picture_palette_candidate import read_picture
    return read_picture(path)

def checked_profile(raw):
    from PIL import ImageCms
    require(type(raw) is bytes and 128 <= len(raw) <= MAX_PROFILE
            and int.from_bytes(raw[:4], "big") == len(raw)
            and raw[16:20] in (b"RGB ", b"CMYK") and raw[36:40] == b"acsp",
            "RGB OR CMYK ICC REQUIRED")
    p = ImageCms.getOpenProfile(io.BytesIO(raw))
    require(p.profile.xcolor_space.strip() in ("RGB", "CMYK"), "ICC COLOR SPACE REFUSED")
    return p

def transform(raw, intent, source_raw=None):
    from PIL import ImageCms
    require(type(intent) is str and intent in INTENTS, "INVALID RENDERING INTENT")
    p = checked_profile(raw)
    # LCMS's first intent governs entry into the simulated output device.
    # Its second governs return to the actual display profile. Relative
    # display mapping preserves ordinary display white; Absolute deliberately
    # simulates the output device's media white point/paper color.
    srgb = ImageCms.createProfile("sRGB")
    source=working_profile(source_raw)[0] if source_raw is not None else srgb
    display_intent = ImageCms.Intent.ABSOLUTE_COLORIMETRIC if intent=="absolute" else ImageCms.Intent.RELATIVE_COLORIMETRIC
    t = ImageCms.buildProofTransformFromOpenProfiles(
        source, srgb, p, "RGB", "RGB",
        renderingIntent=INTENTS[intent],
        proofRenderingIntent=display_intent, flags=ImageCms.Flags.SOFTPROOFING)
    name = "".join(c for c in ImageCms.getProfileName(p).strip() if c.isprintable())[:96]
    return t, name or "ICC PROFILE", p.profile.xcolor_space.strip()

def working_profile(raw):
    from PIL import ImageCms
    p=checked_profile(raw)
    require(p.profile.xcolor_space.strip()=="RGB","WORKING RGB ICC REQUIRED")
    # The working identity is an RGB input space, not the output proof device.
    t=ImageCms.buildTransformFromOpenProfiles(p,ImageCms.createProfile("sRGB"),"RGB","RGB",renderingIntent=ImageCms.Intent.RELATIVE_COLORIMETRIC)
    name="".join(c for c in ImageCms.getProfileDescription(p).strip() if c.isprintable())[:96] or "RGB ICC"
    return p,t,name

def atlas(raw, intent, source_raw=None, source_only=False, tone=None):
    from PIL import Image, ImageCms
    if source_only:
        _,t,name=working_profile(raw);space="RGB"
    else:
        t,name,space=transform(raw,intent,source_raw)
    levels = [round(255*i/(SIZE-1)) for i in range(SIZE)]
    width, height = SIZE*COLUMNS, SIZE*ROWS
    samples = bytearray(width*height*3)
    for b in range(SIZE):
        for g in range(SIZE):
            row = ((b//COLUMNS*SIZE+g)*width+b%COLUMNS*SIZE)*3
            samples[row:row+SIZE*3] = bytes(v for r in levels for v in (r,levels[g],levels[b]))
    rgb = Image.frombytes("RGB", (width,height), bytes(samples))
    if tone is not None:
        from color_profile_tone import valid,apply
        require(not source_only and space=="CMYK" and valid(tone),"INVALID CMYK TONAL CORRECTION")
        source=working_profile(source_raw)[0] if source_raw is not None else ImageCms.createProfile("sRGB")
        target=checked_profile(raw)
        enter=ImageCms.buildTransform(source,target,"RGB","CMYK",renderingIntent=INTENTS[intent])
        leave=ImageCms.buildTransform(target,ImageCms.createProfile("sRGB"),"CMYK","RGB",renderingIntent=INTENTS["absolute" if intent=="absolute" else "relative"])
        proof=ImageCms.applyTransform(apply(ImageCms.applyTransform(rgb,enter),tone),leave)
    else:
        proof = ImageCms.applyTransform(rgb,t)
    out = io.BytesIO()
    proof.save(out,format="PNG")
    return {"ok":True,"digest":hashlib.sha256(raw).hexdigest(),
            "name":name,"space":space,"intent":intent,
            "lut":"data:image/png;base64,"+base64.b64encode(out.getvalue()).decode("ascii"),**({"tone":tone} if tone is not None else {})}

def main():
    try:
        from PIL import ImageCms
        request = json.loads(sys.stdin.readline(32768))
        require(type(request) is dict,"INVALID PROOF REQUEST")
        source_only=request.get("mode")=="working"
        if source_only:
            require(set(request)=={"mode","uri","expectedDigest"},"INVALID WORKING PROFILE REQUEST")
        else:
            require(set(request)-{"tone"} in ({"uri","intent"},{"uri","intent","expectedDigest"},
                {"uri","intent","sourceUri","sourceDigest"},{"uri","intent","expectedDigest","sourceUri","sourceDigest"}),"INVALID PROOF REQUEST")
        raw = load_icc(request["uri"])
        if "expectedDigest" in request:
            require(request["expectedDigest"] == hashlib.sha256(raw).hexdigest(), "ICC CHANGED // RESELECT PROFILE")
        source_raw=None
        if "sourceUri" in request:
            source_raw=load_icc(request["sourceUri"])
            require(request["sourceDigest"]==hashlib.sha256(source_raw).hexdigest(),"ICC CHANGED // RESELECT PROFILE")
        result=atlas(raw,"relative" if source_only else request["intent"],source_raw,source_only,request.get("tone"))
    except ImportError:
        result = {"ok":False,"reason":"LITTLECMS PROOF ENGINE UNAVAILABLE"}
    except (ValueError, OSError, ImageCms.PyCMSError, AttributeError, TypeError) as error:
        reason = "ICC CHANGED // RESELECT PROFILE" if str(error)=="ICC CHANGED // RESELECT PROFILE" else "PROFILE CANNOT BE SOFT-PROOFED // RGB OR CMYK ICC REQUIRED"
        result = {"ok":False,"reason":reason}
    print(json.dumps(result,separators=(",",":")))
    return 0 if result["ok"] else 1

if __name__=="__main__":
    sys.exit(main())
