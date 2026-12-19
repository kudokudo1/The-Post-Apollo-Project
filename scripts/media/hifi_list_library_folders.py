#!/usr/bin/env python3
"""List visible immediate directories below the explicitly selected Hi-Fi root."""
import json
import os
from pathlib import Path
import sys

from owned_library_catalog import approved_folder
from headless_mpd import MediaBackendError

_LIMIT = 4096


def folders(root_value, path_value, page_value):
    page = int(page_value)
    if not 0 <= page <= _LIMIT // 80:
        raise ValueError("Bad page")
    root = approved_folder(root_value)
    current = approved_folder(path_value)
    if not current.is_relative_to(root):
        raise ValueError("Outside the selected library")
    result = []
    limited = False
    with os.scandir(current) as entries:
        for i, entry in enumerate(entries):
            if i >= _LIMIT:
                limited = True
                break
            if entry.name.startswith(".") or any(ord(c) < 32 for c in entry.name):
                continue
            try:
                entry.path.encode("utf-8")
            except UnicodeError:
                continue
            if len(entry.path) <= 4096 and entry.is_dir(follow_symlinks=False):
                result.append(entry.name)
    result.sort(key=lambda name: (name.casefold(), name))
    start = page * 80
    return result[start:start + 80], len(result) > start + 80, limited


def main():
    try:
        rows, more, limited = folders(*sys.argv[1:])
        payload = {"rows": rows, "more": more, "limited": limited}
    except (OSError, ValueError, RuntimeError, TypeError, MediaBackendError):
        payload = {"error": True}
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
