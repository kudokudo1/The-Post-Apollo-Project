#!/usr/bin/python3
"""Encode a bounded explicit Soul artwork export from exact 1:1 RGBA tiles."""
import base64
import io
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import canvas_file_target as FileTarget

MAX_SIDE = 8192
MAX_PIXELS = 16_777_216
TILE = 512
MAX_LINE = 1_500_000
FORMATS = {"png": ".png", "jpeg": ".jpg", "webp": ".webp", "svg": ".svg", "gif": ".gif"}


class Refused(ValueError):
    pass


def need(ok, reason):
    if not ok:
        raise Refused(reason)


def exact_int(v):
    return type(v) is int


def header(raw):
    need(type(raw) is dict and set(raw) in ({"format", "width", "height", "dpi", "paper", "name"}, {"format", "width", "height", "dpi", "paper", "name", "background", "target"}), "EXPORT_INVALID_HEADER")
    fmt, w, h, dpi, paper, name = (raw[k] for k in ("format", "width", "height", "dpi", "paper", "name"))
    need(type(fmt) is str and fmt in FORMATS, "EXPORT_FORMAT_UNSUPPORTED")
    need(exact_int(w) and exact_int(h) and 1 <= w <= MAX_SIDE and 1 <= h <= MAX_SIDE and w*h <= MAX_PIXELS, "EXPORT_PIXEL_LIMIT")
    need(exact_int(dpi) and 1 <= dpi <= 2400, "EXPORT_INVALID_DPI")
    need(paper is None or type(paper) is str and re.fullmatch(r"#[0-9a-fA-F]{6}", paper), "EXPORT_INVALID_PAPER")
    need(type(name) is str and 1 <= len(name) <= 48 and not any(ord(c)<32 for c in name), "EXPORT_INVALID_NAME")
    if "background" in raw:
        need(raw["background"] in ("paper","guide","alpha") and (raw["target"] is None or type(raw["target"]) is dict),"EXPORT_INVALID_TARGET")
        need(fmt not in ("jpeg","gif") or raw["background"]!="alpha","EXPORT_OPAQUE_FORMAT")
    return raw


def rows(w, h):
    for y in range(0, h, TILE):
        for x in range(0, w, TILE):
            yield x, y, min(TILE, w-x), min(TILE, h-y)


def line(stream):
    raw = stream.readline(MAX_LINE + 1)
    need(0 < len(raw) <= MAX_LINE and raw.endswith(b"\n"), "EXPORT_INCOMPLETE_STREAM")
    try:
        return json.loads(raw)
    except (ValueError, UnicodeError):
        raise Refused("EXPORT_INVALID_STREAM") from None


