#!/usr/bin/env python3
"""Read-only, explicit local text selection candidate; no model or storage."""
import json
import os
import re
import stat
import sys
from pathlib import Path
from urllib.parse import urlsplit, unquote

MAX_BYTES = 4096
MAX_FRAME = 32768
CONTROL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")

class Refusal(Exception):
    pass

def read_selected(url):
    if not isinstance(url, str) or len(url) > 4096 or not url.startswith("file:///"):
        raise Refusal("LOCAL_FILE_REQUIRED")
    if CONTROL.search(url) or re.search(r"%(?![0-9a-fA-F]{2})", url):
        raise Refusal("INVALID_PATH")
    parsed = urlsplit(url)
    if parsed.netloc or parsed.query or parsed.fragment or parsed.scheme != "file":
        raise Refusal("INVALID_PATH")
    path = Path(unquote(parsed.path, encoding="utf-8", errors="strict"))
    if not path.is_absolute() or CONTROL.search(str(path)) or path.suffix.lower() not in (".txt", ".md", ".markdown"):
        raise Refusal("SUPPORTED_TEXT_FILE_REQUIRED")
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
    try:
        before = os.fstat(fd)
        if not stat.S_ISREG(before.st_mode):
            raise Refusal("REGULAR_FILE_REQUIRED")
        if before.st_size > MAX_BYTES:
            raise Refusal("TEXT_LIMIT")
        with os.fdopen(fd, "rb", closefd=False) as stream:
            raw = stream.read(MAX_BYTES + 1)
        after = os.fstat(fd)
        if len(raw) > MAX_BYTES or len(raw) != before.st_size or (
            before.st_size, before.st_mtime_ns, before.st_ctime_ns
        ) != (after.st_size, after.st_mtime_ns, after.st_ctime_ns):
            raise Refusal("SOURCE_CHANGED")
    finally:
        os.close(fd)
    text = raw.decode("utf-8", errors="strict")
    if CONTROL.search(text):
        raise Refusal("INVALID_TEXT")
    return {"ok": True, "text": text}

def main():
    try:
        frame = sys.stdin.buffer.readline(MAX_FRAME + 1)
        if len(frame) > MAX_FRAME or not frame.endswith(b"\n"):
            raise Refusal("INVALID_FRAME")
        request = json.loads(frame)
        if not isinstance(request, dict) or set(request) != {"url"}:
            raise Refusal("INVALID_REQUEST")
        result = read_selected(request["url"])
    except Refusal as exc:
        result = {"ok": False, "code": str(exc)}
    except (ValueError, TypeError, OSError, UnicodeError):
        result = {"ok": False, "code": "FILE_ACCESS_NOT_CONFIRMED"}
    print(json.dumps(result, ensure_ascii=True))
    return 0 if result["ok"] else 1

if __name__ == "__main__":
    sys.exit(main())
