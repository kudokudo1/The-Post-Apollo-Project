#!/usr/bin/python3
"""Choose or reverify one explicitly selected ordinary local MP4."""
import json
import os
from pathlib import Path
import stat
import sys

from local_embedded_cover import cover_from_fd
from hifi_choose_directory import CANCEL, INVALID, UNAVAILABLE, prefer_native_wayland, show_over_deck


def exact(path, reject_executable=False, *, decorate=False, expected_shelf=None):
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
        if expected_shelf is not None and expected_shelf != (info.st_size, info.st_mtime_ns // 1_000_000_000):
            raise ValueError("Shelf row changed")
        cover = cover_from_fd(fd, ["-f", "mov", "-enable_drefs", "0", "-use_absolute_path", "0"]) if decorate else ""
        final = target.lstat()
        if (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns) != (
                final.st_dev, final.st_ino, final.st_size, final.st_mtime_ns, final.st_ctime_ns):
            raise ValueError("file changed during import")
    finally:
        os.close(fd)
    return {"path": str(target), "uri": target.as_uri(), "name": target.name,
            "fileSizeBytes": info.st_size, "coverPng": cover or "",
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
        return 0, exact(dialog.get_filename(), decorate=True)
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
            value = exact(args[1], reject_executable=True, decorate=True,
                          expected_shelf=(int(args[3]), int(args[4])))
            status = 0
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
