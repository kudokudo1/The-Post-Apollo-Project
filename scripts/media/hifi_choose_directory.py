#!/usr/bin/python3
"""One local directory choice in a GTK process, not in QuickShell."""
import json
import os
import sys

CANCEL = 1
INVALID = 65
UNAVAILABLE = 69


def checked_directory(path):
    """Match Hi-Fi's path policy without trimming, decoding or realpath."""
    if not isinstance(path, str) or not path.startswith("/") or path == "/":
        return None
    if any(ord(char) < 32 or char in '"\\' for char in path):
        return None
    try:
        if len(path.encode("utf-16-le")) > 4000 or not os.path.isdir(path):
            return None
    except (OSError, UnicodeError):
        return None
    return path


def choose(gtk, parent_folder):
    dialog = gtk.FileChooserDialog(
        title="Choose your local Hi-Fi music folder",
        action=gtk.FileChooserAction.SELECT_FOLDER,
    )
    dialog.add_buttons("_Cancel", gtk.ResponseType.CANCEL, "_Select", gtk.ResponseType.OK)
    dialog.set_default_response(gtk.ResponseType.OK)
    dialog.set_local_only(True)
    dialog.set_select_multiple(False)
    dialog.set_create_folders(False)
    if parent_folder:
        dialog.set_current_folder(parent_folder)
    try:
        if dialog.run() != gtk.ResponseType.OK:
            return CANCEL, None
        folder = checked_directory(dialog.get_filename())
        return (0, folder) if folder else (INVALID, None)
    finally:
        dialog.destroy()


def main(argv):
    if len(argv) != 1:
        return INVALID
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk
        if not Gtk.init_check([])[0]:
            return UNAVAILABLE
        code, folder = choose(Gtk, checked_directory(argv[0]))
    except (ImportError, ValueError, RuntimeError):
        return UNAVAILABLE
    if code == 0:
        print(json.dumps({"version": 1, "folder": folder}, ensure_ascii=True))
    return code


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
