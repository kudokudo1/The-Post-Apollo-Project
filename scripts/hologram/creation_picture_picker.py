#!/usr/bin/python3
"""Explicit local image choice, in a separate GTK process like Hi-Fi's picker.

No image pathname is returned to the shell. The owner receives the bounded
read-only generator's exact receipt and a small thumbnail of the same bytes.
"""
import base64
import io
import json
import os
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "media"))
from hifi_choose_directory import prefer_native_wayland, show_over_deck


def choose(Gtk, title="Choose a local Palette picture",
           mime_types=("image/png", "image/jpeg", "image/webp"), filter_name="PNG, JPEG, WebP", patterns=()):
    dialog = Gtk.FileChooserDialog(title=title,
                                   action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel", Gtk.ResponseType.CANCEL, "_Select", Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK)
    dialog.set_local_only(True)
    dialog.set_select_multiple(False)
    dialog.set_create_folders(False)
    file_filter = Gtk.FileFilter()
    file_filter.set_name(filter_name)
    for mime in mime_types:
        file_filter.add_mime_type(mime)
    for pattern in patterns:
        file_filter.add_pattern(pattern)
    dialog.add_filter(file_filter)
    show_over_deck(dialog)
    try:
        if dialog.run() != Gtk.ResponseType.OK:
            return None
        return dialog.get_filename()
    finally:
        dialog.destroy()


def candidate(path):
    import picture_palette_candidate as owner
    raw = owner.read_picture(path)
    receipt = owner.preview_image(raw)
    # Reuse the same already verified bytes, never reopen the chosen path.
    with owner.Image.open(io.BytesIO(raw), formats=owner.SUPPORTED_FORMATS) as picture:
        picture.thumbnail((112, 80))
        with picture.convert("RGBA") as thumbnail:
            buf = io.BytesIO()
            thumbnail.save(buf, format="PNG")
    return {"version": 1, "preview": receipt,
            "thumbnail": base64.b64encode(buf.getvalue()).decode("ascii")}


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
            gi.require_version("Gtk", "3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]:
                return 69
            path = choose(Gtk)
        except (ImportError, ValueError, RuntimeError):
            return 69
    else:return 65
    if not path:
        return 1
    try:
        import picture_palette_candidate as owner
    except ImportError:
        return 78
    try:
        result = candidate(path)
    except (owner.Rejected, OSError, ValueError):
        return 65
    print(json.dumps(result, ensure_ascii=True, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
