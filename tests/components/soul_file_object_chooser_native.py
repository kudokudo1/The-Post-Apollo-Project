"""Actual shared local GTK chooser operated only on a synthetic private PNG."""
import importlib.util, os, sys
from pathlib import Path
import gi
gi.require_version("Gtk","3.0")
from gi.repository import Gtk, GLib
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("canvas_archive",ROOT/"scripts/soul/canvas_archive.py")
owner=importlib.util.module_from_spec(spec);spec.loader.exec_module(owner)
fixture=Path(os.environ["SOUL_TEST_PHOTO"]).resolve()
original=Gtk.FileChooserDialog
cancel=False
def actual_dialog(*args,**kwargs):
    dialog=original(*args,**kwargs)
    assert kwargs["title"]=="Choose a local File Object source"
    def select():
        if cancel or not dialog.set_filename(str(fixture)):dialog.response(Gtk.ResponseType.CANCEL)
        else:GLib.timeout_add(250,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1])
        return False
    GLib.timeout_add(800,select)
    return dialog
Gtk.FileChooserDialog=actual_dialog
try:
    r=owner.run({"operation":"import-file-object-photo"})
    assert r["ok"] and r["image"]["width"]==64 and r["image"]["height"]==48
    assert r["source"].endswith("/"+r["image"]["sha256"]+".png")
    before=list(owner.asset_folder(owner.folder(False),False).iterdir())
    cancel=True
    try:owner.run({"operation":"import-file-object-photo"})
    except owner.Refused:pass
    else:raise AssertionError("cancel did not refuse")
    assert list(owner.asset_folder(owner.folder(False),False).iterdir())==before
finally:Gtk.FileChooserDialog=original
print("SOUL_FILE_OBJECT_CHOOSER_PASS actual local GTK choice, managed digest, cancellation no new asset")
