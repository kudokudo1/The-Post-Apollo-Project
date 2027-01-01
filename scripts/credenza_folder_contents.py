#!/usr/bin/env python3
"""Bounded immediate child counts for one already-listed Credenza directory.

Never follows symlinks, opens file contents, enters descendants or crosses a
mount boundary. The observed parent and selected directory must still match
the listing receipt before and after enumeration.
"""
from contextlib import contextmanager
import json
import os
import signal
import sys

from credenza_folder_size import DIR, Budget, Stale, fd, identity, mount_id, verify, verify_dir, bounded
import argparse


@contextmanager
def observed_parent(path):
    # Read-only browsing is not Home-only mutation. Open each literal parent
    # component without following links and validate the actual listing below.
    if (path == "/" or not path.startswith("/") or path.startswith("//")
            or os.path.normpath(path) != path or len(os.fsencode(path)) > 4096):
        raise ValueError("invalid parent")
    opened = os.open("/", DIR)
    try:
        for part in path.split("/")[1:]:
            child = os.open(part, DIR, dir_fd=opened)
            os.close(opened)
            opened = child
        yield opened
    finally:
        os.close(opened)


def count(a):
    path = os.path.join(a.parent, a.name)
    result = dict(state="ready", basis="immediate", path=path, dev=str(a.dev),
                  ino=str(a.ino), entries=0, items=0, folders=0,
                  limited=False, reason="")
    omissions = set()

    def visit(opened):
        with os.scandir(opened) as names:
            for row in names:
                if result["entries"] >= a.max_entries:
                    raise Budget("entry_limit")
                result["entries"] += 1
                result["items"] += 1
                try:
                    # Links are items, never followed or counted as folders.
                    if row.is_dir(follow_symlinks=False):
                        result["folders"] += 1
                except OSError:
                    omissions.add("entry_type_unavailable")

    def timeout(_signal, _frame):
        raise Budget("time_limit")

    signal.signal(signal.SIGALRM, timeout)
    try:
        signal.setitimer(signal.ITIMER_REAL, a.max_ms / 1000)
        with observed_parent(a.parent) as parent:
            verify(os.fstat(parent), (a.parent_dev, a.parent_ino))
            parent_mount = mount_id(parent)
            with fd(a.name, DIR, parent) as root:
                initial = os.fstat(root)
                verify(initial, (a.dev, a.ino))
                if initial.st_ctime_ns != a.ctime_ns:
                    raise Stale()
                if mount_id(root) != parent_mount:
                    result.update(state="error", reason="mount_boundary")
                    return result
                try:
                    visit(root)
                except Budget as limit:
                    omissions.add(str(limit))
                finally:
                    verify_dir(parent, a.name, root, initial)
            with observed_parent(a.parent) as current:
                verify(os.fstat(current), (a.parent_dev, a.parent_ino))
                if mount_id(current) != parent_mount:
                    raise Stale()
    except (Stale, FileNotFoundError, NotADirectoryError):
        result.update(state="stale", reason="folder_changed", items=0, folders=0)
    except Budget as limit:
        result.update(state="error", reason=str(limit), limited=True, items=0, folders=0)
    except (OSError, ValueError):
        result.update(state="error", reason="folder_unavailable", items=0, folders=0)
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    if result["state"] == "ready" and omissions:
        result.update(state="partial", reason=",".join(sorted(omissions)), limited=True)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--parent", required=True)
    parser.add_argument("--name", required=True)
    for key in ("parent-dev", "parent-ino", "dev", "ino", "ctime-ns"):
        parser.add_argument("--" + key, type=bounded(0, 2**64-1), required=True)
    parser.add_argument("--max-entries", type=bounded(1, 20000), required=True)
    parser.add_argument("--max-ms", type=bounded(1, 1200), required=True)
    a = parser.parse_args()
    if not a.name or a.name in (".", "..") or "/" in a.name or any(ord(c)<32 for c in a.name):
        parser.error("expected one immediate directory name")
    print(json.dumps(count(a), separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
