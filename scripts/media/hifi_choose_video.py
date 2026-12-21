#!/usr/bin/python3
"""Choose or reverify one explicitly selected ordinary local MP4."""
import json
import os
from pathlib import Path
import stat
import sys

from hifi_choose_directory import CANCEL, INVALID, UNAVAILABLE, prefer_native_wayland, show_over_deck


def exact(path, reject_executable=False):
    target = Path(path)
    if (not target.is_absolute() or target.suffix.lower() != ".mp4"
            or any(ord(c) < 32 for c in path) or len(os.fsencode(path)) > 4096
            or target.resolve(strict=True) != target):
        raise ValueError("local MP4 required")
    fd = os.open(target, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        info = os.fstat(fd)
        if (not stat.S_ISREG(info.st_mode) or info.st_size < 12
                or (reject_executable and info.st_mode & 0o111)):
            raise ValueError("invalid MP4 input")
        if os.read(fd, 12)[4:8] != b"ftyp":
            raise ValueError("file is not an MP4 container")
    finally:
        os.close(fd)
    return {"path": str(target), "uri": target.as_uri(), "name": target.name,
            "fileSizeBytes": info.st_size,
            "identity": ":".join(str(x) for x in (info.st_dev, info.st_ino, info.st_size,
                                                      info.st_mtime_ns, info.st_ctime_ns))}


def choose():
    prefer_native_wayland()
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk
        if not Gtk.init_check([])[0]:
            return UNAVAILABLE, None
    except (ImportError, ValueError, RuntimeError):
        return UNAVAILABLE, None
    dialog = Gtk.FileChooserDialog(title="Choose a local MP4 for Hi-Fi",
                                   action=Gtk.FileChooserAction.OPEN)
    dialog.add_buttons("_Cancel", Gtk.ResponseType.CANCEL, "_Choose", Gtk.ResponseType.OK)
    dialog.set_local_only(True)
    filt = Gtk.FileFilter()
    filt.set_name("Local MP4 video")
    filt.add_pattern("*.[mM][pP]4")
    dialog.add_filter(filt)
    show_over_deck(dialog)
    try:
        if dialog.run() != Gtk.ResponseType.OK:
            return CANCEL, None
        return 0, exact(dialog.get_filename())
    finally:
        dialog.destroy()


def main(args):
    try:
        if args == ["--choose"]:
            status, value = choose()
        elif len(args) == 5 and args[0] == "--inspect-shelf":
            target, folder = Path(args[1]), Path(args[2])
            home = Path.home()
            if folder not in (home, home / "Music", home / "Videos") or target.parent != folder:
                return INVALID
            value = exact(args[1], reject_executable=True)
            # Match the explicit row's metadata as well as pinning the exact
            # private file identity for the normal Optical Play revalidation.
            status = 0 if (value["fileSizeBytes"] == int(args[3])
                          and int(value["identity"].split(":")[3]) // 1_000_000_000 == int(args[4])) else INVALID
        elif len(args) == 3 and args[0] == "--verify":
            value = exact(args[1])
            status = 0 if value["identity"] == args[2] else INVALID
        else:
            return INVALID
        if status == 0:
            print(json.dumps(value, ensure_ascii=True))
        return status
    except (OSError, ValueError, TypeError, RuntimeError):
        return INVALID


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
