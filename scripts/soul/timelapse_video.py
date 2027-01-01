#!/usr/bin/python3
"""Render explicit canvas-only timelapse RGBA frames into a silent local MP4."""
import base64, json, os, pathlib, re, shutil, signal, stat, subprocess, sys, tempfile

MAX_SAFE_INDEX=2**53-1 # wire integer precision, not a recording-duration cap
MAX_LINE=9_000_000
class Refused(ValueError): pass
def need(ok,reason):
    if not ok:raise Refused(reason)
def line(stream):
    raw=stream.readline(MAX_LINE+1)
    need(0<len(raw)<=MAX_LINE and raw.endswith(b"\n"),"TIMELAPSE_INCOMPLETE_STREAM")
    try:return json.loads(raw)
    except (ValueError,UnicodeError):raise Refused("TIMELAPSE_INVALID_STREAM") from None
def header(raw):
    need(type(raw) is dict and set(raw)=={"width","height","fps","count","name"},"TIMELAPSE_INVALID_HEADER")
    w,h,fps,count=(raw[k] for k in ("width","height","fps","count"))
    need(all(type(v) is int for v in (w,h,fps,count)) and 2<=w<=1280 and 2<=h<=1280 and w%2==0 and h%2==0 and fps in (6,12,24) and 2<=count<=MAX_SAFE_INDEX,"TIMELAPSE_VIDEO_LIMIT")
    need(type(raw["name"]) is str and 1<=len(raw["name"])<=48 and not any(ord(c)<32 for c in raw["name"]),"TIMELAPSE_INVALID_NAME")
    return raw
def notify(event,**fields):print(json.dumps({"event":event,**fields},separators=(",",":")),flush=True)
def choose(meta):
    os.environ.setdefault("GIO_USE_VFS","local")
    sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"hologram"))
    from creation_picture_picker import prefer_native_wayland,show_over_deck
    prefer_native_wayland()
    import gi
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk
    need(Gtk.init_check([])[0],"TIMELAPSE_PICKER_UNAVAILABLE")
    dialog=Gtk.FileChooserDialog(title="Export canvas timelapse video",action=Gtk.FileChooserAction.SAVE)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Export new video",Gtk.ResponseType.OK)
    dialog.set_default_response(Gtk.ResponseType.OK);dialog.set_local_only(True);dialog.set_do_overwrite_confirmation(True)
    safe=re.sub(r'[\\/:*?"<>|]',"_",meta["name"]).strip(". ") or "Canvas";dialog.set_current_name(safe+"-timelapse.mp4")
    show_over_deck(dialog,namespace="post-apollo-soul-timelapse")
    try:return dialog.get_filename() if dialog.run()==Gtk.ResponseType.OK else None
    finally:dialog.destroy()
