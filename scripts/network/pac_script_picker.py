#!/usr/bin/python3
"""Explicit local GTK PAC text selection. Never evaluate or fetch script."""
import json
import os
import stat
import sys
from pathlib import Path
from contextlib import ExitStack

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
from hifi_choose_directory import prefer_native_wayland,show_over_deck

MAX_BYTES=1048576

def read_script(path):
    if (type(path) is not str or not path.startswith("/") or path.startswith("//")
        or len(path)>4096 or path!=os.path.normpath(path) or path=="/"
        or any(ord(c)<32 for c in path)):
        raise ValueError("LOCAL FILE REQUIRED")
    # Reuse the established narrow Fedora Atomic /home alias admission.
    if path.startswith("/home/"):
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"hologram"))
        from creation_archive import canonical_system_home_alias
        path=canonical_system_home_alias(path)
    def stamp(s):return (s.st_dev,s.st_ino,s.st_mode,s.st_size,s.st_mtime_ns,s.st_ctime_ns,s.st_nlink)
    with ExitStack() as stack:
        directory=os.open("/",os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC);stack.callback(os.close,directory)
        parts=Path(path).parts[1:]
        for part in parts[:-1]:
            directory=os.open(part,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=directory);stack.callback(os.close,directory)
        leaf=os.open(parts[-1],os.O_PATH|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=directory);stack.callback(os.close,leaf)
        before=os.fstat(leaf)
        if not stat.S_ISREG(before.st_mode) or before.st_size>MAX_BYTES:raise ValueError("REGULAR BOUNDED FILE REQUIRED")
        fd=os.open("/proc/self/fd/"+str(leaf),os.O_RDONLY|os.O_NONBLOCK|os.O_CLOEXEC)
        with os.fdopen(fd,"rb") as stream:
            if stamp(os.fstat(stream.fileno()))!=stamp(before):raise ValueError("SOURCE CHANGED")
            raw=stream.read(MAX_BYTES+1)
            if len(raw)!=before.st_size or len(raw)>MAX_BYTES or stamp(os.fstat(stream.fileno()))!=stamp(before):raise ValueError("SOURCE CHANGED")
    text=raw.decode("utf-8","strict")
    if "\x00" in text:raise ValueError("INVALID TEXT")
    return {"ok":True,"script":text,"bytes":len(raw)}

def choose(Gtk):
    dialog=Gtk.FileChooserDialog(title="Choose a local PAC script",action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Import",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK);dialog.set_local_only(True);dialog.set_select_multiple(False);dialog.set_create_folders(False)
    filt=Gtk.FileFilter();filt.set_name("PAC / JavaScript / Text")
    for pattern in ("*.pac","*.js","*.txt","*.PAC","*.JS","*.TXT"):filt.add_pattern(pattern)
    dialog.add_filter(filt);all_=Gtk.FileFilter();all_.set_name("All local files");all_.add_pattern("*");dialog.add_filter(all_)
    show_over_deck(dialog,"post-apollo-network-pac-import")
    try:
        return dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
    finally:dialog.destroy()

def main():
    if sys.argv[1:]==["--inspect-stdin"]:
        try:
            from credenza_picker_uri import selected_path_from_stdin
            path=selected_path_from_stdin()
        except (ValueError,UnicodeError):
            print(json.dumps({"ok":False,"code":"INVALID_LOCAL_SCRIPT"}));return 65
    elif len(sys.argv)==1:
        prefer_native_wayland()
        try:
            import gi
            gi.require_version("Gtk","3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]:raise RuntimeError()
            path=choose(Gtk)
        except (ImportError,ValueError,RuntimeError):
            print(json.dumps({"ok":False,"code":"PICKER_UNAVAILABLE"}));return 69
    else:return 65
    if not path:
        print(json.dumps({"ok":False,"code":"CANCELLED"}));return 1
    try:result=read_script(path)
    except (OSError,ValueError,UnicodeError):
        print(json.dumps({"ok":False,"code":"INVALID_LOCAL_SCRIPT"}));return 65
    print(json.dumps(result,ensure_ascii=False,separators=(",",":")),flush=True)
    return 0

if __name__=="__main__":raise SystemExit(main())
