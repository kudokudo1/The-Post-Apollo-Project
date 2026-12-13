#!/usr/bin/env python3
"""Read-only, explicit local text selection candidate; no model or storage."""
import json
import os
import re
import stat
import sys
from contextlib import contextmanager, ExitStack
from pathlib import Path
from urllib.parse import urlsplit, unquote

MAX_BYTES = 4096
MAX_FRAME = 32768
CONTROL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")

class Refusal(Exception):
    pass

def selected_path(url):
    if not isinstance(url, str) or len(url) > 4096 or not url.startswith("file:///"):
        raise Refusal("LOCAL_FILE_REQUIRED")
    if CONTROL.search(url) or re.search(r"%(?![0-9a-fA-F]{2})", url):
        raise Refusal("INVALID_PATH")
    parsed = urlsplit(url)
    if parsed.netloc or parsed.query or parsed.fragment or parsed.scheme != "file":
        raise Refusal("INVALID_PATH")
    decoded = unquote(parsed.path, encoding="utf-8", errors="strict")
    parts = decoded.split("/")
    path = Path(decoded)
    if (not path.is_absolute() or CONTROL.search(decoded) or len(parts) > 65
            or any(part in ("", ".", "..") for part in parts[1:])
            or path.suffix.lower() not in (".txt", ".md", ".markdown")):
        raise Refusal("SUPPORTED_TEXT_FILE_REQUIRED")
    return parts[1:]

def directory_identity(info):
    return [str(value) for value in (info.st_dev, info.st_ino, info.st_mode,
                                     info.st_uid, info.st_gid)]

def file_identity(info):
    # Decimal strings preserve Linux inode/time precision in QML/JSON clients.
    return directory_identity(info) + [str(value) for value in
        (info.st_nlink, info.st_size, info.st_mtime_ns, info.st_ctime_ns)]

@contextmanager
def pinned_selection(url):
    """No symlink traversal, no content open until regular file identity checked."""
    parts = selected_path(url)
    with ExitStack() as stack:
        def retain(fd):
            stack.callback(os.close, fd)
            return fd
        flags = os.O_PATH | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
        parent = retain(os.open("/", flags))
        directories = [directory_identity(os.fstat(parent))]
        for name in parts[:-1]:
            parent = retain(os.open(name, flags, dir_fd=parent))
            directories.append(directory_identity(os.fstat(parent)))
        leaf = retain(os.open(parts[-1], os.O_PATH | os.O_NOFOLLOW | os.O_CLOEXEC,
                              dir_fd=parent))
        before = os.fstat(leaf)
        if not stat.S_ISREG(before.st_mode):
            raise Refusal("REGULAR_FILE_REQUIRED")
        if before.st_size > MAX_BYTES:
            raise Refusal("TEXT_LIMIT")
        receipt = {"url": url, "directories": directories, "file": file_identity(before)}
        yield leaf, receipt

def inspect_selected(url):
    # Metadata only. This is an observation, not a capability or consent grant.
    with pinned_selection(url) as (_, receipt):
        return {"ok": True, "identity": receipt}

def read_selected(url, expected=None):
    with pinned_selection(url) as (leaf, receipt):
        if expected is not None and expected != receipt:
            raise Refusal("SELECTION_CHANGED")
        # Reopen the pinned regular inode, not the original pathname. Linux
        # procfs is required; no fallback to a fresh path lookup.
        fd = os.open("/proc/self/fd/" + str(leaf), os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
        try:
            before = os.fstat(fd)
            if file_identity(before) != receipt["file"]:
                raise Refusal("SOURCE_CHANGED")
            with os.fdopen(fd, "rb", closefd=False) as stream:
                raw = stream.read(MAX_BYTES + 1)
            if (len(raw) > MAX_BYTES or len(raw) != before.st_size
                    or file_identity(os.fstat(fd)) != receipt["file"]):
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
        if not isinstance(request, dict):
            raise Refusal("INVALID_REQUEST")
        if set(request) == {"url"}:
            # Existing disposable fixture compatibility only; not selection
            # continuity evidence. Production mount remains held.
            result = read_selected(request["url"])
        elif set(request) == {"action", "url"} and request["action"] == "inspect":
            result = inspect_selected(request["url"])
        elif (set(request) == {"action", "url", "identity"}
              and request["action"] == "read" and isinstance(request["identity"], dict)):
            result = read_selected(request["url"], request["identity"])
        else:
            raise Refusal("INVALID_REQUEST")
    except Refusal as exc:
        result = {"ok": False, "code": str(exc)}
    except (ValueError, TypeError, OSError, UnicodeError):
        result = {"ok": False, "code": "FILE_ACCESS_NOT_CONFIRMED"}
    print(json.dumps(result, ensure_ascii=True))
    return 0 if result["ok"] else 1

if __name__ == "__main__":
    sys.exit(main())
