#!/usr/bin/env python3
"""Explicit local V4L2 preview/QR; bounded output, no frame files or audio."""
import argparse
import base64
import ctypes
import ctypes.util
import functools
import json
import os
import re
import selectors
import shutil
import signal
import stat
import subprocess
import sys
import time

MAX_FRAME=512*1024
WIDTH,HEIGHT=640,480

def emit(event,**fields):
    print(json.dumps({"event":event,**fields},ensure_ascii=True,separators=(",",":")),flush=True)

def native_node(path):
    try:return bool(re.fullmatch(r"/dev/video[0-9]+",path) and stat.S_ISCHR(os.stat(path,follow_symlinks=False).st_mode))
    except OSError:return False

def stop_process(process):
    if process.poll() is None:
        process.terminate()
        try:process.wait(timeout=1)
        except subprocess.TimeoutExpired:
            process.kill();process.wait(timeout=1)

def child_parent_death(parent_pid):
    # Linux: even a shell crash/SIGKILL cannot orphan the camera child.
    libc=ctypes.CDLL(None,use_errno=True)
    if libc.prctl(1,signal.SIGKILL,0,0,0)!=0:os._exit(125)
    if os.getppid()!=parent_pid:os._exit(125)

def jpeg_frames(process, timeout=8):
    """Bounded MJPEG pipe framing. Actual JPEG markers, no disk cache."""
    buf=b""
    with selectors.DefaultSelector() as selector:
        selector.register(process.stdout,selectors.EVENT_READ)
        deadline=time.monotonic()+timeout
        while True:
            wait=deadline-time.monotonic()
            if wait<=0:raise TimeoutError("NO_CAMERA_FRAME")
            if not selector.select(wait):raise TimeoutError("NO_CAMERA_FRAME")
            chunk=os.read(process.stdout.fileno(),65536)
            if not chunk:return
            buf+=chunk
            while True:
                start=buf.find(b"\xff\xd8")
                if start<0:
                    buf=buf[-1:];break
                buf=buf[start:]
                end=buf.find(b"\xff\xd9",2)
                if end<0:
                    if len(buf)>MAX_FRAME:raise ValueError("CAMERA_FRAME_TOO_LARGE")
                    break
                frame,buf=buf[:end+2],buf[end+2:]
                if len(frame)>MAX_FRAME:raise ValueError("CAMERA_FRAME_TOO_LARGE")
                deadline=time.monotonic()+timeout
                yield frame

def preview(tool,node):
    args=[tool,"-hide_banner","-loglevel","error","-nostdin","-f","video4linux2","-i",node,
          "-an","-vf","fps=5,scale=640:480:force_original_aspect_ratio=decrease","-q:v","5","-threads","1","-f","image2pipe","-vcodec","mjpeg","pipe:1"]
    process=subprocess.Popen(args,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,preexec_fn=functools.partial(child_parent_death,os.getpid()))
    try:
        for frame in jpeg_frames(process):
            emit("frame",jpeg=base64.b64encode(frame).decode("ascii"))
        if process.wait(timeout=1)!=0:emit("error",reason="CAMERA_PREVIEW_UNAVAILABLE_OR_BUSY")
        else:emit("error",reason="CAMERA_PREVIEW_ENDED")
    finally:
        stop_process(process)

