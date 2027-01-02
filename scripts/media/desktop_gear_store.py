#!/usr/bin/env python3
"""Explicit desktop custody for unplugged gear. No signal or socket state."""
import fcntl
import json
import math
import os
from pathlib import Path
import re
import sys
import tempfile

KINDS = {"analog", "analog-mode", "usb-c", "usb-c-rs232", "hdmi", "ethernet", "rca:right", "rca:video", "rca:left",
         "microphone", "speaker", "antenna", "save-card-volume"}
ONE = {"microphone", "speaker", "antenna", "save-card-volume"}
LIMIT = 32
MAX = 32 * 1024


def checked(row):
    if not isinstance(row, dict) or set(row) != {"id", "type", "output", "ends"}:
        raise ValueError("unexpected desktop gear state")
    kind, key, output, ends = (row[k] for k in ("type", "id", "output", "ends"))
    if kind not in KINDS or not isinstance(key, str) or not isinstance(output, str):
        raise ValueError("invalid gear metadata")
    if not ((kind == "antenna" and key == "px3-antenna") or
            (kind == "save-card-volume" and re.fullmatch(r"save-card:volume:[0-9a-f]{32}", key)) or
            (kind not in {"antenna", "save-card-volume"} and re.fullmatch(r"apollosong-gear-[1-9][0-9]{0,8}", key))):
        raise ValueError("invalid gear identity")
    if not re.fullmatch(r"[\w. :+()/-]{1,128}", output) or not isinstance(ends, list) or len(ends) != (1 if kind in ONE else 2):
        raise ValueError("invalid display or pose")
    for end in ends:
        if not isinstance(end, dict) or set(end) != {"x", "y", "angle"}:
            raise ValueError("a park is not a connection")
        x, y, angle = (end[k] for k in ("x", "y", "angle"))
        if any(type(n) not in (int,float) or not math.isfinite(n) for n in (x,y,angle)):
            raise ValueError("bad coordinate")
        if not (0 <= x <= 16384 and 0 <= y <= 16384 and -360 <= angle <= 360):
            raise ValueError("outside display")
    return row


def read(path):
    if not path.exists():
        return []
    with path.open("rb") as f:
        content = f.read(MAX+1)
    if len(content) > MAX:
        raise ValueError("invalid file size")
    doc = json.loads(content)
    if not isinstance(doc,list) or len(doc) > LIMIT:
        raise ValueError("invalid desktop gear document")
    rows = [checked(row) for row in doc]
    if len({row["id"] for row in rows}) != len(rows):
        raise ValueError("duplicate gear")
    return rows


def mutate(path, payload):
    action = payload.get("action")
    if action == "load" and set(payload) == {"action"}:
        return read(path)
    if action not in ("park","resume") or set(payload) != {"action","row","expected"}:
        raise ValueError("invalid operation")
    row = checked(payload["row"])
    before = payload["expected"]
    if before is not None:
        checked(before)
    path.parent.mkdir(mode=0o700,parents=True,exist_ok=True)
    with (path.parent/"desktop-gear.lock").open("a",encoding="utf-8") as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        rows = read(path)
        current = next((item for item in rows if item["id"]==row["id"]),None)
        if current != before or (action=="resume" and current != row):
            raise ValueError("stale desktop gear")
        rows = [item for item in rows if item["id"]!=row["id"]]
        if action == "park":
            rows.append(row)
        if len(rows) > LIMIT:
            raise ValueError("no more desktop gear slots")
        tmp = None
        try:
            with tempfile.NamedTemporaryFile(mode="w",encoding="utf-8",dir=path.parent,delete=False) as f:
                tmp = f.name
                json.dump(rows,f,allow_nan=False,separators=(",",":"))
                f.flush()
                os.fsync(f.fileno())
            os.replace(tmp,path)
            tmp = None
        finally:
            if tmp:
                os.unlink(tmp)
        return rows


def main():
    try:
        root = os.environ.get("POST_APOLLO_QS_DATA_DIR","")
        base = Path(root)
        if not root or not base.is_absolute() or str(base)!=root or ".." in base.parts:
            raise ValueError("invalid data directory")
        raw = sys.stdin.buffer.readline(MAX+1)
        if not raw.endswith(b"\n") or len(raw)>MAX:
            raise ValueError("invalid request")
        rows = mutate(base/"hi-fi"/"desktop-gear-v1.json",json.loads(raw))
        print(json.dumps({"state":"ok","rows":rows},ensure_ascii=True,allow_nan=False,separators=(",",":")))
    except (OSError,TypeError,ValueError,OverflowError,AttributeError):
        print('{"state":"refused"}')
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