def receive(stream):
    from PIL import Image
    meta = header(line(stream))
    image = Image.new("RGBA", (meta["width"], meta["height"]))
    for x, y, w, h in rows(*image.size):
        raw = line(stream)
        need(type(raw) is dict and set(raw) == {"x", "y", "width", "height", "rgba"}, "EXPORT_INVALID_TILE")
        need(all(exact_int(raw[k]) for k in ("x","y","width","height")) and
             (raw["x"],raw["y"],raw["width"],raw["height"]) == (x,y,w,h), "EXPORT_TILE_ORDER_MISMATCH")
        encoded = raw["rgba"]
        need(type(encoded) is str and len(encoded) == 4*((w*h*4+2)//3), "EXPORT_TILE_LENGTH")
        try:
            data = base64.b64decode(encoded, validate=True)
        except ValueError:
            raise Refused("EXPORT_TILE_BYTES") from None
        need(len(data)==w*h*4, "EXPORT_TILE_BYTES")
        with Image.frombytes("RGBA",(w,h),data) as tile:
            image.paste(tile,(x,y))
    need(line(stream)=={"end":True}, "EXPORT_MISSING_END")
    return meta,image


def encoded_image(meta, image, output):
    from PIL import Image
    fmt=meta["format"]
    flatten=meta["paper"] or ("#ffffff" if fmt in ("jpeg","gif") else None)
    if flatten:
        background=Image.new("RGBA",image.size,flatten)
        background.alpha_composite(image)
        image=background
    if fmt=="jpeg":
        image.convert("RGB").save(output,format="JPEG",quality=95,subsampling=0,dpi=(meta["dpi"],)*2)
    elif fmt=="webp":
        image.save(output,format="WEBP",lossless=True,exact=True)
    elif fmt=="gif":
        image.convert("RGB").quantize(colors=256).save(output,format="GIF",save_all=False)
    elif fmt=="png":
        image.save(output,format="PNG",dpi=(meta["dpi"],)*2)
    else:
        # Explicitly flattened SVG, not an editable vector document.
        png=io.BytesIO()
        image.save(png,format="PNG")
        w,h=image.size
        output.write((f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><title>Flattened artwork export</title><image width="{w}" height="{h}" xlink:href="data:image/png;base64,').encode("ascii"))
        output.write(base64.b64encode(png.getvalue()))
        output.write(b'"/></svg>\n')


def write_new(path, meta, image, return_receipt=False):
    path=Path(path)
    suffix=FORMATS[meta["format"]]
    acceptable={suffix,".jpeg"} if suffix==".jpg" else {suffix}
    if path.suffix.lower() not in acceptable:
        need(not path.suffix, "EXPORT_EXTENSION_MISMATCH")
        path=path.with_suffix(suffix)
    need(not path.exists() and not path.is_symlink(), "EXPORT_DESTINATION_EXISTS")
    # Encode to an exclusive private sibling, then hard-link atomically to an
    # unused chosen filename. Never overwrite, even if a race creates it.
    fd,tmp=tempfile.mkstemp(prefix=".soul-export-",dir=path.parent)
    try:
        with os.fdopen(fd,"wb") as out:
            encoded_image(meta,image,out)
            out.flush();os.fsync(out.fileno())
            staged=os.fstat(out.fileno())
        os.link(tmp,path,follow_symlinks=False)
    finally:
        os.unlink(tmp)
    if return_receipt:
        dir_fd=os.open(path.parent,os.O_DIRECTORY|os.O_CLOEXEC);os.fsync(dir_fd);os.close(dir_fd)
        receipt=FileTarget.observe(path,meta.get("background","alpha"))
        need(receipt["file"][:2]==[str(staged.st_dev),str(staged.st_ino)],"FILE_TARGET_CHANGED // CHECK FILE")
        return path.name,receipt
    return path.name


def save_picker_size(Gdk):
    # An unanchored layer surface can be mapped on any active output. Bound
    # the preferred dimensions to the smallest available logical output.
    display=Gdk.Display.get_default()
    sizes=[]
    if display:
        for i in range(display.get_n_monitors()):
            geometry=display.get_monitor(i).get_workarea()
            if geometry.width>0 and geometry.height>0:sizes.append((geometry.width,geometry.height))
    w=min((x[0] for x in sizes),default=900);h=min((x[1] for x in sizes),default=650)
    return max(240,min(860,w-24)),max(180,min(620,h-24))


def build_save_dialog(Gtk,Gdk,meta):
    # A normal FileChooserDialog requests its full natural file list size on
    # layer shell; the compositor may clip its filename/action controls.
    # Pin those controls outside an independently scrollable folder browser.
    dialog=Gtk.Dialog(title="Save Canvas artwork as",modal=True)
    size=save_picker_size(Gdk)
    dialog.set_default_size(*size)
    dialog.set_size_request(*size)
    dialog.set_resizable(True)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Save new file",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK)
    body=dialog.get_content_area();body.set_spacing(6);body.set_border_width(8)
    label=Gtk.Label(label="File name",xalign=0)
    body.pack_start(label,False,False,0)
    entry=Gtk.Entry();entry.set_name("soul-save-filename");entry.set_activates_default(True);entry.set_max_length(240)
    safe=re.sub(r'[\\/:*?"<>|]',"_",meta["name"]).strip(". ") or "Canvas"
    entry.set_text(safe+FORMATS[meta["format"]]);label.set_mnemonic_widget(entry)
    body.pack_start(entry,False,False,0)
    folder_label=Gtk.Label(label="Choose destination folder",xalign=0)
    body.pack_start(folder_label,False,False,0)
    chooser=Gtk.FileChooserWidget(action=Gtk.FileChooserAction.SELECT_FOLDER)
    chooser.set_name("soul-save-folder");chooser.set_local_only(True);chooser.set_select_multiple(False)
    chooser.set_create_folders(True)
    scroll=Gtk.ScrolledWindow();scroll.set_policy(Gtk.PolicyType.AUTOMATIC,Gtk.PolicyType.AUTOMATIC)
    scroll.set_min_content_width(120);scroll.set_min_content_height(80)
    scroll.set_propagate_natural_width(False);scroll.set_propagate_natural_height(False)
    scroll.add(chooser);body.pack_start(scroll,True,True,0)
    return dialog,entry,chooser


def choose(meta):
    os.environ.setdefault("GIO_USE_VFS","local")
    sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"hologram"))
    from creation_picture_picker import prefer_native_wayland,show_over_deck
    prefer_native_wayland()
    import gi
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk,Gdk
    need(Gtk.init_check([])[0],"EXPORT_PICKER_UNAVAILABLE")
    dialog,entry,chooser=build_save_dialog(Gtk,Gdk,meta)
    show_over_deck(dialog,namespace="post-apollo-soul-export")
    try:
        dialog.show_all();entry.grab_focus()
        if dialog.run()!=Gtk.ResponseType.OK:return None
        name=entry.get_text().strip()
        need(name and name not in (".","..") and Path(name).name==name and not any(ord(c)<32 for c in name),"SAVE_INVALID_NAME")
        folder=chooser.get_filename() or chooser.get_current_folder()
        need(folder and Path(folder).is_absolute() and Path(folder).is_dir(),"SAVE_DESTINATION_FOLDER_REQUIRED")
        return str(Path(folder)/name)
    finally:
        dialog.destroy()


def main():
    try:
        need(len(sys.argv)==1,"EXPORT_ARGUMENTS")
        meta,image=receive(sys.stdin.buffer)
        try:
            if meta.get("target"):
                target=meta["target"]
                need(target.get("format")==meta["format"] and target.get("background")==meta["background"],"FILE_TARGET_FORMAT")
                receipt=FileTarget.replace(target,lambda out:encoded_image(meta,image,out))
                name=Path(receipt["path"]).name
            else:
                path=choose(meta)
                need(path is not None,"EXPORT_CANCELLED")
                name,receipt=write_new(path,meta,image,True)
        finally:
            image.close()
        result={"ok":True,"name":name,"format":meta["format"],"width":meta["width"],"height":meta["height"],"fileTarget":receipt}
    except (Refused, OSError, ImportError, RuntimeError, ValueError, MemoryError) as exc:
        result={"ok":False,"reason":str(exc) if isinstance(exc,(Refused,FileTarget.Invalid)) else "EXPORT_ENCODER_OR_PICKER_REFUSED"}
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))
    return 0 if result["ok"] else 1


if __name__=="__main__":
    raise SystemExit(main())
