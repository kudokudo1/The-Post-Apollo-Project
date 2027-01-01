#!/usr/bin/python3
"""Choose a local certificate/key/PAC file; no secret contents are read or logged."""
import json
import os
import stat
import sys
from pathlib import Path
from contextlib import ExitStack

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
from hifi_choose_directory import prefer_native_wayland,show_over_deck

KINDS={"ca":"CA certificate","client":"client certificate","key":"private key","pac":"EAP-FAST PAC file"}

def validate(path):
    if (type(path) is not str or not path.startswith("/") or path.startswith("//")
        or len(path)>4096 or path!=os.path.normpath(path) or path=="/"
        or any(ord(c)<32 for c in path)):
        raise ValueError("LOCAL FILE REQUIRED")
    if path.startswith("/home/"):
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"hologram"))
        from creation_archive import canonical_system_home_alias
        path=canonical_system_home_alias(path)
    with ExitStack() as stack:
        d=os.open("/",os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC);stack.callback(os.close,d)
        parts=Path(path).parts[1:]
        for part in parts[:-1]:
            d=os.open(part,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=d);stack.callback(os.close,d)
        fd=os.open(parts[-1],os.O_PATH|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=d);stack.callback(os.close,fd)
        s=os.fstat(fd)
        if not stat.S_ISREG(s.st_mode) or s.st_size==0 or s.st_size>16*1024*1024:
            raise ValueError("REGULAR BOUNDED FILE REQUIRED")
    return path

def choose(Gtk,kind):
    dialog=Gtk.FileChooserDialog(title="Choose "+KINDS[kind],action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Choose",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK);dialog.set_local_only(True);dialog.set_select_multiple(False);dialog.set_create_folders(False)
    show_over_deck(dialog,"post-apollo-network-enterprise-file")
    try:return dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
    finally:dialog.destroy()

def main():
    if len(sys.argv)==3 and sys.argv[1] in KINDS and sys.argv[2]=="--inspect-stdin":
        try:
            from credenza_picker_uri import selected_path_from_stdin
            path=selected_path_from_stdin()
        except (ValueError,UnicodeError):
            print(json.dumps({"ok":False,"code":"INVALID_LOCAL_FILE"}));return 65
    elif len(sys.argv)==2 and sys.argv[1] in KINDS:
        prefer_native_wayland()
        try:
            import gi
            gi.require_version("Gtk","3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]:raise RuntimeError()
            path=choose(Gtk,sys.argv[1])
        except (ImportError,ValueError,RuntimeError):
            print(json.dumps({"ok":False,"code":"PICKER_UNAVAILABLE"}));return 69
    else:return 65
    if not path:
        print(json.dumps({"ok":False,"code":"CANCELLED"}));return 1
    try:path=validate(path)
    except (OSError,ValueError,UnicodeError):
        print(json.dumps({"ok":False,"code":"INVALID_LOCAL_FILE"}));return 65
    print(json.dumps({"ok":True,"path":path},ensure_ascii=False,separators=(",",":")),flush=True)
    return 0

if __name__=="__main__":raise SystemExit(main())