def free_reserve(path,extra=0):
    disk=shutil.disk_usage(path)
    reserve=max(256*1024*1024,min(1024*1024*1024,disk.total//20))
    need(disk.free>=reserve+extra,"TIMELAPSE_EXPORT_DISK_RESERVE")
def write_new(path,source):
    path=pathlib.Path(path)
    if not path.suffix:path=path.with_suffix(".mp4")
    need(path.suffix.lower()==".mp4" and not path.exists() and not path.is_symlink(),"TIMELAPSE_DESTINATION_EXISTS_OR_EXTENSION")
    free_reserve(path.parent,source.stat().st_size)
    fd,temp=tempfile.mkstemp(prefix=".soul-video-",dir=path.parent)
    try:
        with os.fdopen(fd,"wb") as out,open(source,"rb") as src:
            shutil.copyfileobj(src,out);out.flush();os.fsync(out.fileno())
        os.link(temp,path,follow_symlinks=False)
    finally:os.unlink(temp)
    return path.name
def receive_encode(stream,meta,tmp,ack=notify):
    ff=shutil.which("ffmpeg");need(ff,"FFMPEG_UNAVAILABLE")
    listed=subprocess.run([ff,"-hide_banner","-encoders"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=True,timeout=10).stdout.decode("utf-8","replace")
    if re.search(r"\blibx264\b",listed):codec=["-c:v","libx264","-preset","veryfast","-crf","22"]
    elif re.search(r"\bmpeg4\b",listed):codec=["-c:v","mpeg4","-q:v","4"]
    else:raise Refused("MP4_ENCODER_UNAVAILABLE")
    w,h,fps,count=(meta[k] for k in ("width","height","fps","count"))
    command=[ff,"-hide_banner","-loglevel","error","-nostdin","-f","rawvideo","-pix_fmt","rgba","-s",f"{w}x{h}","-r",str(fps),"-i","pipe:0","-an","-threads","2",*codec,"-pix_fmt","yuv420p","-g",str(fps*2),"-movflags","+frag_keyframe+empty_moov+default_base_moof","-y",str(tmp)]
    proc=subprocess.Popen(command,stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    try:
        ack("ready",index=0)
        for i in range(count):
            if i%16==0:free_reserve(tmp.parent,8*1024*1024)
            frame=line(stream);need(type(frame) is dict and set(frame)=={"index","rgba"} and type(frame["index"]) is int and frame["index"]==i,"TIMELAPSE_FRAME_ORDER")
            raw=frame["rgba"];need(type(raw) is str and len(raw)==4*((w*h*4+2)//3),"TIMELAPSE_FRAME_LENGTH")
            try:rgba=base64.b64decode(raw,validate=True)
            except ValueError:raise Refused("TIMELAPSE_FRAME_BYTES") from None
            need(len(rgba)==w*h*4,"TIMELAPSE_FRAME_BYTES")
            proc.stdin.write(rgba);proc.stdin.flush();ack("ready",index=i+1)
        need(line(stream)=={"end":True},"TIMELAPSE_MISSING_END")
        proc.stdin.close();need(proc.wait(timeout=60)==0 and tmp.is_file() and tmp.stat().st_size>0,"TIMELAPSE_ENCODING_FAILED")
    finally:
        if proc.poll() is None:
            proc.terminate()
            try:proc.wait(timeout=3)
            except subprocess.TimeoutExpired:proc.kill();proc.wait()
def main():
    try:
        def interrupted(*_):raise Refused("TIMELAPSE_CANCELLED")
        signal.signal(signal.SIGTERM,interrupted)
        args=sys.argv[1:];fixture=None;selected=args==["--selected-destination"]
        if args and not selected:
            need(len(args)==2 and args[0]=="--fixture-output" and os.environ.get("PA_SOUL_TIMELAPSE_FIXTURE")=="1","TIMELAPSE_ARGUMENTS")
            fixture=pathlib.Path(args[1]);root=pathlib.Path(os.environ["XDG_DATA_HOME"]).resolve()
            need(fixture.is_absolute() and fixture.parent.resolve()==root,"TIMELAPSE_FIXTURE_PATH")
        meta=header(line(sys.stdin.buffer))
        # Use the existing guarded local archive disk, not potentially
        # RAM-backed /tmp. Fragmented MP4 bounds encoder index memory.
        from canvas_archive import folder
        root=folder(True)
        free_reserve(root,8*1024*1024)
        with tempfile.TemporaryDirectory(prefix=".timelapse-export-",dir=root) as td:
            tmp=pathlib.Path(td)/"video.mp4";receive_encode(sys.stdin.buffer,meta,tmp)
            if selected:
                notify("destination-ready")
                receipt=line(sys.stdin.buffer)
                need(type(receipt) is dict and set(receipt)=={"destination"},"TIMELAPSE_DESTINATION_REQUIRED")
                sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/"media"))
                import credenza_new_file as destination
                try:
                    with destination.selected(receipt["destination"],{".mp4"}) as path:name=write_new(path,tmp)
                except destination.Refused as exc:raise Refused(str(exc)) from None
            else:
                dest=fixture if fixture is not None else choose(meta)
                need(dest is not None,"TIMELAPSE_EXPORT_CANCELLED")
                name=write_new(dest,tmp)
        notify("result",ok=True,name=name,count=meta["count"],width=meta["width"],height=meta["height"]);return 0
    except (Refused,OSError,ValueError,ImportError,RuntimeError,MemoryError,subprocess.SubprocessError) as exc:
        notify("result",ok=False,reason=str(exc) if isinstance(exc,Refused) else "TIMELAPSE_ENCODER_OR_PICKER_REFUSED");return 1
if __name__=="__main__":raise SystemExit(main())
