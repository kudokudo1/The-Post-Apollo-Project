#!/usr/bin/env python3
"""Automate real GTK picker only in disposable copy; production has no override."""
from pathlib import Path
import sys
from PIL import Image
root,work=map(Path,sys.argv[1:])
valid=work/"selected.png";invalid=work/"invalid.png";marker=work/"selection-count"
image=Image.new("RGBA",(64,64),(0,0,0,0))
image.paste("#FF981F",(10,10,28,54));image.paste("#00D7EB",(36,10,54,54));image.save(valid)
invalid.write_bytes(b"not a PNG")
script=(root/"scripts/hologram/creation_picture_picker.py").read_text()
automation=f"""
    from gi.repository import GLib
    marker=Path({str(marker)!r})
    count=int(marker.read_text()) if marker.exists() else 0
    marker.write_text(str(count+1))
    selected={str(valid)!r} if count==0 else {str(invalid)!r}
    selected_once=False
    def select_fixture():
        nonlocal selected_once
        if count>=2:
            dialog.response(Gtk.ResponseType.CANCEL);return False
        if not selected_once:
            if count==1:
                any_file=Gtk.FileFilter();any_file.set_name("Fixture");any_file.add_pattern("*")
                dialog.add_filter(any_file);dialog.set_filter(any_file)
            selected_once=dialog.set_filename(selected)
            return True
        if dialog.get_filename()!=selected:return True
        dialog.response(Gtk.ResponseType.OK);return False
    GLib.timeout_add(180,select_fixture)
"""
needle="    try:\n        if dialog.run()";assert needle in script
(work/"candidate/scripts/hologram/creation_picture_picker.py").write_text(script.replace(needle,automation+needle))
