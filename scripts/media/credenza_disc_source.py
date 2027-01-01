#!/usr/bin/env python3
"""Issue a passive Credenza object for one explicitly selected local file.

There is intentionally no decoder, file-content access, player or device
requirement. Any later host must independently verify its own media contract.
"""
from contextlib import ExitStack
from decimal import Decimal, InvalidOperation
import json
import os
import stat
import sys

from credenza_media_source import clean, fingerprint, open_absolute


def timestamp_ns(raw):
    epoch = Decimal(raw) * 1_000_000_000
    if not epoch.is_finite() or abs(epoch) >= 2**63 or epoch != epoch.to_integral_value():
        raise ValueError("invalid listing timestamp")
    return int(epoch)


def inspect_file(path, folder, expected):
    target, origin = clean(path), clean(folder)
    if target.parent != origin:
        raise ValueError("file must be a direct child of the selected folder")

    def open_child(stack, parent):
        # O_PATH identifies the inode without opening its data/device.
        # NOFOLLOW yields a symlink inode, which the regular-file check rejects.
        fd = os.open(target.name, os.O_PATH | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=parent)
        stack.callback(os.close, fd)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or not os.access(f"/proc/self/fd/{fd}", os.R_OK, effective_ids=True):
            raise ValueError("not a readable ordinary local file")
        return fd, info

    with ExitStack() as stack:
        original_dir = open_absolute(stack, origin, directory=True)
        original_dir_info = os.fstat(original_dir)
        fd, info = open_child(stack, original_dir)
        exact = fingerprint(info)
        row = (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns)
        if (expected != exact if isinstance(expected, str) else expected != row):
            raise ValueError("original file identity changed")

        # Rewalk the current path without following symlinks. A rename,
        # replacement, or change to the original while issuing cannot be
        # disguised by retaining the old descriptor.
        current_dir = open_absolute(stack, origin, directory=True)
        current_dir_info = os.fstat(current_dir)
        if ((current_dir_info.st_dev, current_dir_info.st_ino)
                != (original_dir_info.st_dev, original_dir_info.st_ino)):
            raise ValueError("original folder identity changed")
        _, current = open_child(stack, current_dir)
        if fingerprint(current) != exact or fingerprint(os.fstat(fd)) != exact:
            raise ValueError("original file identity changed")

        return {
            "kind": "shelf-file",
            "name": target.name,
            "path": str(target),
            "uri": target.as_uri(),
            "folder": str(origin),
            "identity": exact,
            "bytes": info.st_size,
            "extension": target.suffix[1:],
        }


def main(argv):
    try:
        if len(argv) == 7 and argv[0] == "disc":
            _, path, folder, dev, ino, size, modified = argv
            result = inspect_file(path, folder, (int(dev), int(ino), int(size), timestamp_ns(modified)))
        elif len(argv) == 4 and argv[0] == "disc-recheck":
            result = inspect_file(*argv[1:])
        else:
            raise ValueError("invalid request")
        print(json.dumps(result, ensure_ascii=True))
        return 0
    except (OSError, ValueError, InvalidOperation, OverflowError, UnicodeError):
        return 65


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
