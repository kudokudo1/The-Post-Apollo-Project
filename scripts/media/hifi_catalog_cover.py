"""One optional cover for the explicitly selected exact item in a verified MPD folder."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import stat
import sys

from local_embedded_cover import cover_from_fd

DEMUXERS = {".mp3": "mp3", ".flac": "flac", ".wav": "wav", ".ogg": "ogg", ".oga": "ogg",
            ".opus": "ogg"}


def inspection(folder, ref):
    root = Path(folder)
    parts = ref.split("/")
    if (not root.is_absolute() or root in (Path("/"), Path.home())
            or root.resolve(strict=True) != root or not root.is_dir()
            or len(os.fsencode(ref)) > 4096 or any(not part or part in (".", "..") for part in parts)
            or any(ord(ch) < 32 for ch in ref)):
        return ""
    path = root.joinpath(*parts)
    if path.resolve(strict=True) != path or path.suffix.lower() not in DEMUXERS:
        return ""
    with ExitStack() as stack:
        flags = os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW
        directory = os.open("/", flags | os.O_DIRECTORY)
        stack.callback(os.close, directory)
        for part in path.parts[1:-1]:
            directory = os.open(part, flags | os.O_DIRECTORY, dir_fd=directory)
            stack.callback(os.close, directory)
        fd = os.open(path.name, flags | os.O_NONBLOCK, dir_fd=directory)
        stack.callback(os.close, fd)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size < 16 or info.st_mode & 0o111:
            return ""
        cover = cover_from_fd(fd, ["-f", DEMUXERS[path.suffix.lower()]])
        live = os.stat(path.name, dir_fd=directory, follow_symlinks=False)
        if (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns) != (
                live.st_dev, live.st_ino, live.st_size, live.st_mtime_ns, live.st_ctime_ns):
            return ""
        return cover or ""


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(64)
    try:
        print(json.dumps({"coverPng": inspection(*sys.argv[1:])}))
    except (OSError, ValueError):
        print('{"coverPng":""}')
