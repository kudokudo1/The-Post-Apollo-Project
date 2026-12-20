"""Visual-only ApolloSong layout storage and restore planning.

The caller supplies the canonical factory snapshot and the current socket
catalog. This module owns neither a Qt handle nor an audio route.
"""
from __future__ import annotations

import collections
import fcntl
import json
import math
import os
from pathlib import Path
import re
import stat
import tempfile

VERSION = 1
KINDS = {"analog": "analog", "analog-mode": "analog", "usb-c": "usb-c"}
LIMIT = 512 * 1024
KEY = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.:/@+-]{0,127}\Z")
SPAWN = re.compile(r"apollosong-gear-([1-9][0-9]{0,8})\Z")


def default_path():
    root = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    return root / "post-apollo-media" / "apollosong-cord-layouts-v1.json"


def _token(value):
    return isinstance(value, str) and KEY.fullmatch(value) is not None


def _number(value, lo, hi):
    return type(value) in (int, float) and lo <= value <= hi and math.isfinite(value)


def _name(value):
    return isinstance(value, str) and 1 <= len(value) <= 80 and value == value.strip() and value.isprintable()


def _keys(value, expected):
    return isinstance(value, dict) and value.keys() == set(expected.split())


def _version(value):
    return type(value) is int and value == VERSION


def validate(layout):
    """Return an independent normalized snapshot; refuse unknown fields."""
    if not _keys(layout, "version cords") or not _version(layout["version"]):
        raise ValueError("Unsupported cord snapshot")
    cords = layout["cords"]
    if not isinstance(cords, list) or len(cords) > 120:
        raise ValueError("Invalid cord inventory")
    ids, heads, result = set(), set(), []
    for cord in cords:
        if not _keys(cord, "id origin kind mode output ends"):
            raise ValueError("Unknown cord fields")
        ident, origin, kind, mode, output, ends = (cord[k] for k in ("id","origin","kind","mode","output","ends"))
        if not _token(ident) or ident in ids or not _token(output):
            raise ValueError("Invalid cord or output identity")
        if origin not in ("stock", "spawned") or bool(SPAWN.fullmatch(ident)) != (origin == "spawned"):
            raise ValueError("Invalid cord origin")
        if not isinstance(kind, str) or kind not in KINDS:
            raise ValueError("Unknown cord connector")
        if (kind == "analog-mode" and mode not in ("stereo", "mono")) or (kind != "analog-mode" and mode is not None):
            raise ValueError("Invalid inline mode")
        if not isinstance(ends, list) or len(ends) != 2:
            raise ValueError("Every cord must have two ordered ends")
        ids.add(ident)
        normalized = []
        for end in ends:
            if not isinstance(end, dict) or not _token(end.get("head")) or end["head"] in heads:
                raise ValueError("Invalid or duplicate head")
            head = end["head"]
            heads.add(head)
            if _keys(end, "head socket") and _token(end["socket"]):
                normalized.append(dict(end))
            elif _keys(end, "head unplaced") and end["unplaced"] is True and origin == "stock":
                normalized.append(dict(end))
            elif _keys(end, "head x y angle") and _number(end["x"], 0, 65535) and _number(end["y"], 0, 65535) and _number(end["angle"], -360, 360):
                normalized.append(dict(end))
            else:
                raise ValueError("Invalid saved seat or parking pose")
        result.append(dict(cord, ends=normalized))
    return {"version": VERSION, "cords": result}


def preview(layout, factory, sockets, outputs):
    """Plan against current observed sockets without releasing any occupant.

    sockets maps exact ID to {connector, output, exposed, occupant}. Provider
    policy can supply allowedHeads for a mount with more restrictive fitting.
    outputs maps stable output token to its current local (width, height).
    """
    target, canonical = validate(layout), validate(factory)
    if any(c["origin"] != "stock" for c in canonical["cords"]):
        raise ValueError("Factory must contain stock cords only")
    factories = {c["id"]: c for c in canonical["cords"]}
    factory_heads = {e["head"] for c in canonical["cords"] for e in c["ends"]}
    counts = collections.Counter(e["socket"] for c in target["cords"] for e in c["ends"] if "socket" in e)
    next_serial = 1
    rows = []
    for c in target["cords"]:
        stock = factories.get(c["id"])
        bad_identity = False
        if c["origin"] == "stock":
            bad_identity = not stock or stock["kind"] != c["kind"] or [e["head"] for e in stock["ends"]] != [e["head"] for e in c["ends"]]
        else:
            serial = int(SPAWN.fullmatch(c["id"])[1])
            next_serial = max(next_serial, serial + 1)
            if c["kind"] == "usb-c":
                expected = [c["id"] + ":a", c["id"] + ":b"]
            else:
                expected = [c["id"] + ":out-plug", c["id"] + ":loose-end"]
            bad_identity = [e["head"] for e in c["ends"]] != expected or any(e["head"] in factory_heads for e in c["ends"])
        display = outputs.get(c["output"])
        ends = []
        for e in c["ends"]:
            status = "ready"
            if bad_identity:
                status = "unknown-cord-identity"
            elif not display:
                status = "missing-output"
            elif "socket" in e:
                row = sockets.get(e["socket"])
                if counts[e["socket"]] != 1:
                    status = "duplicate-seat"
                elif not row:
                    status = "missing-socket"
                elif row.get("output") != c["output"]:
                    status = "different-output"
                elif row.get("connector") != KINDS[c["kind"]] or (
                     row.get("allowedHeads") is not None and e["head"] not in row["allowedHeads"]):
                    status = "incompatible-socket"
                elif row.get("occupant") not in (None, "", e["head"]):
                    status = "occupied-socket"
                elif row.get("exposed") is not True:
                    status = "covered-socket"
            elif e.get("unplaced") is True:
                status = "unplaced-stock-end"
            elif not (e["x"] < display[0] and e["y"] < display[1]):
                status = "parking-outside-output"
            ends.append(dict(e, status=status))
        rows.append(dict(c, ends=ends, ready=all(e["status"] == "ready" for e in ends)))
    return dict(visualOnly=True, ready=all(row["ready"] for row in rows), cords=rows, nextSerial=next_serial)


