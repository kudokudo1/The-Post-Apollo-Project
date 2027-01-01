#!/usr/bin/python3
"""Local bounded raster texture preview. No path returned, no mesh/code execution,
no file persistence, no procedural recipe or global appearance authority."""
import base64
import hashlib
import io
import json
import sys
from creation_picture_picker import choose, prefer_native_wayland


def candidate(path):
    import picture_palette_candidate as owner
    raw=owner.read_picture(path)
    fmt,width,height,*_=owner._decode(raw)  # same bounded single-frame verification
    with owner.Image.open(io.BytesIO(raw),formats=owner.SUPPORTED_FORMATS) as image:
        with image.convert("RGBA") as texture:
            texture.thumbnail((256,256),owner.Image.Resampling.LANCZOS)
            buf=io.BytesIO();texture.save(buf,format="PNG")
            pixels=buf.getvalue()
            encoded=base64.b64encode(pixels).decode("ascii")
            owner.require(len(encoded)<=400000,"TEXTURE_PREVIEW_LIMIT")
            return {"version":1,"kind":"hologram-local-texture-preview-v1",
                    "source":{"sha256":hashlib.sha256(raw).hexdigest(),"format":fmt,"width":width,"height":height},
                    "preview":{"sha256":hashlib.sha256(pixels).hexdigest(),"width":texture.width,"height":texture.height},
                    "png":encoded}


def main():
    if len(sys.argv)==3 and sys.argv[1]=="--inspect-uri":
        try:
            from credenza_picker_uri import local_path
            path=local_path(sys.argv[2])
        except (ValueError,UnicodeError):return 65
    elif len(sys.argv)==1:
        prefer_native_wayland()
        try:
            import gi
            gi.require_version("Gtk","3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]:return 69
            path=choose(Gtk,"Choose a local 2D texture")
        except (ImportError,ValueError,RuntimeError):return 69
    else:return 65
    if not path:return 1
    try:import picture_palette_candidate as owner
    except ImportError:return 78
    try:result=candidate(path)
    except (owner.Rejected,OSError,ValueError):return 65
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))
    return 0


if __name__=="__main__":raise SystemExit(main())
