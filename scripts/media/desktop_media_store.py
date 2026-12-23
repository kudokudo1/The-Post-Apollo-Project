#!/usr/bin/env python3
"""Explicit app-local Desktop placements. Never moves or opens media for playback."""
from __future__ import annotations

import fcntl
import json
import math
import os
from pathlib import Path
import re
import stat
import sys
import tempfile
from urllib.parse import unquote, urlsplit
from uuid import uuid4

from hifi_choose_directory import checked_directory

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_record_take import TAKE_NAME, is_private_take, private_folder, take_identity


CAPACITY = 48
MAX_BYTES = 256 * 1024
RECORD_ID = re.compile(r"[a-f0-9]{32}")
FINGERPRINT = re.compile(r"[0-9]+(?::[0-9]+){4}")
# Match the desktop's actual safe output name; no fallback to another output.
OUTPUT = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.:/@+\-]{0,116}")
CASSETTE_FACE = (225.5, 132.5)  # MediaCassettePhysical.js painted front


def default_path() -> Path:
    root = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    if not root.is_absolute():
        raise ValueError("Desktop media state must be local")
    return root / "post-apollo-media" / "desktop-media-v1.json"


def exact(obj, keys):
    return type(obj) is dict and obj.keys() == set(keys.split())


def matches(pattern, value):
    return type(value) is str and bool(pattern.fullmatch(value))


def number(value, minimum, maximum):
    return type(value) in (int, float) and minimum <= value <= maximum \
        and math.isfinite(value)


def canonical_path(path):
    return type(path) is str and 1 < len(path) <= 2000 and Path(path).is_absolute() \
        and not any(ord(c) < 32 or c in '"\\' for c in path) \
        and str(Path(path)) == path and ".." not in Path(path).parts


def viewport(row, with_position):
    keys = "output screenWidth screenHeight x y" if with_position else "output screenWidth screenHeight"
    if not exact(row, keys) or not matches(OUTPUT, row["output"]):
        raise ValueError("Invalid output identity")
    if not all(type(row[k]) is int and 1 <= row[k] <= 32768
               for k in ("screenWidth", "screenHeight")):
        raise ValueError("Invalid output size")
    if with_position and not all(number(row[k], 0, 32768) for k in ("x", "y")):
        raise ValueError("Invalid desktop position")
    return tuple(row[k] for k in ("output", "screenWidth", "screenHeight"))


def source_valid(row):
    if not exact(row, "kind ref identity"):
        raise ValueError("Invalid source record")
    kind, ref, identity = row["kind"], row["ref"], row["identity"]
    if kind == "take":
        if not matches(TAKE_NAME, ref) or not matches(FINGERPRINT, identity):
            raise ValueError("Invalid take receipt")
    elif kind == "cassette":
        if not canonical_path(ref) or not matches(re.compile(r"\d+:\d+:\d+"), identity):
            raise ValueError("Invalid cassette receipt")
    else:
        raise ValueError("Unsupported desktop media")


def validate(record):
    if not exact(record, "id source pose size") or not matches(RECORD_ID, record["id"]):
        raise ValueError("Invalid desktop media record")
    source_valid(record["source"])
    _, sw, sh = viewport(record["pose"], True)
    size = record["size"]
    if record["source"]["kind"] == "take":
        if not number(size, 32, 512):
            raise ValueError("Invalid disc diameter")
        width = height = size
    else:
        if not number(size, .10, 3):
            raise ValueError("Invalid cassette scale")
        width, height = (extent * size for extent in CASSETTE_FACE)
    if record["pose"]["x"] + width > sw or record["pose"]["y"] + height > sh:
        raise ValueError("Object does not fit on its exact output")


def folder_fingerprint(path):
    if not canonical_path(path) or not checked_directory(path):
        return None
    source = Path(path)
    try:
        if source.resolve(strict=True) != source or not os.access(source, os.R_OK | os.X_OK):
            return None
        info = source.lstat()
        if stat.S_ISDIR(info.st_mode):
            # Fail closed for an in-place folder change as well as a replacement.
            # ctime is conservative (adding a child requires explicitly re-saving).
            return f"{info.st_dev}:{info.st_ino}:{info.st_ctime_ns}"
    except (OSError, RuntimeError, ValueError):
        pass
    return None


