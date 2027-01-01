#!/usr/bin/env python3
"""List an explicitly selected Credenza Media directory, never its descendants."""
from contextlib import ExitStack
import os
from pathlib import Path
import stat
import sys

from credenza_media_source import clean, open_absolute


def inside(target, root):
    return target == root or root in target.parents


def browse(path, home, cassette_root=None, *, measurement_witness=False):
    target, home = clean(path), clean(home)
    roots = [home / "Music", home / "Videos"]
    if cassette_root:
        roots.append(clean(cassette_root))
    if target != home and not any(inside(target, root) for root in roots):
        raise ValueError("outside Credenza Media folders")
    with ExitStack() as stack:
        fd = open_absolute(stack, target, directory=True)
        parent = os.fstat(fd)
        # Private FileService browse protocol: the first record identifies the
        # pinned directory. Other rows use its existing eight-field format.
        def stamp(ns):
            sign = "-" if ns < 0 else ""
            seconds, fraction = divmod(abs(ns), 1_000_000_000)
            return f"{sign}{seconds}.{fraction:09}"
        witness = ("P", "", str(target), "", "", "", str(parent.st_dev), str(parent.st_ino))
        rows = [witness + (stamp(parent.st_ctime_ns),) if measurement_witness else witness]
        with os.scandir(fd) as entries:
            for entry in entries:
                try:
                    info = entry.stat(follow_symlinks=False)
                except FileNotFoundError:
                    continue
                kind = stat.filemode(info.st_mode)[0]
                row = ("f" if kind == "-" else kind, entry.name, str(target / entry.name),
                       str(info.st_size), stat.filemode(info.st_mode), stamp(info.st_mtime_ns),
                       str(info.st_dev), str(info.st_ino))
                rows.append(row + (stamp(info.st_ctime_ns),) if measurement_witness else row)
        current = os.fstat(open_absolute(stack, target, directory=True))
        if (current.st_dev, current.st_ino) != (parent.st_dev, parent.st_ino):
            raise ValueError("selected media directory moved while listing")
        return rows


def main(args):
    try:
        measurement_witness = bool(args and args[0] == "--measurement-witness")
        args = args[1:] if measurement_witness else args
        if len(args) not in (1, 2):
            raise ValueError("invalid Credenza browse request")
        for item in browse(args[0], Path.home(), args[1] if len(args) == 2 else None,
                           measurement_witness=measurement_witness):
            sys.stdout.buffer.write(b"\0".join(os.fsencode(field) for field in item) + b"\0")
        return 0
    except (OSError, ValueError):
        print("LOCATION COULD NOT BE READ", file=sys.stderr)
        return 65


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
