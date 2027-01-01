"""Hosted disposable test instrumentation only; selects the real GTK Save dialog."""
import os
if os.environ.get("SOUL_TEST_EXPORT_PATH"):
    from pathlib import Path
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk, GLib, Gdk
    original=Gtk.Dialog
    target=Path(os.environ["SOUL_TEST_EXPORT_PATH"])
    def find(widget,name):
        if widget.get_name()==name:return widget
        if isinstance(widget,Gtk.Container):
            for child in widget.get_children():
                hit=find(child,name)
                if hit:return hit
        return None
    def fixture(*args,**kwargs):
        dialog=original(*args,**kwargs)
        if kwargs.get("title")!="Save Canvas artwork as":return dialog
        def select():
            folder=find(dialog,"soul-save-folder");entry=find(dialog,"soul-save-filename")
            if not folder or not entry:return True
            folder.set_current_folder(str(target.parent));entry.set_text(target.name)
            def confirm():
                width,height=dialog.get_size()
                screen=Gdk.Display.get_default().get_monitor(0).get_geometry()
                assert width<=screen.width and height<=screen.height,(width,height,screen.width,screen.height)
                for child in (entry,dialog.get_widget_for_response(Gtk.ResponseType.OK),dialog.get_widget_for_response(Gtk.ResponseType.CANCEL)):
                    x,y=child.translate_coordinates(dialog,0,0)
                    assert child.get_mapped() and x>=0 and y>=0 and x+child.get_allocated_width()<=width and y+child.get_allocated_height()<=height,(x,y,width,height)
                dialog.get_widget_for_response(Gtk.ResponseType.OK).clicked();return False
            GLib.timeout_add(750,confirm)
            return False
        GLib.timeout_add(1000,select)
        return dialog
    Gtk.Dialog=fixture