class DesktopMedia:
    def __init__(self, path: Path, take_root: Path):
        self.path = path
        self.take_root = take_root

    def _take_fingerprint(self, name):
        if not matches(TAKE_NAME, name):
            return None
        try:
            owner = private_folder(self.take_root, create=False)
            info = (owner / name).lstat()
            return take_identity(info) if is_private_take(info) else None
        except (OSError, RuntimeError, ValueError):
            return None

    def _present(self, source):
        fingerprint = self._take_fingerprint(source["ref"]) if source["kind"] == "take" \
            else folder_fingerprint(source["ref"])
        return fingerprint == source["identity"]

    def _accept_source(self, receipt):
        if exact(receipt, "kind uri identity") and receipt["kind"] == "take":
            uri = receipt["uri"]
            if type(uri) is not str or len(uri) > 3000:
                raise ValueError("Invalid take URI")
            name = Path(unquote(urlsplit(uri).path)).name
            if not matches(TAKE_NAME, name) or (self.take_root / name).as_uri() != uri:
                raise ValueError("Not this recorder's take")
            source = {"kind": "take", "ref": name, "identity": receipt["identity"]}
        elif exact(receipt, "kind folder identity") and receipt["kind"] == "cassette":
            folder = receipt["folder"]
            source = {"kind": "cassette", "ref": folder, "identity": receipt["identity"]}
        else:
            raise ValueError("Unsupported media receipt")
        source_valid(source)
        if not self._present(source):
            raise ValueError("The exact source is unavailable or changed")
        return source

    def _private_parent(self, create=False):
        parent = self.path.parent
        if create:
            parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        info = parent.lstat()
        if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise PermissionError("Desktop state directory must be private")

    def _private_fd(self, path, flags):
        fd = os.open(path, flags | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            os.close(fd)
            raise PermissionError("Desktop state file must be private")
        return fd

    def _read(self):
        try:
            self._private_parent()
            fd = self._private_fd(self.path, os.O_RDONLY)
        except FileNotFoundError:
            return []
        with os.fdopen(fd, "rb") as handle:
            raw = handle.read(MAX_BYTES + 1)
        if len(raw) > MAX_BYTES:
            raise ValueError("Desktop state too large")
        state = json.loads(raw)
        if not exact(state, "version records") or type(state["version"]) is not int \
                or state["version"] != 1 or type(state["records"]) is not list \
                or len(state["records"]) > CAPACITY:
            raise ValueError("Unsupported Desktop media state")
        records = state["records"]
        for record in records:
            validate(record)
        if len({record["id"] for record in records}) != len(records):
            raise ValueError("Duplicate Desktop media identity")
        return records

    def _edit(self, edit):
        self._private_parent(create=True)
        with os.fdopen(self._private_fd(self.path.with_suffix(".lock"), os.O_RDWR | os.O_CREAT), "r+b") as lock:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
            records = self._read()
            result = edit(records)
            encoded = json.dumps({"version": 1, "records": records},
                                 allow_nan=False, ensure_ascii=True, separators=(",", ":")).encode()
            if len(encoded) > MAX_BYTES:
                raise ValueError("Desktop state too large")
            with tempfile.NamedTemporaryFile(prefix=".desktop-media-", dir=self.path.parent,
                                             delete=False) as handle:
                staged = Path(handle.name)
                try:
                    handle.write(encoded)
                    handle.flush()
                    os.fsync(handle.fileno())
                    os.replace(staged, self.path)
                    parent = os.open(self.path.parent, os.O_DIRECTORY | os.O_RDONLY | os.O_NOFOLLOW)
                    try:
                        os.fsync(parent)
                    finally:
                        os.close(parent)
                finally:
                    staged.unlink(missing_ok=True)
            return result

    def save(self, receipt, pose, size, saved_id=None):
        record = {"id": uuid4().hex if saved_id is None else saved_id,
                  "source": self._accept_source(receipt), "pose": pose, "size": size}
        validate(record)

        def apply(records):
            if not self._present(record["source"]):
                raise ValueError("The exact source changed before saving")
            if saved_id is not None:
                for i, prior in enumerate(records):
                    if prior["id"] == saved_id and prior["source"] == record["source"]:
                        records[i] = record
                        return saved_id
                raise ValueError("No matching Desktop item to update")
            if len(records) >= CAPACITY:
                raise ValueError("Desktop placements are full")
            if any(prior["source"] == record["source"] for prior in records):
                raise ValueError("This exact media item is already saved")
            records.append(record)
            return record["id"]

        return self._edit(apply)

    def restore(self, displays):
        if type(displays) is not list or len(displays) > 32:
            raise ValueError("Invalid output list")
        outputs = [viewport(row, False) for row in displays]
        if len({row[0] for row in outputs}) != len(outputs):
            raise ValueError("Ambiguous display")
        result = []
        for record in self._read():
            source = record["source"]
            if source["kind"] == "cassette":
                actual = folder_fingerprint(source["ref"])
                expected = source["identity"]
                same_dir_changed = actual and actual.rsplit(":", 1)[0] == expected.rsplit(":", 1)[0]
                reason = None if actual == expected else "source-changed" if same_dir_changed else "source-unavailable"
            else:
                reason = None if self._present(source) else "source-unavailable"
            if not reason and viewport(record["pose"], True) not in outputs:
                reason = "display-unavailable"
            if reason is not None:
                result.append({"id": record["id"], "state": reason})
            else:
                source = record["source"]
                receipt = {"kind": "take", "uri": (self.take_root / source["ref"]).as_uri(),
                           "identity": source["identity"]} if source["kind"] == "take" \
                    else {"kind": "cassette", "folder": source["ref"], "identity": source["identity"]}
                result.append({"id": record["id"], "state": "ready", "receipt": receipt,
                               "pose": record["pose"], "size": record["size"]})
        return result

    def forget(self, identity, expected=None):
        if not matches(RECORD_ID, identity):
            raise ValueError("Invalid Desktop item ID")

        def apply(records):
            for i, record in enumerate(records):
                if record["id"] == identity:
                    if expected is not None and (record != expected or not self._present(record["source"])):
                        raise ValueError("Desktop item changed before resuming")
                    del records[i]
                    return identity
            raise ValueError("Desktop item not found")

        return self._edit(apply)


def invoke(store, request):
    # Future caller captures this receipt when it issues the approved physical
    # cassette, not retrospectively at Save. This action is read-only.
    if exact(request, "action folder") and request["action"] == "prove-cassette":
        folder = request["folder"]
        fingerprint = folder_fingerprint(folder)
        return {"state": "source-unavailable"} if fingerprint is None else {
            "state": "verified", "receipt": {"kind": "cassette", "folder": folder,
                                             "identity": fingerprint}}
    if exact(request, "action receipt pose size savedId") and request["action"] == "save":
        return {"state": "saved", "id": store.save(request["receipt"], request["pose"],
                                                   request["size"], request["savedId"])}
    if exact(request, "action displays") and request["action"] == "restore":
        return {"state": "restored", "items": store.restore(request["displays"])}
    if exact(request, "action id receipt pose size") and request["action"] == "forget":
        if type(request["receipt"]) is not dict or request["receipt"].get("kind") not in ("take", "cassette"):
            raise ValueError("Only an exact recorded disc or folder cassette can resume")
        expected = {"id": request["id"], "source": store._accept_source(request["receipt"]),
                    "pose": request["pose"], "size": request["size"]}
        validate(expected)
        return {"state": "forgotten", "id": store.forget(request["id"], expected)}
    if exact(request, "action id") and request["action"] == "forget":
        return {"state": "forgotten", "id": store.forget(request["id"])}
    raise ValueError("Unsupported Desktop media request")
