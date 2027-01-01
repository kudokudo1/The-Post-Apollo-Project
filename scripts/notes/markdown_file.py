#!/usr/bin/env python3
"""Explicit local Markdown transfer. No access to the notebook store."""
import json
import os
from pathlib import Path
import re
import stat
import sys
from urllib.parse import urlsplit, unquote

MAX_UNITS = 65536
MAX_BYTES = 4 * MAX_UNITS + 3
LARGE_UNITS = 1048576
MAX_FRAME = 8 * 1024 * 1024
CONTROL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")


class Refusal(Exception):
    pass


def units(value):
    return len(value.encode("utf-16-le")) // 2


def validate_body(value, maximum=MAX_UNITS):
    if not isinstance(value, str) or CONTROL.search(value):
        raise Refusal("INVALID_TEXT")
    try:
        if units(value) > maximum:
            raise Refusal("BODY_TOO_LONG")
        return value.encode("utf-8")
    except UnicodeError:
        raise Refusal("INVALID_UTF8") from None


def selected_path(url):
    if not isinstance(url, str) or len(url) > 16384:
        raise Refusal("INVALID_PATH")
    parsed = urlsplit(url)
    if parsed.scheme != "file" or parsed.netloc not in ("", "localhost") or parsed.query or parsed.fragment:
        raise Refusal("LOCAL_FILE_REQUIRED")
    value = unquote(parsed.path, encoding="utf-8", errors="strict")
    if not value.startswith("/") or "\x00" in value:
        raise Refusal("INVALID_PATH")
    path = Path(value)
    if path.suffix.lower() not in (".md", ".markdown"):
        raise Refusal("MARKDOWN_EXTENSION_REQUIRED")
    return path


def import_file(path, maximum=MAX_UNITS):
    max_bytes = 4 * maximum + 3
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        before = os.fstat(fd)
        if not stat.S_ISREG(before.st_mode):
            raise Refusal("REGULAR_FILE_REQUIRED")
        if before.st_size > max_bytes:
            raise Refusal("BODY_TOO_LONG")
        with os.fdopen(fd, "rb", closefd=False) as stream:
            raw = stream.read(max_bytes + 1)
        after = os.fstat(fd)
        if len(raw) != before.st_size or len(raw) > max_bytes or (
            before.st_mtime_ns, before.st_ctime_ns, before.st_size
        ) != (after.st_mtime_ns, after.st_ctime_ns, after.st_size):
            raise Refusal("SOURCE_CHANGED")
    finally:
        os.close(fd)
    try:
        body = raw.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    except UnicodeError:
        raise Refusal("INVALID_UTF8") from None
    validate_body(body, maximum)
    title = re.sub(r"[\x00-\x1f\x7f]", " ", path.stem).strip() or "Imported note"
    while units(title) > 120:
        title = title[:-1]
    return {"ok": True, "action": "import", "title": title.rstrip(), "body": body}


def export_file(path, body, maximum=MAX_UNITS):
    raw = validate_body(body, maximum)
    # Pin the selected directory. Publish via exclusive hard link; existing
    # names, including dangling links, are never replaced.
    dfd = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
    temp = None
    try:
        import secrets
        temp = ".post-apollo-note-" + secrets.token_hex(16) + ".tmp"
        fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW,
                     0o600, dir_fd=dfd)
        try:
            with os.fdopen(fd, "wb") as stream:
                stream.write(raw)
                stream.flush()
                os.fsync(stream.fileno())
            try:
                os.link(temp, path.name, src_dir_fd=dfd, dst_dir_fd=dfd, follow_symlinks=False)
            except FileExistsError:
                raise Refusal("FILE EXISTS // CHOOSE NEW NAME") from None
            os.fsync(dfd)
        finally:
            os.unlink(temp, dir_fd=dfd)
            temp = None
        os.fsync(dfd)
    finally:
        os.close(dfd)
    return {"ok": True, "action": "export"}


def run(request):
    if not isinstance(request, dict) or set(request) not in ({"action", "url", "body"}, {"action", "url", "body", "maxUnits"}, {"action", "destination", "body", "maxUnits"}):
        raise Refusal("INVALID_REQUEST")
    maximum = request.get("maxUnits", MAX_UNITS)
    if type(maximum) is not int or maximum not in (MAX_UNITS, LARGE_UNITS):
        raise Refusal("INVALID_LIMIT")
    if "destination" in request:
        if request["action"]!="export":raise Refusal("INVALID_REQUEST")
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"media"))
        import credenza_new_file as destination
        try:
            with destination.selected(request["destination"],{".md",".markdown"}) as path:return export_file(path,request["body"],maximum)
        except destination.Refused as exc:raise Refusal(str(exc)) from None
    path = selected_path(request["url"])
    if request["action"] == "import" and request["body"] == "":
        return import_file(path, maximum)
    if request["action"] == "export":
        return export_file(path, request["body"], maximum)
    raise Refusal("INVALID_REQUEST")


def main():
    try:
        frame = sys.stdin.buffer.readline(MAX_FRAME + 1)
        if len(frame) > MAX_FRAME or not frame.endswith(b"\n"):
            raise Refusal("INVALID_FRAME")
        result = run(json.loads(frame))
    except Refusal as exc:
        result = {"ok": False, "code": str(exc)}
    except (UnicodeError, ValueError, TypeError, OSError):
        # Never return user content, paths or arbitrary exception text.
        result = {"ok": False, "code": "FILE ACCESS NOT CONFIRMED"}
    print(json.dumps(result, ensure_ascii=True))
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
