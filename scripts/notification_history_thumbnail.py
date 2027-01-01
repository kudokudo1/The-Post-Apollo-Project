"""Import only a bounded PNG written by the rendered notification thumbnail."""
import base64
import os
from pathlib import Path
import re
import stat
import struct
import sys


def read_thumbnail(token):
    if not re.fullmatch(r"apollo-[0-9]{10,15}-[0-9]{1,12}-[a-f0-9]{8}", token):
        raise ValueError("invalid thumbnail name")
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    info = runtime.lstat()
    if (not runtime.is_absolute() or runtime.resolve() != runtime or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise ValueError("private runtime directory required")
    path = runtime / ("post-apollo-notification-" + token + ".png")
    fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        opened = os.fstat(fd)
        if not stat.S_ISREG(opened.st_mode) or opened.st_uid != os.getuid() or opened.st_nlink != 1:
            raise ValueError("invalid temporary image")
        try:
            data = os.read(fd, 10241)
            if (not 33 <= len(data) <= 10240 or data[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
                    or struct.unpack(">II", data[16:24]) not in ((40, 40),(64, 36))):
                raise ValueError("unsupported thumbnail")
            return base64.b64encode(data).decode("ascii")
        finally:
            current = path.lstat()
            if (current.st_dev, current.st_ino) == (opened.st_dev, opened.st_ino):
                path.unlink()
    finally:
        os.close(fd)


if __name__ == "__main__":
    try:
        if len(sys.argv) != 2:
            raise ValueError("expected one notification thumbnail token")
        print(read_thumbnail(sys.argv[1]))
    except (OSError, ValueError, KeyError):
        sys.exit(1)
