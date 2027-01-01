#!/usr/bin/python3
"""Explicit local bounded Team JSON import. Never evaluates or starts teamd."""
import json,sys
from pac_script_picker import read_script,prefer_native_wayland,show_over_deck
MAX_BYTES=8192

def read_json(path):
    result=read_script(path)
    if result["bytes"]>MAX_BYTES:raise ValueError("TEAM JSON LIMIT")
    def pairs(items):
        d={}
        for k,v in items:
            if k in d:raise ValueError("DUPLICATE KEY")
            d[k]=v
        return d
    data=json.loads(result["script"],object_pairs_hook=pairs,parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
    if not isinstance(data,dict):raise ValueError("OBJECT REQUIRED")
    return {"ok":True,"raw":result["script"],"bytes":result["bytes"]}

def main():
    if sys.argv[1:]==["--inspect-stdin"]:
        try:
            from credenza_picker_uri import selected_path_from_stdin
            print(json.dumps(read_json(selected_path_from_stdin()),ensure_ascii=False,separators=(",",":")));return 0
        except (OSError,ValueError,UnicodeError,RecursionError):
            print(json.dumps({"ok":False,"code":"INVALID_LOCAL_JSON"}));return 65
    if len(sys.argv)!=1:return 65
    prefer_native_wayland()
    try:
        import gi;gi.require_version("Gtk","3.0");from gi.repository import Gtk
        if not Gtk.init_check([])[0]:raise RuntimeError()
        dialog=Gtk.FileChooserDialog(title="Choose a local Team JSON configuration",action=Gtk.FileChooserAction.OPEN)
        dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Import",Gtk.ResponseType.OK);dialog.set_default_response(Gtk.ResponseType.OK);dialog.set_local_only(True);dialog.set_select_multiple(False);dialog.set_create_folders(False)
        f=Gtk.FileFilter();f.set_name("JSON files");f.add_pattern("*.json");f.add_pattern("*.JSON");dialog.add_filter(f)
        show_over_deck(dialog,"post-apollo-network-team-import")
        try:path=dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
        finally:dialog.destroy()
        if not path:print(json.dumps({"ok":False,"code":"CANCELLED"}));return 1
        print(json.dumps(read_json(path),ensure_ascii=False,separators=(",",":")));return 0
    except (OSError,ValueError,UnicodeError,RuntimeError,ImportError,RecursionError):print(json.dumps({"ok":False,"code":"INVALID_LOCAL_JSON"}));return 65
if __name__=="__main__":raise SystemExit(main())
