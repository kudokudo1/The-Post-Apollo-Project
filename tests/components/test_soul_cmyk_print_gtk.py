"""Actual GTK profile selection and exact print destination via existing owner."""
import os
from pathlib import Path
import sys
import tempfile
from PIL import Image
import gi
gi.require_version("Gtk","3.0")
from gi.repository import Gtk,GLib
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import canvas_archive as owner
import cmyk_print as Print
profile=Path(os.environ.get("PA_TEST_CMYK_ICC","/usr/share/color/icc/ghostscript/default_cmyk.icc"))
assert profile.is_file()
original=Gtk.FileChooserDialog
with tempfile.TemporaryDirectory() as td:
    os.environ["XDG_DATA_HOME"]=td
    target=Path(td)/"selected-print.tiff"
    def dialog_factory(*args,**kwargs):
        dialog=original(*args,**kwargs)
        def choose():
            if dialog.get_action()==Gtk.FileChooserAction.OPEN:
                dialog.set_filename(str(profile))
            else:
                dialog.set_current_folder(td);dialog.set_current_name(target.name)
            GLib.timeout_add(900,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1]);return False
        GLib.timeout_add(900,choose)
        return dialog
    Gtk.FileChooserDialog=dialog_factory
    try:
        created=owner.run({"operation":"create-print-cmyk","width":24,"height":16,"dpi":300,"ink":[15,25,35,45]})
        assert created["ok"],created
        edited=owner.run({"operation":"patch-print-cmyk","image":created["image"],"rect":[0,0,24,16],"ink":[61,71,81,91]})
        exported=owner.run({"operation":"export-print-cmyk","image":edited["image"],"name":"Print"})
        assert exported=={"ok":True,"name":target.name},exported
    finally:Gtk.FileChooserDialog=original
    with Image.open(target) as result:
        assert result.mode=="CMYK" and result.info["icc_profile"]==profile.read_bytes() and result.getpixel((0,0))==(61,71,81,91)
    prior=set(p.name for p in owner.asset_folder(owner.folder(False),False).iterdir())
    def cancel(*args,**kwargs):
        dialog=original(*args,**kwargs)
        GLib.timeout_add(500,lambda:(dialog.response(Gtk.ResponseType.CANCEL),False)[1]);return dialog
    Gtk.FileChooserDialog=cancel
    try:
        try:owner.run({"operation":"create-print-cmyk","width":24,"height":16,"dpi":300,"ink":[0,0,0,0]})
        except owner.Refused as error:assert str(error)=="PRINT_CMYK_SELECTION_CANCELLED"
        else:raise AssertionError("cancel accepted")
    finally:Gtk.FileChooserDialog=original
    assert set(p.name for p in owner.asset_folder(owner.folder(False),False).iterdir())==prior
print("SOUL_CMYK_GTK_PASS actual profile chooser, exact native TIFF destination and cancellation")