class CordLayouts:
    """Only explicit saves write; load/preview never update any slot."""
    def __init__(self, path=None):
        self.path = Path(path) if path is not None else default_path()

    def _private_parent(self, create=False):
        parent = self.path.parent
        if create:
            parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        info = parent.lstat()
        if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise PermissionError("Cord layouts require a private state directory")

    def _private_fd(self, path, flags):
        fd = os.open(path, flags | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            os.close(fd)
            raise PermissionError("Cord layouts require a private regular file")
        return fd

    def _read(self):
        try:
            self._private_parent()
            fd = self._private_fd(self.path, os.O_RDONLY)
        except FileNotFoundError:
            return {"version": VERSION, "userDefault": None, "presets": {}}
        with os.fdopen(fd, "rb") as handle:
            data = handle.read(LIMIT + 1)
        if len(data) > LIMIT:
            raise ValueError("Cord layout store is too large")
        state = json.loads(data)
        if not _keys(state, "version userDefault presets") or not _version(state["version"]):
            raise ValueError("Unsupported cord layout store")
        if not isinstance(state["presets"], dict) or len(state["presets"]) > 48:
            raise ValueError("Invalid preset inventory")
        for name, layout in state["presets"].items():
            if not _name(name):
                raise ValueError("Invalid saved preset name")
            validate(layout)
        if state["userDefault"] is not None:
            validate(state["userDefault"])
        return state

    def startup(self, factory):
        canonical = validate(factory)
        if any(c["origin"] != "stock" for c in canonical["cords"]):
            raise ValueError("Factory must contain stock cords only")
        saved = self._read()["userDefault"]
        return {"source":"factory" if saved is None else "user-default",
                "layout":canonical if saved is None else saved}

    def load_named(self, name):
        return self._read()["presets"][name]

    def names(self):
        return sorted(self._read()["presets"], key=str.casefold)

    def save_default(self, layout):
        self._save(validate(layout), None, False)

    def save_named(self, name, layout, *, update=False):
        if not _name(name):
            raise ValueError("Invalid preset name")
        self._save(validate(layout), name, update)

    def _save(self, layout, name, update):
        self._private_parent(create=True)
        fd = self._private_fd(self.path.with_name(self.path.name + ".lock"), os.O_RDWR | os.O_CREAT)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX)
            state = self._read()
            if name is None:
                state["userDefault"] = layout
            else:
                exists = name in state["presets"]
                if exists and not update:
                    raise FileExistsError(name)
                if update and not exists:
                    raise KeyError(name)
                if not exists and len(state["presets"]) >= 48:
                    raise ValueError("Preset inventory is full")
                state["presets"][name] = layout
            encoded = json.dumps(state, ensure_ascii=False, allow_nan=False, sort_keys=True).encode()
            if len(encoded) > LIMIT:
                raise ValueError("Cord layout store is too large")
            with tempfile.NamedTemporaryFile(prefix=".cord-layouts-", dir=self.path.parent, delete=False) as handle:
                temp = Path(handle.name)
                try:
                    handle.write(encoded)
                    handle.flush()
                    os.fsync(handle.fileno())
                    os.replace(temp, self.path)
                    reserve = os.open(self.path.parent, os.O_DIRECTORY | os.O_RDONLY | os.O_NOFOLLOW)
                    try:
                        os.fsync(reserve)
                    finally:
                        os.close(reserve)
                finally:
                    temp.unlink(missing_ok=True)
        finally:
            os.close(fd)


    def load_default(self):
        return self._read()["userDefault"]


def request(store, command):
    action = command.get("action")
    if action == "read-startup":
        return {"ok":True, "startupLayout":store.load_default()}
    if action == "save-default":
        store.save_default(command["layout"])
    elif action in ("save-named", "update-named"):
        store.save_named(command["name"], command["layout"], update=action == "update-named")
    elif action in ("preview-factory", "preview-default", "preview-named"):
        factory = command["factory"]
        if action == "preview-factory":
            layout = factory
        elif action == "preview-default":
            layout = store.load_default()
            if layout is None:
                raise ValueError("My Default has not been saved")
        else:
            layout = store.load_named(command["name"])
        return {"ok":True, "preview":preview(layout,factory,command["sockets"],command["outputs"])}
    elif action != "list":
        raise ValueError("Unknown layout action")
    return {"ok":True, "names":store.names(), "hasDefault":store.load_default() is not None}


if __name__ == "__main__":
    import sys

    try:
        raw = sys.stdin.buffer.readline(LIMIT + 1)
        if len(raw) > LIMIT:
            raise ValueError("Layout request is too large")
        command = json.loads(raw)
        if not isinstance(command, dict):
            raise ValueError("Invalid layout request")
        print(json.dumps(request(CordLayouts(), command), ensure_ascii=False))
    except FileExistsError:
        print(json.dumps({"ok":False, "error":"That preset exists. Choose Update Preset to replace it."}))
    except KeyError:
        print(json.dumps({"ok":False, "error":"Preset or layout information not found."}))
    except PermissionError:
        print(json.dumps({"ok":False, "error":"Private layout storage is unavailable."}))
    except (OSError, ValueError, TypeError):
        print(json.dumps({"ok":False, "error":"Layout could not be read, saved or validated."}))
