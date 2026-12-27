#!/usr/bin/env python3
"""Send a bounded FX/track intent to the already-running, same-user owner."""
import json
import os
from pathlib import Path
import socket
import stat
import struct
import sys
from audio_io_owner import owner_manifest,secure_read


def call(request):
    if type(request) is not dict:raise ValueError("invalid FX1 intent")
    manifest_path=owner_manifest("px6:main-mix-out")
    manifest=json.loads(secure_read(manifest_path))
    if request.get("epoch")!=manifest["audioOutputs"]["px6:main-mix-out"]["epoch"]:raise ValueError("FX1 owner changed")
    path=Path(manifest_path).parent/"fx1.sock"
    info=path.lstat()
    if not stat.S_ISSOCK(info.st_mode) or info.st_uid!=os.getuid() or stat.S_IMODE(info.st_mode)!=0o600:raise ValueError("invalid FX1 owner socket")
    payload=json.dumps(request,separators=(',',':')).encode()
    if len(payload)>2048:raise ValueError("oversized FX1 intent")
    with socket.socket(socket.AF_UNIX,socket.SOCK_SEQPACKET) as client:
        client.settimeout(5);client.connect(str(path))
        _,uid,_=struct.unpack("3i",client.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,struct.calcsize("3i")))
        if uid!=os.getuid():raise ValueError("FX1 owner changed")
        client.sendall(payload);raw=client.recv(4097)
    result=json.loads(raw)
    if len(raw)>4096 or type(result) is not dict or result.get("epoch")!=request.get("epoch"):raise ValueError("invalid FX1 readback")
    return result


def apply(raw):
    try:
        if len(raw)>2048:raise ValueError("oversized FX1 intent")
        result=call(json.loads(raw))
    except (OSError,ValueError,TypeError,KeyError,RuntimeError):result={"ok":False,"unavailable":True}
    print(json.dumps(result,separators=(',',':')),flush=True)
    return bool(result.get("ok"))


if __name__=="__main__":
    if len(sys.argv)==2 and sys.argv[1]=="--stream":
        for line in sys.stdin:
            apply(line.strip())
    else:
        sys.exit(0 if len(sys.argv)==2 and apply(sys.argv[1]) else 1)
