"""Hosted disposable test instrumentation only; selects a real GTK Save dialog."""
import os
if os.environ.get("SOUL_TEST_EXPORT_PATH"):
    from pathlib import Path
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk, GLib
    original=Gtk.FileChooserDialog
    target=Path(os.environ["SOUL_TEST_EXPORT_PATH"])
    def fixture(*args,**kwargs):
        dialog=original(*args,**kwargs)
        def select():
            dialog.set_current_folder(str(target.parent))
            dialog.set_current_name(target.name)
            GLib.timeout_add(750,lambda:(dialog.response(Gtk.ResponseType.OK),False)[1])
            return False
        GLib.timeout_add(1000,select)
        return dialog
    Gtk.FileChooserDialog=fixture
