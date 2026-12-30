#!/usr/bin/env python3
"""Soul-owned local Canvas archive. Explicit commands, bounded data-only records."""
import fcntl
import hashlib
import json
import math
import os
import pathlib
import re
import stat
import sys
import tempfile
import time
import uuid

LIMIT = 16384
MAX_CANVASES = 256
MAX_WORLD = 1_000_000
ID = re.compile(r"[a-f0-9]{32}\Z")
DIGEST = re.compile(r"[a-f0-9]{64}\Z")


class Refused(ValueError):
    pass


def need(ok, reason="INVALID_CANVAS"):
    if not ok:
        raise Refused(reason)


def exact(obj, keys):
    need(isinstance(obj, dict) and set(obj) == set(keys))


def integer(v, lo, hi):
    need(type(v) is int and lo <= v <= hi)
    return v


def finite(v, lo, hi):
    need(type(v) in (int, float) and math.isfinite(v) and lo <= v <= hi)
    return v


def name(v):
    need(isinstance(v, str) and v == v.strip() and 1 <= len(v.encode("utf-16-le")) // 2 <= 48
         and not any(ord(c) < 32 or 127 <= ord(c) <= 159 or ord(c) in (0x2028, 0x2029) for c in v))
    return v


def document(obj):
    need(isinstance(obj, dict) and type(obj.get("version")) is int and obj["version"] in (1, 2))
    common=("version", "name", "x", "y", "worldWidth", "worldHeight", "camera", "content")
    exact(obj, common + (("size",) if obj["version"] == 1 else ("width", "height", "metadata")))
    name(obj["name"])
    if obj["version"] == 1:
        bw=bh=integer(obj["size"],8,MAX_WORLD)
    else:
        bw=integer(obj["width"],8,MAX_WORLD)
        bh=integer(obj["height"],8,MAX_WORLD)
        meta=obj["metadata"]
        exact(meta,("dpi","colorExpression","unit","project","paperColor"))
        integer(meta["dpi"],1,2400)
        need(meta["colorExpression"] in ("RGB","CMYK","Grayscale") and meta["unit"] in ("px","in","cm"))
        integer(meta["project"],1,6)
        need(meta["paperColor"] is None or isinstance(meta["paperColor"],str) and re.fullmatch(r"#[0-9a-fA-F]{6}",meta["paperColor"]))
    width = integer(obj["worldWidth"], 64, MAX_WORLD)
    height = integer(obj["worldHeight"], 64, MAX_WORLD)
    integer(obj["x"], 0, width - bw)
    integer(obj["y"], 0, height - bh)
    cam = obj["camera"]
    exact(cam, ("x", "y", "zoom"))
    finite(cam["x"], 0, MAX_WORLD)
    finite(cam["y"], 0, MAX_WORLD)
    finite(cam["zoom"], 1 / 4096, 16)
    # No unsupported artwork is silently omitted. Asset layer admission is separate.
    need(obj["content"] == [], "CONTENT_NOT_SUPPORTED")
    return obj


