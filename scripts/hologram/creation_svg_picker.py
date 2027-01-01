#!/usr/bin/python3
"""Explicit local SVG selection/drop, returning typed editable Form data only."""
import json
import sys

import svg_form_candidate as svg
import profile_store_candidate as owner


def candidate(path):
    return svg.candidate(svg.read_svg(path))


def main():
    # Path is admitted only from explicit user drop; otherwise existing
    # local-only GTK picker. No guessed fallback, network, source path output.
    if len(sys.argv)==3 and sys.argv[1]=="--drop":
        path=sys.argv[2]
    elif len(sys.argv)==3 and sys.argv[1]=="--inspect-uri":
        try:
            from creation_picture_picker import choose  # existing media helper import path
            from credenza_picker_uri import local_path
            path=local_path(sys.argv[2])
        except (ValueError,UnicodeError):return 65
    elif len(sys.argv)==1:
        try:
            from creation_picture_picker import choose, prefer_native_wayland
            prefer_native_wayland()
            import gi
            gi.require_version("Gtk","3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]:return 69
            path=choose(Gtk,title="Choose an editable SVG Form",
                        mime_types=("image/svg+xml",),filter_name="SVG vector document",
                        patterns=("*.svg","*.SVG"))
        except (ImportError,ValueError,RuntimeError):
            return 69
        if not path:return 1
    else:
        return 65
    try:
        print(json.dumps(candidate(path),ensure_ascii=True,separators=(",",":"),allow_nan=False))
    except (owner.Rejected,OSError,ValueError,OverflowError) as exc:
        # Only fixed typed refusal, never source path, XML or exception details.
        reason=str(exc) if isinstance(exc,owner.Rejected) else "INVALID_SVG"
        print(json.dumps({"reason":reason}))
        return 65
    return 0


if __name__=="__main__":
    raise SystemExit(main())
