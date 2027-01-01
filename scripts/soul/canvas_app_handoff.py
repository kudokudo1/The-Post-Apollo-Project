#!/usr/bin/python3
"""Explicitly open a flattened artwork copy in a selected installed local app."""
import json
import fcntl
import os
from pathlib import Path
import stat
import sys
import tempfile

from canvas_export import Refused, encoded_image, need, receive

MAX_COPIES = 8
MIME = "image/png"


def admitted_apps(Gio):
    return {app.get_id(): app for app in Gio.AppInfo.get_all_for_type(MIME)
            if app.get_id() and app.should_show() and app.supports_files()}


def choose_app():
    os.environ.setdefault("GIO_USE_VFS", "local")
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hologram"))
    from creation_picture_picker import prefer_native_wayland, show_over_deck
    prefer_native_wayland()
    import gi
    gi.require_version("Gtk", "3.0")
    from gi.repository import Gtk, Gio
    need(Gtk.init_check([])[0], "APP_CHOOSER_UNAVAILABLE")
    need(admitted_apps(Gio), "NO_INSTALLED_LOCAL_PNG_APP")
    dialog = Gtk.AppChooserDialog.new_for_content_type(None, Gtk.DialogFlags.MODAL, MIME)
    dialog.set_heading("Choose the installed application to open this artwork copy")
    dialog.set_title("Export Canvas to application")
    widget = dialog.get_widget()
    widget.set_show_all(False)
    widget.set_show_other(False)
    widget.set_show_recommended(True)
    widget.set_show_default(True)
    show_over_deck(dialog, namespace="post-apollo-soul-export-app")
    try:
        if dialog.run() != Gtk.ResponseType.OK:
            return None
        app = dialog.get_app_info()
        return app.get_id() if app else None
    finally:
        dialog.destroy()


def runtime_root():
    path = Path(os.environ.get("XDG_RUNTIME_DIR", ""))
    need(path.is_absolute(), "LOCAL_HANDOFF_RUNTIME_UNAVAILABLE")
    info = path.lstat()
    need(stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid() and not info.st_mode & 0o077,
         "LOCAL_HANDOFF_RUNTIME_UNSAFE")
    root = path / "post-apollo-soul-app-handoff"
    root.mkdir(mode=0o700, exist_ok=True)
    info = root.lstat()
    need(stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid() and not info.st_mode & 0o077,
         "LOCAL_HANDOFF_RUNTIME_UNSAFE")
    return root


def handoff(app_id, meta, image):
    from gi.repository import Gio, GLib
    # Re-read native installed associations immediately before launch. No raw
    # executable string, arbitrary command, URI or default handler is accepted.
    app = admitted_apps(Gio).get(app_id)
    need(app is not None, "SELECTED_LOCAL_APP_UNAVAILABLE")
    need(meta["format"] == "png", "APP_HANDOFF_FORMAT_UNSUPPORTED")
    root = runtime_root()
    lock=os.open(root/"lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
    try:
        info=os.fstat(lock);need(stat.S_ISREG(info.st_mode) and info.st_uid==os.getuid() and info.st_nlink==1,"LOCAL_HANDOFF_RUNTIME_UNSAFE")
        fcntl.flock(lock,fcntl.LOCK_EX)
        need(sum(p.name.startswith("copy-") for p in root.iterdir()) < MAX_COPIES, "APP_HANDOFF_SESSION_LIMIT // SAVE AS INSTEAD")
        directory = Path(tempfile.mkdtemp(prefix="copy-", dir=root))
    finally:os.close(lock)
    target = directory / "Artwork.png"
    try:
        with target.open("xb") as out:
            encoded_image(meta, image, out)
            out.flush(); os.fsync(out.fileno())
        # The destination may open asynchronously. Keep the bounded private
        # file for this login session; never assume launch means app imported.
        need(app.launch([Gio.File.new_for_path(str(target))], None), "LOCAL_APP_LAUNCH_REFUSED")
    except (Refused, OSError, GLib.Error, ValueError):
        target.unlink(missing_ok=True)
        directory.rmdir()
        raise
    return app.get_display_name()


def main():
    try:
        need(len(sys.argv) == 1, "APP_HANDOFF_ARGUMENTS")
        meta, image = receive(sys.stdin.buffer)
        try:
            need(meta["format"] == "png", "APP_HANDOFF_FORMAT_UNSUPPORTED")
            app_id = choose_app()
            need(app_id is not None, "APP_HANDOFF_CANCELLED")
            name = handoff(app_id, meta, image)
        finally:
            image.close()
        result = {"ok": True, "name": name, "width": meta["width"], "height": meta["height"]}
    except (Refused, OSError, ImportError, RuntimeError, ValueError, MemoryError) as exc:
        result = {"ok": False, "reason": str(exc) if isinstance(exc, Refused) else "LOCAL_APP_HANDOFF_REFUSED"}
    except Exception:
        result = {"ok": False, "reason": "LOCAL_APP_HANDOFF_REFUSED"}
    print(json.dumps(result, ensure_ascii=True, separators=(",", ":")))
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
