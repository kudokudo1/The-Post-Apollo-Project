#!/usr/bin/env python3
"""Observe regular-file allocated bytes beneath one explicitly selected Credenza folder."""

import argparse
import json
import os
import signal
import stat
from contextlib import contextmanager

from credenza_file_mutation import folder as allowed_folder


DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
ENTRY = os.O_PATH | os.O_NOFOLLOW | os.O_CLOEXEC
MAX_DEPTH = 32


class Budget(Exception):
    pass


class Stale(Exception):
    pass


@contextmanager
def fd(path, flags, parent=None):
    opened = os.open(path, flags, dir_fd=parent)
    try:
        yield opened
    finally:
        os.close(opened)


def mount_id(opened):
    # st_dev alone misses same-device bind mounts.
    with open(f"/proc/self/fdinfo/{opened}", encoding="ascii") as info:
        for line in info:
            if line.startswith("mnt_id:"):
                return int(line.split()[1])
    raise OSError("mount identity unavailable")


def identity(info):
    return (info.st_dev, info.st_ino)


def verify(info, expected):
    if identity(info) != expected:
        raise Stale()


def verify_dir(parent, name, opened, before):
    now = os.stat(name, dir_fd=parent, follow_symlinks=False)
    if (identity(now) != identity(before) or now.st_ctime_ns != before.st_ctime_ns
            or os.fstat(opened).st_ctime_ns != before.st_ctime_ns):
        raise Stale()


def measure(a):
    path = a.parent if a.name == "." else os.path.join(a.parent, a.name)
    result = dict(state="ready", path=path, dev=str(a.dev), ino=str(a.ino),
                  bytes=0, files=0, folders=0, entries=0, limited=False,
                  reason="", basis="allocated")
    seen = set()
    omissions = set()

    def visit(opened, root_mount, depth):
        with os.scandir(opened) as names:
            for row in names:
                if result["entries"] >= a.max_entries:
                    raise Budget("entry_limit")
                result["entries"] += 1
                with fd(row.name, ENTRY, opened) as entry:
                    observed = os.fstat(entry)
                    if stat.S_ISLNK(observed.st_mode):
                        continue
                    if mount_id(entry) != root_mount:
                        omissions.add("mount_boundary")
                        continue
                    if stat.S_ISDIR(observed.st_mode):
                        result["folders"] += 1
                        if depth >= MAX_DEPTH:
                            omissions.add("depth_limit")
                            continue
                        try:
                            with fd(row.name, DIR, opened) as nested:
                                verify(os.fstat(nested), identity(observed))
                                if mount_id(nested) != root_mount:
                                    raise Stale()
                                try:
                                    visit(nested, root_mount, depth + 1)
                                finally:
                                    verify_dir(opened, row.name, nested, observed)
                        except PermissionError:
                            omissions.add("unreadable")
                    elif stat.S_ISREG(observed.st_mode):
                        key = identity(observed)
                        if key not in seen:
                            seen.add(key)
                            result["files"] += 1
                            result["bytes"] += max(0, observed.st_blocks) * 512

    def timeout(_signal, _frame):
        raise Budget("time_limit")

    signal.signal(signal.SIGALRM, timeout)
    try:
        signal.setitimer(signal.ITIMER_REAL, a.max_ms / 1000)
        with allowed_folder(a.parent) as parent:
            verify(os.fstat(parent), (a.parent_dev, a.parent_ino))
            parent_mount = mount_id(parent)
            with fd(a.name, DIR, parent) as root:
                initial = os.fstat(root)
                verify(initial, (a.dev, a.ino))
                if a.ctime_ns is not None and initial.st_ctime_ns != a.ctime_ns:
                    raise Stale()
                if initial.st_uid != os.getuid():
                    raise ValueError("folder not owned by user")
                if mount_id(root) != parent_mount:
                    result.update(state="partial", limited=True, reason="mount_boundary")
                    return result
                try:
                    visit(root, mount_id(root), 0)
                except Budget as limit:
                    omissions.add(str(limit))
                finally:
                    verify_dir(parent, a.name, root, initial)
            with allowed_folder(a.parent) as current:
                verify(os.fstat(current), (a.parent_dev, a.parent_ino))
                if mount_id(current) != parent_mount:
                    raise Stale()
    except (Stale, FileNotFoundError, NotADirectoryError):
        result.update(state="stale", reason="folder_changed", bytes=0, files=0, folders=0)
    except Budget as limit:
        # A timeout before final identity validation cannot report a partial count.
        result.update(state="error", reason=str(limit), limited=True, bytes=0, files=0, folders=0)
    except (OSError, ValueError):
        result.update(state="error", reason="folder_unavailable", bytes=0, files=0, folders=0)
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    if result["state"] == "ready" and omissions:
        result.update(state="partial", limited=True, reason=",".join(sorted(omissions)))
    return result


def bounded(low, high):
    def parse(value):
        if not value.isascii() or not value.isdecimal() or len(value) > 20:
            raise argparse.ArgumentTypeError("expected a bounded decimal integer")
        number = int(value)
        if not low <= number <= high:
            raise argparse.ArgumentTypeError(f"expected {low} through {high}")
        return number
    return parse


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--parent", required=True)
    parser.add_argument("--name", required=True)
    for key in ("parent-dev", "parent-ino", "dev", "ino"):
        parser.add_argument("--" + key, required=True, type=bounded(0, 2**64-1))
    parser.add_argument("--ctime-ns", type=bounded(0, 2**64-1))
    parser.add_argument("--max-entries", type=bounded(1, 20000), default=20000)
    parser.add_argument("--max-ms", type=bounded(1, 1200), default=1200)
    a = parser.parse_args()
    if (not a.parent.startswith("/") or a.parent.startswith("//")
            or os.path.normpath(a.parent) != a.parent
            or not a.name or "/" in a.name or a.name == ".."):
        parser.error("expected normalized absolute parent and one immediate folder name")
    print(json.dumps(measure(a), separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
