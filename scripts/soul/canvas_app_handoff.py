#!/usr/bin/python3
"""Explicitly open a flattened artwork copy in a selected installed local app."""
import json
import fcntl
import os
from pathlib import Path
import stat
import sys
import tempfile
import shutil
import signal

from canvas_export import Refused, encoded_image, need, receive, save_picker_size

MAX_COPIES = 16
MAX_PAGES = 8
MAX_BYTES = 512 * 1024 * 1024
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
    from gi.repository import Gtk, Gio, Gdk
    need(Gtk.init_check([])[0], "APP_CHOOSER_UNAVAILABLE")
    need(admitted_apps(Gio), "NO_INSTALLED_LOCAL_PNG_APP")
    dialog = Gtk.AppChooserDialog.new_for_content_type(None, Gtk.DialogFlags.MODAL, MIME)
    dialog.set_heading("Choose the installed application to open this artwork copy")
    dialog.set_title("Export Canvas to application")
    size=save_picker_size(Gdk);dialog.set_default_size(*size);dialog.set_size_request(*size)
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


def reserve(count):
    need(type(count) is int and 1<=count<=MAX_PAGES,"APP_HANDOFF_PAGE_LIMIT")
    root=runtime_root()
    lock=os.open(root/"lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
    try:
        info=os.fstat(lock);need(stat.S_ISREG(info.st_mode) and info.st_uid==os.getuid() and info.st_nlink==1,"LOCAL_HANDOFF_RUNTIME_UNSAFE")
        fcntl.flock(lock,fcntl.LOCK_EX)
        used=0
        for entry in root.iterdir():
            if not entry.name.startswith("copy-"):continue
            st=entry.lstat();need(stat.S_ISDIR(st.st_mode) and st.st_uid==os.getuid() and not st.st_mode&0o077,"LOCAL_HANDOFF_RUNTIME_UNSAFE")
            slot=entry/"slots"
            if slot.is_file() and not slot.is_symlink():
                n=int(slot.read_text());need(1<=n<=MAX_PAGES,"LOCAL_HANDOFF_RUNTIME_UNSAFE");used+=n
            else:used+=max(1,len(list(entry.glob("*.png"))))
        need(used+count<=MAX_COPIES,"APP_HANDOFF_SESSION_LIMIT // SAVE AS INSTEAD")
        directory=Path(tempfile.mkdtemp(prefix="copy-",dir=root));(directory/"slots").write_text(str(count))
        return directory
    finally:os.close(lock)


def encode_copy(directory, filename, meta, image):
    need(meta["format"]=="png","APP_HANDOFF_FORMAT_UNSUPPORTED")
    root=directory.parent
    used=sum(p.lstat().st_size for d in root.glob("copy-*") if d.is_dir() and not d.is_symlink() for p in d.glob("*.png") if p.is_file() and not p.is_symlink())
    estimate=meta["width"]*meta["height"]*4+1048576
    need(used+estimate<=MAX_BYTES and shutil.disk_usage(root).free>=estimate+64*1024*1024,"APP_HANDOFF_STORAGE_LIMIT // SAVE AS INSTEAD")
    path=directory/filename
    with path.open("xb") as out:
        encoded_image(meta,image,out);out.flush();os.fsync(out.fileno())
    return path


def selected_app(app_id):
    from gi.repository import Gio
    app=admitted_apps(Gio).get(app_id)
    need(app is not None,"SELECTED_LOCAL_APP_UNAVAILABLE")
    return app


def launch_copies(app_id,paths):
    from gi.repository import Gio
    app=selected_app(app_id)
    need(app.launch([Gio.File.new_for_path(str(path)) for path in paths],None),"LOCAL_APP_LAUNCH_REFUSED")
    return app.get_display_name()


def handoff(app_id, meta, image):
    selected_app(app_id)
    directory=reserve(1)
    try:return launch_copies(app_id,[encode_copy(directory,"Artwork.png",meta,image)])
    except BaseException:
        shutil.rmtree(directory);raise


def handoff_pages(count,stream,chooser=choose_app):
    # Read/encode only one logical page at a time. No whole batch of images
    # retained in memory, and no receiver is invoked until all pages succeed
    # and the user makes a deliberate installed-app choice.
    directory=reserve(count);paths=[]
    try:
        for number in range(1,count+1):
            meta,image=receive(stream)
            try:paths.append(encode_copy(directory,f"Page-{number:03d}.png",meta,image))
            finally:image.close()
        app_id=chooser();need(app_id is not None,"APP_HANDOFF_CANCELLED")
        return {"ok":True,"name":launch_copies(app_id,paths),"pages":count}
    except BaseException:
        shutil.rmtree(directory);raise


def main():
    try:
        if len(sys.argv)==3 and sys.argv[1]=="--pages" and sys.argv[2].isdigit():
            count=int(sys.argv[2]);need(2<=count<=MAX_PAGES,"APP_HANDOFF_PAGE_LIMIT")
            result=handoff_pages(count,sys.stdin.buffer)
            print(json.dumps(result,ensure_ascii=True,separators=(",",":")));return 0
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
    def canceled(_signum,_frame):raise InterruptedError("APP_HANDOFF_CANCELLED")
    signal.signal(signal.SIGTERM,canceled)
    raise SystemExit(main())
