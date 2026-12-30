#!/usr/bin/env python3
"""Actual source-pinned GTK3/GTK4 private provider and computed color witness.

Run only in disposable Xvfb. Never touch user theme/settings/directories.
"""
import hashlib,json,sys,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/hologram"))
import neon_retro_preview as adapter

target,source=sys.argv[1],Path(sys.argv[2])
assert target in adapter.TARGETS
for row in adapter.sources(target):
    data=(source/row["path"]).read_bytes()
    blob=hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
    assert blob==row["blobSha"],(row,blob)

import gi
version="4.0" if target=="gtk4" else "3.0"
gi.require_version("Gtk",version)
from gi.repository import Gtk,Gio,GLib,Gdk
if target=="gtk4":
    Gtk.init()
else:
    Gtk.init([])
    resource=Gio.Resource.load(str(source/"gtk-3.20/gtk.gresource"))
    Gio.resources_register(resource)
    name="gtk-dark.css" if target=="gtk3-dark" else "gtk.css"
    raw=Gio.resources_lookup_data("/org/numixproject/gtk-3.20/dist/"+name,Gio.ResourceLookupFlags.NONE).get_data()
    assert raw==(source/"gtk-3.20/dist"/name).read_bytes()

base=Gtk.CssProvider()
base.load_from_path(str(source/("gtk-4.0/gtk.css" if target=="gtk4" else "gtk-3.20/"+name)))
if target=="gtk4":
    display=Gdk.Display.get_default();assert display is not None
    def add(provider,priority):Gtk.StyleContext.add_provider_for_display(display,provider,priority)
    def remove(provider):Gtk.StyleContext.remove_provider_for_display(display,provider)
else:
    screen=Gdk.Screen.get_default();assert screen is not None
    def add(provider,priority):Gtk.StyleContext.add_provider_for_screen(screen,provider,priority)
    def remove(provider):Gtk.StyleContext.remove_provider_for_screen(screen,provider)
add(base,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)

win=Gtk.Window()
win.set_default_size(320,220)
box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=8)
label=Gtk.Label(label="Neon Retro native specimen")
button=Gtk.Button(label="Button")
entry=Gtk.Entry()
if target=="gtk4":
    for child in (label,button,entry):box.append(child)
    win.set_child(box);win.present()
else:
    for child in (label,button,entry):box.pack_start(child,True,True,0)
    win.add(box);win.show_all()

def settle():
    ctx=GLib.MainContext.default()
    start=time.monotonic()
    while time.monotonic()-start<.3:
        while ctx.pending():ctx.iteration(False)
        time.sleep(.01)
def rgba(color):return tuple(round(255*getattr(color,k)) for k in ("red","green","blue","alpha"))
def rgb(hex):return tuple(bytes.fromhex(hex[1:]))+(255,)
def lookup(widget,key):
    ok,color=widget.get_style_context().lookup_color(key)
    assert ok,key
    return rgba(color)
def ink(widget):
    ctx=widget.get_style_context()
    return rgba(ctx.get_color() if target=="gtk4" else ctx.get_color(Gtk.StateFlags.NORMAL))
settle()
key="rice_cyan" if target=="gtk4" else "theme_fg_color"
original="#55CFCA" if target in ("gtk4","gtk3-dark") else "#31193A"
assert lookup(label,key)==rgb(original),(target,key,lookup(label,key))
before=ink(label)
palette=json.loads((ROOT/"services/hologram/OriginalPaletteV1.json").read_text())["palette"]
palette.update(cyan="#194BE3",dark="#8242A1",magenta="#E27613",orange="#25CD6E")
mappings,css=adapter.project(palette,target)
overlay=Gtk.CssProvider()
errors=[]
overlay.connect("parsing-error",lambda *args:errors.append(str(args[-1])))
overlay.load_from_data(css.encode("utf-8"))
assert not errors,errors
add(overlay,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION+1)
settle()
expected="#8242A1" if target=="gtk3-light" else "#194BE3"
assert lookup(label,key)==rgb(expected)
assert ink(label)==rgb(expected) and ink(label)!=before,(target,ink(label),before,expected)
for row in mappings:
    assert lookup(label,row["property"])==rgb(row["value"]),row
# Remove only this process-local overlay; original source remains loaded.
remove(overlay);settle()
assert lookup(label,key)==rgb(original) and ink(label)==before
if target=="gtk4":win.destroy()
else:win.destroy();Gio.resources_unregister(resource)
print("NEON_RETRO_NATIVE_PASS",target,original,expected,"restore exact")
