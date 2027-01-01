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
import secrets
import stat
import canvas_file_target as FileTarget

MAX_SIDE = 8192
MAX_PIXELS = 16_777_216
TILE = 512
MAX_LINE = 1_500_000
FORMATS = {"png": ".png", "jpeg": ".jpg", "webp": ".webp", "svg": ".svg", "gif": ".gif", "tiff": ".tiff"}


class Refused(ValueError):
    pass


def need(ok, reason):
    if not ok:
        raise Refused(reason)


def exact_int(v):
    return type(v) is int


def header(raw):
    basic={"format","width","height","dpi","paper","name"}
    extended=basic|{"background","target"}
    need(type(raw) is dict and set(raw)-{"workingProfile","outputProfile","embedIcc"} in (basic,extended,extended|{"destination"}),"EXPORT_INVALID_HEADER")
    if "embedIcc" in raw:need(type(raw["embedIcc"]) is bool,"INVALID ICC EMBED CHOICE")
    if "workingProfile" in raw:
        import color_profile_store as Icc
        Icc.working_ref(raw["workingProfile"])
        need(raw.get("background")!="guide","WORKING ICC GUIDE EXPORT UNAVAILABLE")
    if "outputProfile" in raw:
        import color_profile_store as Icc
        profile=Icc.ref(raw["outputProfile"])
        need(raw.get("background")!="guide","OUTPUT ICC GUIDE EXPORT UNAVAILABLE")
        need(raw.get("format")!="gif","OUTPUT ICC NOT SUPPORTED FOR GIF")
        if profile["space"]=="CMYK":
            need(raw.get("format") in ("jpeg","tiff") and raw.get("background")=="paper","CMYK OUTPUT REQUIRES OPAQUE JPEG OR TIFF")
    fmt, w, h, dpi, paper, name = (raw[k] for k in ("format", "width", "height", "dpi", "paper", "name"))
    need(type(fmt) is str and fmt in FORMATS, "EXPORT_FORMAT_UNSUPPORTED")
    need(exact_int(w) and exact_int(h) and 1 <= w <= MAX_SIDE and 1 <= h <= MAX_SIDE and w*h <= MAX_PIXELS, "EXPORT_PIXEL_LIMIT")
    need(exact_int(dpi) and 1 <= dpi <= 2400, "EXPORT_INVALID_DPI")
    need(paper is None or type(paper) is str and re.fullmatch(r"#[0-9a-fA-F]{6}", paper), "EXPORT_INVALID_PAPER")
    need(type(name) is str and 1 <= len(name) <= 48 and not any(ord(c)<32 for c in name), "EXPORT_INVALID_NAME")
    if "background" in raw:
        need(raw["background"] in ("paper","guide","alpha") and (raw["target"] is None or type(raw["target"]) is dict),"EXPORT_INVALID_TARGET")
        need(fmt not in ("jpeg","gif") or raw["background"]!="alpha","EXPORT_OPAQUE_FORMAT")
    if "destination" in raw:
        need(raw["target"] is None,"EXPORT_DESTINATION_CONFLICT")
        selected_destination(raw["destination"],fmt)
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
    icc={}
    source_raw=None;output_raw=None;output_mode="RGB"
    if meta.get("workingProfile") or meta.get("outputProfile"):
        import canvas_archive as Archive
        import color_profile_store as Icc
        try:
            assets=Archive.asset_folder(Archive.folder(False),False)
            if meta.get("workingProfile"):source_raw,_=Icc.verify_working(assets,meta["workingProfile"])
            if meta.get("outputProfile"):
                q=meta["outputProfile"];Icc.verify(assets,q);output_raw,_=Icc.raw_at(assets,q["digest"]);output_mode=q["space"]
        except (ValueError,OSError,ImportError,TypeError):raise Refused("ICC ASSET UNAVAILABLE") from None
    if output_raw is not None:
        # This is actual one-way conversion into output-device RGB or CMYK,
        # never the monitor-preview round trip. Source alpha is independent.
        from PIL import ImageCms
        from color_profile_proof import checked_profile,INTENTS
        source=checked_profile(source_raw) if source_raw is not None else ImageCms.createProfile("sRGB")
        target=checked_profile(output_raw)
        try:
            t=ImageCms.buildTransformFromOpenProfiles(source,target,"RGB",output_mode,renderingIntent=INTENTS[meta["outputProfile"]["intent"]])
            rgb=image.convert("RGB");converted=ImageCms.applyTransform(rgb,t)
            if meta["outputProfile"].get("tone") is not None:
                from color_profile_tone import apply
                converted=apply(converted,meta["outputProfile"]["tone"])
            if output_mode=="RGB" and not flatten:converted.putalpha(image.getchannel("A"))
            image=converted
        except ImageCms.PyCMSError:raise Refused("OUTPUT ICC CONVERSION REFUSED") from None
        if meta.get("embedIcc",True):icc={"icc_profile":output_raw}
    elif source_raw is not None:
        if fmt=="gif":
            from PIL import ImageCms
            from color_profile_proof import working_profile
            _,t,_=working_profile(source_raw)
            try:image=ImageCms.applyTransform(image.convert("RGB"),t)
            except ImageCms.PyCMSError:raise Refused("WORKING ICC GIF CONVERSION REFUSED") from None
        elif meta.get("embedIcc",True):icc={"icc_profile":source_raw}
    elif meta.get("embedIcc",False) and fmt!="gif":
        from PIL import ImageCms
        icc={"icc_profile":ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()}
    # Pillow transforms can attach profile metadata even when embedding is off.
    image.info.pop("icc_profile",None)
    if fmt=="jpeg":
        pixels=image if output_mode=="CMYK" else image.convert("RGB")
        pixels.save(output,format="JPEG",quality=95,subsampling=0,dpi=(meta["dpi"],)*2,**icc)
    elif fmt=="tiff":
        image.save(output,format="TIFF",compression="tiff_deflate",dpi=(meta["dpi"],)*2,**icc)
    elif fmt=="webp":
        image.save(output,format="WEBP",lossless=True,exact=True,**icc)
    elif fmt=="gif":
        image.convert("RGB").quantize(colors=256).save(output,format="GIF",save_all=False)
    elif fmt=="png":
        image.save(output,format="PNG",dpi=(meta["dpi"],)*2,**icc)
    else:
        # Explicitly flattened SVG, not an editable vector document.
        png=io.BytesIO()
        image.save(png,format="PNG",**icc)
        w,h=image.size
        output.write((f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><title>Flattened artwork export</title><image width="{w}" height="{h}" xlink:href="data:image/png;base64,').encode("ascii"))
        output.write(base64.b64encode(png.getvalue()))
        output.write(b'"/></svg>\n')


def write_new(path, meta, image, return_receipt=False):
    path=Path(path)
    suffix=FORMATS[meta["format"]]
    acceptable={suffix,".jpeg"} if suffix==".jpg" else {suffix,".tif"} if suffix==".tiff" else {suffix}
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


def selected_destination(value, fmt):
    """Exact, current Credenza folder witness plus format-bound new name."""
    need(type(value) is dict and set(value)=={"folder","parent","name"},"SAVE_DESTINATION_REQUIRED")
    folder, parent, name=value["folder"],value["parent"],value["name"]
    need(type(folder) is str and folder.startswith("/") and len(os.fsencode(folder))<=4096
         and not any(ord(c)<32 or ord(c)==127 for c in folder)
         and (folder=="/" or all(part not in ("",".","..") for part in folder[1:].split("/"))),"SAVE_DESTINATION_FOLDER_INVALID")
    need(type(parent) is list and len(parent)==2 and all(type(x) is str and re.fullmatch(r"[0-9]+",x) for x in parent),"SAVE_DESTINATION_IDENTITY_INVALID")
    need(type(name) is str and name==name.strip() and name not in ("",".","..")
         and len(os.fsencode(name))<=255 and not any(c in "/\\" or ord(c)<32 or ord(c)==127 for c in name),"SAVE_INVALID_NAME")
    acceptable={FORMATS[fmt],".jpeg"} if fmt=="jpeg" else {FORMATS[fmt],".tif"} if fmt=="tiff" else {FORMATS[fmt]}
    need(Path(name).suffix.lower() in acceptable,"EXPORT_EXTENSION_MISMATCH")
    return Path(folder),parent,name


def open_destination(folder):
    # Do not follow a symlink in any path component. Keep the exact
    # directory descriptor throughout encoding and new-file publication.
    flags=os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC
    fd=os.open("/",flags)
    try:
        for part in folder.parts[1:]:
            new=os.open(part,flags,dir_fd=fd);os.close(fd);fd=new
        return fd
    except BaseException:
        os.close(fd);raise


def check_destination(folder, expected):
    try:fd=open_destination(folder)
    except OSError as exc:raise Refused("SAVE_DESTINATION_FOLDER_UNAVAILABLE // CHOOSE AGAIN") from exc
    d=os.fstat(fd)
    if [str(d.st_dev),str(d.st_ino)]!=expected:
        os.close(fd);raise Refused("SAVE_DESTINATION_CHANGED // CHOOSE AGAIN")
    return fd


def write_new_selected(value,meta,image):
    folder,expected,name=selected_destination(value,meta["format"])
    parent=check_destination(folder,expected)
    tmp=".soul-export-"+secrets.token_hex(12)
    created=False
    try:
        try:
            os.stat(name,dir_fd=parent,follow_symlinks=False)
        except FileNotFoundError:
            pass
        else:
            raise Refused("EXPORT_DESTINATION_EXISTS // CHOOSE A NEW NAME")
        fd=os.open(tmp,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=parent)
        created=True
        with os.fdopen(fd,"wb") as out:
            encoded_image(meta,image,out);out.flush();os.fsync(out.fileno());staged=os.fstat(out.fileno())
        need(stat.S_ISREG(staged.st_mode) and 0<staged.st_size<=FileTarget.LIMIT,"FILE_TARGET_OUTPUT_LIMIT")
        # The location may have been renamed or replaced while encoding.
        witness=check_destination(folder,expected);os.close(witness)
        try:
            os.link(tmp,name,src_dir_fd=parent,dst_dir_fd=parent,follow_symlinks=False)
        except FileExistsError:
            raise Refused("EXPORT_DESTINATION_EXISTS // CHOOSE A NEW NAME") from None
        os.unlink(tmp,dir_fd=parent);created=False
        try:
            os.fsync(parent)
            witness=check_destination(folder,expected);os.close(witness)
            receipt=FileTarget.receipt(parent,folder/name,meta.get("background","alpha"))
            need(receipt["file"][:2]==[str(staged.st_dev),str(staged.st_ino)],"FILE_TARGET_CHANGED // CHECK FILE")
        except (OSError,Refused,FileTarget.Invalid) as exc:
            # A new file was already published. Never remove a possibly
            # externally edited result or report a misleading successful path.
            raise Refused("SAVE DESTINATION OR NEW FILE CHANGED // CHECK OUTPUT") from exc
        return name,receipt
    finally:
        if created:
            os.unlink(tmp,dir_fd=parent)
        os.close(parent)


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


# Legacy isolated chooser contract only. The actual export main() below
# never starts this dialog and requires Credenza destination or exact Save target.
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
                # New artwork exports require the first-party Credenza
                # directory/name receipt. Never launch a second native picker.
                need("destination" in meta,"CREDENZA_DESTINATION_REQUIRED")
                name,receipt=write_new_selected(meta["destination"],meta,image)
        finally:
            image.close()
        result={"ok":True,"name":name,"format":meta["format"],"width":meta["width"],"height":meta["height"],"fileTarget":receipt}
    except (Refused, OSError, ImportError, RuntimeError, ValueError, MemoryError) as exc:
        result={"ok":False,"reason":str(exc) if isinstance(exc,(Refused,FileTarget.Invalid)) else "EXPORT_ENCODER_OR_DESTINATION_REFUSED"}
    print(json.dumps(result,ensure_ascii=True,separators=(",",":")))
    return 0 if result["ok"] else 1


if __name__=="__main__":
    raise SystemExit(main())
