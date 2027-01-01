#!/usr/bin/python3
"""Explicit local PNG icon preview. SVG import is deliberately not supported.
Reuse the bounded Pillow reader, exact source-byte digest and sanitized
RGBA PNG thumbnail; no raw source path or arbitrary vector instructions.
"""
import json
import sys
from creation_picture_picker import choose, prefer_native_wayland
from creation_texture_picker import candidate as raster_candidate


def candidate(path):
    import picture_palette_candidate as owner
    value=raster_candidate(path)
    owner.require(value["source"]["format"]=="PNG","ICON_PNG_ONLY")
    value["kind"]="hologram-local-icon-preview-v1"
    return value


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
            path=choose(Gtk,"Choose a local PNG icon",("image/png",),"PNG icon",("*.png","*.PNG"))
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
