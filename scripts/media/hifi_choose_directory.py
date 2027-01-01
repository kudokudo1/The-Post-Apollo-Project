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


def show_over_deck(dialog, namespace="post-apollo-hifi-folder"):
    """The Deck is a layer-shell overlay, above normal Wayland windows."""
    if not os.environ.get("WAYLAND_DISPLAY"):
        return
    try:
        import gi
        gi.require_version("GtkLayerShell", "0.1")
        from gi.repository import GtkLayerShell as layer
    except (ImportError, ValueError):
        return
    if not layer.is_supported():
        return
    layer.init_for_window(dialog)
    layer.set_namespace(dialog, namespace)
    layer.set_layer(dialog, layer.Layer.OVERLAY)
    layer.set_exclusive_zone(dialog, 0)
    layer.set_keyboard_mode(dialog, layer.KeyboardMode.EXCLUSIVE)


def choose(gtk, parent_folder, title="Choose your local Hi-Fi music folder", namespace="post-apollo-hifi-folder"):
    dialog = gtk.FileChooserDialog(
        title=title,
        action=gtk.FileChooserAction.SELECT_FOLDER,
    )
    dialog.add_buttons("_Cancel", gtk.ResponseType.CANCEL, "_Select", gtk.ResponseType.OK)
    dialog.set_default_response(gtk.ResponseType.OK)
    dialog.set_local_only(True)
    dialog.set_select_multiple(False)
    dialog.set_create_folders(False)
    show_over_deck(dialog,namespace)
    if parent_folder:
        dialog.set_current_folder(parent_folder)
    try:
        if dialog.run() != gtk.ResponseType.OK:
            return CANCEL, None
        folder = checked_directory(dialog.get_filename())
        return (0, folder) if folder else (INVALID, None)
    finally:
        dialog.destroy()


def prefer_native_wayland():
    # QuickShell may inherit GDK_BACKEND=x11 from the session. This short-lived
    # GTK renderer needs the real Wayland connection to sit over the Deck.
    if os.environ.get("WAYLAND_DISPLAY"):
        os.environ["GDK_BACKEND"] = "wayland,x11"


def main(argv):
    if argv==["--notes-inspect-uri-stdin"]:
        try:
            from credenza_picker_uri import selected_path_from_stdin
            folder=checked_directory(selected_path_from_stdin())
        except (ValueError,UnicodeError):return INVALID
        if not folder:return INVALID
        print(json.dumps({"version":1,"folder":folder},ensure_ascii=True));return 0
    if len(argv)==2 and argv[0]=="--inspect-uri":
        try:
            from credenza_picker_uri import local_path
            folder=checked_directory(local_path(argv[1]))
        except (ValueError,UnicodeError):return INVALID
        if not folder or not os.access(folder,os.R_OK|os.X_OK):return INVALID
        print(json.dumps({"version":1,"folder":folder},ensure_ascii=True))
        return 0
    if len(argv) == 2 and argv[0] in ("--verify-existing", "--verify-existing-identity"):
        # An already-authorized physical cassette carries this exact path.
        # Verify only that directory: never enumerate, index, or open a picker.
        folder = checked_directory(argv[1])
        if not folder or not os.access(folder, os.R_OK | os.X_OK):
            return INVALID
        receipt = {"version": 1, "folder": folder}
        if argv[0] == "--verify-existing-identity":
            from credenza_media_source import inspect_tape
            try:
                receipt.update(inspect_tape(folder))
            except (OSError, ValueError):
                return INVALID
        print(json.dumps(receipt, ensure_ascii=True))
        return 0
    if len(argv) != 1:
        return INVALID
    notes_destination=argv[0]=="--notes-backup-destination"
    recovery_target=argv[0]=="--notes-recovery-target"
    prefer_native_wayland()
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk
        if not Gtk.init_check([])[0]:
            return UNAVAILABLE
        if recovery_target:
            code, folder=choose(Gtk,None,"Review an independent private Notes recovery destination",
                "post-apollo-notes-recovery-target")
        elif notes_destination:
            code, folder=choose(Gtk,None,"Choose an existing private Notes backup folder",
                "post-apollo-notes-backup-folder")
        else:
            code, folder=choose(Gtk,checked_directory(argv[0]))
    except (ImportError, ValueError, RuntimeError):
        return UNAVAILABLE
    if code == 0:
        print(json.dumps({"version": 1, "folder": folder}, ensure_ascii=True))
    return code


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
