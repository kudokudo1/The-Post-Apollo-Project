"""Real isolated GTK Save chooser selected through its native API."""
import os
from pathlib import Path
import sys
import tempfile
from PIL import Image
import gi
gi.require_version("Gtk","3.0")
from gi.repository import Gtk, GLib
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_export as export
meta={"format":"png","width":2,"height":2,"dpi":300,"paper":None,"name":"Fixture"}
original=Gtk.FileChooserDialog
with tempfile.TemporaryDirectory() as directory:
    target=Path(directory)/"selected.png"
    def dialog_factory(*args,**kwargs):
        dialog=original(*args,**kwargs)
        def select():
            dialog.set_current_folder(directory)
            dialog.set_current_name(target.name)
            GLib.timeout_add(800,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1])
            return False
        GLib.timeout_add(1000,select)
        return dialog
    Gtk.FileChooserDialog=dialog_factory
    try:
        chosen=export.choose(meta)
    finally:
        Gtk.FileChooserDialog=original
    assert chosen==str(target),chosen
    export.write_new(chosen,meta,Image.new("RGBA",(2,2),(20,30,40,128)))
    with Image.open(target) as result:assert result.getpixel((0,0))==(20,30,40,128)
    def cancel(*args,**kwargs):
        dialog=original(*args,**kwargs)
        GLib.timeout_add(400,lambda:(dialog.response(Gtk.ResponseType.CANCEL),False)[1])
        return dialog
    Gtk.FileChooserDialog=cancel
    try:
        assert export.choose(meta) is None
    finally:
        Gtk.FileChooserDialog=original
    assert list(Path(directory).iterdir())==[target]
print("SOUL_EXPORT_GTK_PASS real local Save chooser, exact chosen file, cancel writes nothing")
