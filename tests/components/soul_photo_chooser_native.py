"""Private GTK chooser fixture. The real dialog is selected through its GTK API."""
import importlib.util
import io
import os
from pathlib import Path
import sys

from PIL import Image
import gi
gi.require_version("Gtk","3.0")
from gi.repository import Gtk, GLib

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import creation_picture_picker
spec=importlib.util.spec_from_file_location("canvas_archive",ROOT/"scripts/soul/canvas_archive.py")
owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
fixture=Path(os.environ["SOUL_TEST_PHOTO"]).resolve()
original=Gtk.FileChooserDialog

def actual_dialog(*args,**kwargs):
    dialog=original(*args,**kwargs)
    def select():
        if not dialog.set_filename(str(fixture)):
            dialog.response(Gtk.ResponseType.CANCEL)
        else:
            GLib.timeout_add(250,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1])
        return False
    GLib.timeout_add(1000,select)
    return dialog

Gtk.FileChooserDialog=actual_dialog
try:
    raw=owner.chosen_photo_bytes()
finally:
    Gtk.FileChooserDialog=original
assert raw==fixture.read_bytes()
record=owner.admit_picture(raw)
assert record["ok"] and record["image"]["width"]==64 and record["image"]["height"]==48
print("SOUL_PHOTO_CHOOSER_NATIVE_PASS local_selected_bytes=1 exact_dimensions=1 asset_receipt=1")