def canon(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def digest(obj):
    return hashlib.sha256(canon(obj)).hexdigest()


def ref(obj):
    exact(obj, ("id", "revision", "sha256"))
    need(isinstance(obj["id"], str) and ID.fullmatch(obj["id"]))
    integer(obj["revision"], 1, 2**31 - 1)
    need(isinstance(obj["sha256"], str) and DIGEST.fullmatch(obj["sha256"]))
    return obj


def folder(create):
    data = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share")
    need(data.is_absolute(), "UNSAFE_DATA_PARENT")
    data = data.resolve()
    if create:
        data.mkdir(parents=True, exist_ok=True)
    current = data
    for component in ("post-apollo", "soul", "canvases"):
        current = current / component
        if create:
            current.mkdir(mode=0o700, exist_ok=True)
        if not current.exists():
            need(not current.is_symlink(), "UNSAFE_STORAGE")
            return None
        info = current.lstat()
        need(stat.S_ISDIR(info.st_mode) and not current.is_symlink() and info.st_uid == os.getuid()
             and not info.st_mode & 0o022, "UNSAFE_STORAGE")
    return current


def read_file(path):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
    try:
        st = os.fstat(fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid() and st.st_size <= LIMIT,
             "UNSAFE_STORAGE")
        with os.fdopen(fd, "rb", closefd=False) as f:
            data = f.read(LIMIT + 1)
        need(len(data) <= LIMIT)
        record = json.loads(data)
        exact(record, ("ref", "document", "updatedNs"))
        key = ref(record["ref"])
        need(path.name == key["id"] + ".json")
        doc = document(record["document"])
        integer(record["updatedNs"], 1, 2**63 - 1)
        need(key["sha256"] == digest({"id": key["id"], "revision": key["revision"], "document": doc}),
             "DOCUMENT_DIGEST_MISMATCH")
        return record
    finally:
        os.close(fd)


def listing(root):
    if root is None:
        return []
    paths = [p for p in root.iterdir() if p.suffix == ".json"]
    need(len(paths) <= MAX_CANVASES, "ARCHIVE_LIMIT")
    records = [read_file(p) for p in paths]
    records.sort(key=lambda r: (r["updatedNs"], r["ref"]["id"]), reverse=True)
    return [{"ref": r["ref"], "name": r["document"]["name"], "width": r["document"].get("width",r["document"].get("size")), "height": r["document"].get("height",r["document"].get("size")),
             "updatedNs": str(r["updatedNs"])} for r in records]


def get(root, key):
    key = ref(key)
    need(root is not None, "DOCUMENT_NOT_FOUND")
    path = root / (key["id"] + ".json")
    need(path.exists(), "DOCUMENT_NOT_FOUND")
    value = read_file(path)
    need(value["ref"] == key, "STALE_DOCUMENT")
    return value


def atomic(root, path, payload):
    encoded = canon(payload) + b"\n"
    need(len(encoded) <= LIMIT)
    fd, temp = tempfile.mkstemp(prefix=".canvas-", dir=root)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(encoded)
            f.flush()
            os.fsync(f.fileno())
        os.replace(temp, path)
        dir_fd = os.open(root, os.O_DIRECTORY)
        try:
            os.fsync(dir_fd)
        finally:
            os.close(dir_fd)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)


def run(req):
    need(isinstance(req, dict) and isinstance(req.get("operation"), str))
    op = req["operation"]
    if op == "list":
        exact(req, ("operation",))
        return {"ok": True, "entries": listing(folder(False))}
    if op == "open":
        exact(req, ("operation", "ref"))
        return {"ok": True, "entry": get(folder(False), req["ref"])}
    need(op == "save", "UNSUPPORTED_OPERATION")
    exact(req, ("operation", "source", "document"))
    doc = document(req["document"])
    source = req["source"]
    if source is not None:
        ref(source)
    root = folder(True)
    lock_fd = os.open(root / ".lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        st = os.fstat(lock_fd)
        need(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid(), "UNSAFE_STORAGE")
        fcntl.flock(lock_fd, fcntl.LOCK_EX)
        if source is not None:
            previous = get(root, source)
            identity = previous["ref"]["id"]
            revision = previous["ref"]["revision"] + 1
            need(revision < 2**31, "REVISION_LIMIT")
        else:
            need(len(listing(root)) < MAX_CANVASES, "ARCHIVE_LIMIT")
            identity = uuid.uuid4().hex
            revision = 1
        core = {"id": identity, "revision": revision, "document": doc}
        published = {"id": identity, "revision": revision, "sha256": digest(core)}
        record = {"ref": published, "document": doc, "updatedNs": time.time_ns()}
        path = root / (identity + ".json")
        atomic(root, path, record)
        need(read_file(path) == record, "OUTCOME_UNKNOWN")
        return {"ok": True, "entry": record, "entries": listing(root)}
    finally:
        os.close(lock_fd)


if __name__ == "__main__":
    try:
        raw = sys.stdin.buffer.readline(LIMIT + 1)
        need(len(raw) <= LIMIT and raw.endswith(b"\n"))
        result = run(json.loads(raw))
    except Refused as exc:
        result = {"ok": False, "reason": str(exc)}
    except (OSError, ValueError, UnicodeError, OverflowError):
        result = {"ok": False, "reason": "UNAVAILABLE_OR_INVALID_ARCHIVE"}
    print(json.dumps(result, ensure_ascii=False, separators=(",", ":")))
