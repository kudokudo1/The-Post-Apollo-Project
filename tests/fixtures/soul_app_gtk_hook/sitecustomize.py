"""Disposable actual installed-app chooser selection, no production hook."""
import os
if os.environ.get("SOUL_TEST_APP_ID"):
    import gi
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk, GLib
    original=Gtk.AppChooserDialog.new_for_content_type
    def selected(*args):
        dialog=original(*args)
        def confirm():
            app=dialog.get_app_info()
            if not app or app.get_id()!=os.environ["SOUL_TEST_APP_ID"]:return True
            dialog.response(Gtk.ResponseType.OK);return False
        GLib.timeout_add(400,confirm);return dialog
    Gtk.AppChooserDialog.new_for_content_type=selected
