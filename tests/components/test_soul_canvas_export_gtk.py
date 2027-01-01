"""Actual isolated GTK Save chooser: filename and commit controls remain in bounds."""
import os
from pathlib import Path
import sys
import tempfile
from PIL import Image
import gi
gi.require_version("Gtk","3.0")
from gi.repository import Gtk, Gdk, GLib
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/soul"))
import canvas_export as export
meta={"format":"png","width":2,"height":2,"dpi":300,"paper":None,"name":"Fixture"}
original=export.build_save_dialog
observed=[]
with tempfile.TemporaryDirectory() as directory:
    target=Path(directory)/"selected.png"
    def dialog_factory(*args,**kwargs):
        dialog,entry,folder=original(*args,**kwargs)
        def select():
            folder.set_current_folder(directory)
            entry.set_text(target.name)
            def confirm():
                width,height=dialog.get_size()
                screen=Gdk.Display.get_default().get_monitor(0).get_geometry()
                assert width<=screen.width and height<=screen.height,(width,height,screen.width,screen.height)
                for child in (entry,dialog.get_widget_for_response(Gtk.ResponseType.OK),dialog.get_widget_for_response(Gtk.ResponseType.CANCEL)):
                    x,y=child.translate_coordinates(dialog,0,0)
                    assert child.get_mapped() and child.get_sensitive() and x>=0 and y>=0 and x+child.get_allocated_width()<=width and y+child.get_allocated_height()<=height,(child.get_name(),x,y,width,height)
                observed.append((width,height))
                dialog.get_widget_for_response(Gtk.ResponseType.OK).clicked()
                return False
            GLib.timeout_add(800,confirm)
            return False
        GLib.timeout_add(500,select)
        return dialog,entry,folder
    export.build_save_dialog=dialog_factory
    try:chosen=export.choose(meta)
    finally:export.build_save_dialog=original
    assert observed and chosen==str(target),chosen
    export.write_new(chosen,meta,Image.new("RGBA",(2,2),(20,30,40,128)))
    with Image.open(target) as result:assert result.getpixel((0,0))==(20,30,40,128)
    def cancel(*args,**kwargs):
        dialog,entry,folder=original(*args,**kwargs)
        GLib.timeout_add(400,lambda:(dialog.get_widget_for_response(Gtk.ResponseType.CANCEL).clicked(),False)[1])
        return dialog,entry,folder
    export.build_save_dialog=cancel
    try:assert export.choose(meta) is None
    finally:export.build_save_dialog=original
    assert list(Path(directory).iterdir())==[target]
print("SOUL_EXPORT_GTK_PASS real local Save chooser, pinned filename/action geometry",observed,"exact file and Cancel")