def decode_qr(gray,library=None):
    """Actual local libzbar QR scanner on one bounded grayscale frame.
    No barcode guesses, no automatic URL use, no untrusted shell."""
    if len(gray)!=WIDTH*HEIGHT:raise ValueError("INVALID_QR_FRAME")
    lib=ctypes.CDLL(library or ctypes.util.find_library("zbar") or "libzbar.so.0")
    ptr=ctypes.c_void_p;uint=ctypes.c_uint
    signatures={
        "zbar_image_scanner_create":(ptr,[]),"zbar_image_scanner_destroy":(None,[ptr]),
        "zbar_image_scanner_set_config":(ctypes.c_int,[ptr,ctypes.c_int,ctypes.c_int,ctypes.c_int]),
        "zbar_image_create":(ptr,[]),"zbar_image_destroy":(None,[ptr]),
        "zbar_image_set_format":(None,[ptr,ctypes.c_ulong]),"zbar_image_set_size":(None,[ptr,uint,uint]),
        "zbar_image_set_data":(None,[ptr,ptr,ctypes.c_ulong,ptr]),"zbar_scan_image":(ctypes.c_int,[ptr,ptr]),
        "zbar_image_first_symbol":(ptr,[ptr]),"zbar_symbol_next":(ptr,[ptr]),
        "zbar_symbol_get_type":(ctypes.c_int,[ptr]),"zbar_symbol_get_data":(ptr,[ptr]),
        "zbar_symbol_get_data_length":(uint,[ptr])}
    for name,(result,args) in signatures.items():
        fn=getattr(lib,name);fn.restype=result;fn.argtypes=args
    scanner=lib.zbar_image_scanner_create();image=lib.zbar_image_create()
    if not scanner or not image:
        if scanner:lib.zbar_image_scanner_destroy(scanner)
        if image:lib.zbar_image_destroy(image)
        raise ValueError("QR_DECODER_UNAVAILABLE")
    data=ctypes.create_string_buffer(gray)
    try:
        # ZBAR_NONE=0, ZBAR_QRCODE=64, ZBAR_CFG_ENABLE=0.
        if lib.zbar_image_scanner_set_config(scanner,0,0,0) or lib.zbar_image_scanner_set_config(scanner,64,0,1):
            raise ValueError("QR_DECODER_UNAVAILABLE")
        lib.zbar_image_set_format(image,int.from_bytes(b"Y800","little"))
        lib.zbar_image_set_size(image,WIDTH,HEIGHT)
        lib.zbar_image_set_data(image,ctypes.cast(data,ptr),len(gray),None)
        if lib.zbar_scan_image(scanner,image)<0:raise ValueError("QR_SCAN_FAILED")
        symbol=lib.zbar_image_first_symbol(image);results=[]
        while symbol:
            if lib.zbar_symbol_get_type(symbol)==64:
                length=lib.zbar_symbol_get_data_length(symbol)
                if length>4096:raise ValueError("QR_PAYLOAD_TOO_LONG")
                raw=ctypes.string_at(lib.zbar_symbol_get_data(symbol),length)
                try:results.append(raw.decode("utf-8","strict"))
                except UnicodeError:raise ValueError("QR_NOT_UTF8_TEXT")
            symbol=lib.zbar_symbol_next(symbol)
        if len(results)>1:raise ValueError("MULTIPLE_QR_CODES // FRAME ONE CODE")
        return results[0] if results else None
    finally:
        lib.zbar_image_destroy(image);lib.zbar_image_scanner_destroy(scanner)

def scan_qr(tool,node):
    library=ctypes.util.find_library("zbar")
    if not library:emit("error",reason="QR_DECODER_MISSING // FEDORA zbar-libs");return
    args=[tool,"-hide_banner","-loglevel","error","-nostdin","-f","video4linux2","-i",node,
          "-an","-vf","scale=640:480:force_original_aspect_ratio=decrease,pad=640:480:(ow-iw)/2:(oh-ih)/2","-frames:v","1","-pix_fmt","gray","-threads","1","-f","rawvideo","pipe:1"]
    process=subprocess.Popen(args,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,preexec_fn=functools.partial(child_parent_death,os.getpid()))
    try:
        frame,_=process.communicate(timeout=10)
        if process.returncode:raise ValueError("CAMERA_UNAVAILABLE_OR_BUSY")
        result=decode_qr(frame,library)
        if result is None:emit("error",reason="NO_QR_CODE // TRY AGAIN")
        else:emit("qr",text=result)
    finally:stop_process(process)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("mode",choices=["preview","qr"]);parser.add_argument("--device",required=True)
    args=parser.parse_args()
    def terminate(_sig,_frame):raise KeyboardInterrupt
    signal.signal(signal.SIGTERM,terminate);signal.signal(signal.SIGINT,terminate)
    tool=shutil.which("ffmpeg")
    if not tool:emit("error",reason="FFMPEG_MISSING");return
    if not native_node(args.device):emit("error",reason="CAMERA_DEVICE_UNAVAILABLE");return
    try:
        (preview if args.mode=="preview" else scan_qr)(tool,args.device)
    except KeyboardInterrupt:pass
    except (OSError,ValueError,TimeoutError,subprocess.SubprocessError) as exc:
        # Only bounded established status tokens; no raw device or frame log.
        reason=str(exc)
        emit("error",reason=reason if reason in {"NO_CAMERA_FRAME","CAMERA_FRAME_TOO_LARGE","INVALID_QR_FRAME","QR_DECODER_UNAVAILABLE","QR_SCAN_FAILED","QR_PAYLOAD_TOO_LONG","QR_NOT_UTF8_TEXT","MULTIPLE_QR_CODES // FRAME ONE CODE","CAMERA_UNAVAILABLE_OR_BUSY"} else "CAMERA_UNAVAILABLE_OR_BUSY")
if __name__=="__main__":main()
