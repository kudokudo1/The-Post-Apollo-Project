#!/usr/bin/python3
"""One explicit GTK local font selection; bounded exact bytes and no path receipt."""
import base64
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import stat
import struct
import sys
import unicodedata

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "media"))
from hifi_choose_directory import prefer_native_wayland, show_over_deck

MAX_BYTES = 2 * 1024 * 1024

def require(ok):
    if not ok:
        raise ValueError("INVALID FONT")

def read_font(path):
    require(type(path) is str and 0 < len(path) <= 4096 and "\x00" not in path
            and path.startswith("/") and not path.startswith("//") and path != "/"
            and path == os.path.normpath(path)
            and Path(path).suffix.lower() in (".ttf", ".otf"))
    # Same narrowly verified Fedora Atomic system alias as Archive. No
    # arbitrary symlinks are followed in the user's selected path.
    from creation_archive import canonical_system_home_alias
    path = canonical_system_home_alias(path)
    with ExitStack() as stack:
        directory = os.open("/", os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        stack.callback(os.close, directory)
        parts = Path(path).parts[1:]
        for part in parts[:-1]:
            directory = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=directory)
            stack.callback(os.close, directory)
        checked = os.open(parts[-1], os.O_PATH | os.O_NOFOLLOW, dir_fd=directory)
        stack.callback(os.close, checked)
        info = os.fstat(checked)
        require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1 and 0 < info.st_size <= MAX_BYTES)
        fd = os.open(f"/proc/self/fd/{checked}", os.O_RDONLY | os.O_NONBLOCK)
        file = stack.enter_context(os.fdopen(fd, "rb"))
        stamp = lambda x:(x.st_dev,x.st_ino,x.st_size,x.st_mtime_ns,x.st_ctime_ns,x.st_nlink)
        require(stamp(os.fstat(fd)) == stamp(info))
        raw = file.read(MAX_BYTES + 1)
        require(len(raw) == info.st_size and stamp(os.fstat(fd)) == stamp(info))
        return raw

def inspect(raw):
    """Conservative single SFNT admission. Qt is still the actual decoder.
    Parse every family alias used by Qt before registering application-local data."""
    require(type(raw) is bytes and 12 <= len(raw) <= MAX_BYTES)
    kind = {b"\x00\x01\x00\x00":"TTF", b"OTTO":"OTF"}.get(raw[:4])
    require(kind)
    count, = struct.unpack_from(">H", raw, 4)
    require(1 <= count <= 128 and 12+16*count <= len(raw))
    tables = {}
    ranges = []
    for i in range(count):
        tag, _checksum, offset, size = struct.unpack_from(">4sIII", raw, 12+i*16)
        require(tag not in tables and offset >= 12+16*count and offset % 4 == 0
                and size <= len(raw)-offset)
        tables[tag] = (offset, size)
        if size:
            ranges.append((offset, offset+size))
    ranges.sort()
    require(all(a[1] <= b[0] for a,b in zip(ranges,ranges[1:])))
    require(all(tag in tables for tag in (b"name",b"head",b"maxp",b"cmap",b"hhea",b"hmtx")))
    require((b"glyf" in tables and b"loca" in tables) if kind=="TTF" else (b"CFF " in tables or b"CFF2" in tables))
    start, length = tables[b"name"]
    data = raw[start:start+length]
    require(len(data)>=6)
    version,names,storage = struct.unpack_from(">HHH", data)
    require(version in (0,1) and 1<=names<=512 and 6+12*names<=storage<=len(data))
    families=set()
    for i in range(names):
        platform,encoding,_language,identity,size,offset = struct.unpack_from(">HHHHHH",data,6+12*i)
        require(offset+size<=len(data)-storage)
        if identity not in (1,4,6,16,21):
            continue
        encoded=data[storage+offset:storage+offset+size]
        if platform in (0,3):
            require(size%2==0)
            value=encoded.decode("utf-16-be")
        elif platform==1 and encoding==0:
            value=encoded.decode("mac_roman")
        else:
            raise ValueError("UNSUPPORTED FONT NAME")
        require(0<len(value)<=128 and value==value.strip()
                and not any(unicodedata.category(ch).startswith("C") for ch in value))
        families.add(value)
    require(1<=len(families)<=64)
    return {"version":1,"format":kind,"aliases":sorted(families),
            "sha256":hashlib.sha256(raw).hexdigest(),"size":len(raw),
            "data":base64.b64encode(raw).decode("ascii")}

def choose(Gtk):
    dialog=Gtk.FileChooserDialog(title="Choose a local preview font",action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Select",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK)
    dialog.set_local_only(True);dialog.set_select_multiple(False);dialog.set_create_folders(False)
    filter_=Gtk.FileFilter();filter_.set_name("TrueType / OpenType")
    for pattern in ("*.ttf","*.otf","*.TTF","*.OTF"):
        filter_.add_pattern(pattern)
    dialog.add_filter(filter_)
    show_over_deck(dialog)
    try:
        return dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
    finally:
        dialog.destroy()

def main():
    if len(sys.argv)==3 and sys.argv[1]=="--inspect-uri":
        try:
            from credenza_picker_uri import local_path
            path=local_path(sys.argv[2])
        except (ValueError,UnicodeError):return 65
    elif len(sys.argv)==1:
        prefer_native_wayland()
        try:
            import gi
            gi.require_version("Gtk","3.0")
            from gi.repository import Gtk
            if not Gtk.init_check([])[0]: return 70
            path=choose(Gtk)
        except (ImportError,ValueError,RuntimeError):return 71
    else:return 65
    if not path:return 1
    try:
        result=inspect(read_font(path))
    except (OSError,ValueError,struct.error,UnicodeError): return 65
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))
    return 0

if __name__=="__main__":
    raise SystemExit(main())
