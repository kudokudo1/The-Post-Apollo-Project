#!/usr/bin/env python3
"""Receive one explicit Shelf MP4 into a private, session-owned Optical inbox."""
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import select
import signal
import stat
import sys
import tempfile
import time

from hifi_choose_video import exact

MAX_BYTES = 256 * 1024 * 1024
CHUNK = 256 * 1024
TOKEN = re.compile(r"[1-9][0-9]{0,14}")
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
FILE_FLAGS = os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC | os.O_NONBLOCK


def report(state, **fields):
    print(json.dumps({"state": state, **fields}, ensure_ascii=True), flush=True)


def signature(info):
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns, info.st_ctime_ns


@contextmanager
def open_directory(path):
    if not path.is_absolute() or ".." in path.parts:
        raise ValueError("NON-CANONICAL DIRECTORY")
    fd = os.open("/", DIR_FLAGS)
    try:
        for part in path.parts[1:]:
            child = os.open(part, DIR_FLAGS, dir_fd=fd)
            os.close(fd)
            fd = child
        yield fd
    finally:
        os.close(fd)


def source_observed(fd, folder_fd, filename, witness):
    if (signature(os.fstat(fd)) != witness
            or signature(os.stat(filename, dir_fd=folder_fd, follow_symlinks=False)) != witness):
        raise ValueError("SOURCE CHANGED")


def read_command(timeout):
    if not select.select([sys.stdin], [], [], timeout)[0]:
        return None
    line = sys.stdin.buffer.readline(128)
    if not line:
        raise KeyboardInterrupt
    if not line.endswith(b"\n"):
        raise ValueError("INVALID USB TRANSFER CONTROL")
    value = line.decode("ascii").strip()
    if value == "cancel":
        raise KeyboardInterrupt
    return value


def await_command(token, phase, timeout):
    deadline = time.monotonic() + timeout if timeout is not None else None
    while deadline is None or time.monotonic() < deadline:
        action = read_command(.30)
        if action is not None:
            if action != f"{phase} {token}":
                raise ValueError("USB RECEIVER INTENT CHANGED")
            return
    raise ValueError("USB TRANSFER AUTHORIZATION EXPIRED")


def transfer(path, folder, expected_size, expected_mtime, device, inode, token):
    home = Path.home()
    if (folder not in (home, home / "Music", home / "Videos") or path.parent != folder
            or path.suffix.lower() != ".mp4" or any(ord(c) < 32 for c in str(path))
            or len(os.fsencode(path)) > 4096 or not TOKEN.fullmatch(token)
            or not 12 <= expected_size <= MAX_BYTES):
        raise ValueError("CHOOSE ONE CREDENZA MP4 UP TO 256 MIB")
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    with open_directory(runtime) as runtime_fd, open_directory(folder) as folder_fd:
        runtime_info = os.fstat(runtime_fd)
        if runtime_info.st_uid != os.getuid() or stat.S_IMODE(runtime_info.st_mode) != 0o700:
            raise ValueError("PRIVATE RECEIVER RUNTIME REQUIRED")
        if os.fstatvfs(runtime_fd).f_bavail * os.fstatvfs(runtime_fd).f_frsize < expected_size + 1024 * 1024:
            raise ValueError("NOT ENOUGH PRIVATE RECEIVER SPACE")
        fd = os.open(path.name, FILE_FLAGS, dir_fd=folder_fd)
        with os.fdopen(fd, "rb", buffering=0) as source:
            info = os.fstat(source.fileno())
            witness = signature(info)
            if (not stat.S_ISREG(info.st_mode) or info.st_mode & 0o111 or info.st_size != expected_size
                    or info.st_mtime_ns != expected_mtime or info.st_dev != device or info.st_ino != inode):
                raise ValueError("SELECTED MP4 CHANGED")
            head = source.read(12)
            if len(head) != 12 or head[4:8] != b"ftyp":
                raise ValueError("FILE IS NOT AN MP4 CONTAINER")
            source.seek(0)
            source_observed(source.fileno(), folder_fd, path.name, witness)
            with tempfile.TemporaryDirectory(prefix="post-apollo-optical-usb-", dir=runtime) as private:
                report("receiving", token=token, bytes=expected_size)
                remaining = expected_size
                digest = hashlib.sha256()
                partial = Path(private) / "receiver.partial"
                with partial.open("xb") as target:
                    os.fchmod(target.fileno(), 0o600)
                    while remaining:
                        if read_command(0) is not None:
                            raise ValueError("PREMATURE USB COMMIT")
                        data = source.read(min(remaining, CHUNK))
                        if not data:
                            raise ValueError("SOURCE WAS TRUNCATED")
                        target.write(data)
                        digest.update(data)
                        remaining -= len(data)
                    if source.read(1):
                        raise ValueError("SOURCE GREW")
                    target.flush()
                    os.fsync(target.fileno())
                source_observed(source.fileno(), folder_fd, path.name, witness)
                report("staged", token=token, bytes=expected_size)
                await_command(token, "commit", 5)
                source_observed(source.fileno(), folder_fd, path.name, witness)
                with open_directory(folder) as current_folder:
                    source_observed(source.fileno(), current_folder, path.name, witness)
                received = Path(private) / "received.mp4"
                # Private fresh directory; hard link publishes atomically and
                # fails rather than substituting any existing destination.
                partial.chmod(0o400)
                os.link(partial, received, follow_symlinks=False)
                partial.unlink()
                value = exact(str(received))
                if value["fileSizeBytes"] != expected_size:
                    raise ValueError("PRIVATE RECEIPT SIZE MISMATCH")
                report("received", token=token, receipt=value, sourceName=path.name, sha256=digest.hexdigest())
                # Keep exactly this receipt alive for explicit verification.
                # EOF/cancel/exit drops this directory; no persistent file.
                await_command(token, "clear", None)
            report("cleared", token=token)


def main(args):
    if len(args) != 7 or not all(re.fullmatch(r"[0-9]{1,20}", arg) for arg in (*args[2:3], *args[4:6])):
        raise ValueError("USB RECEIVER REQUIRES ONE SELECTED FILE")
    stamp = re.fullmatch(r"(-?)([0-9]{1,12})[.]([0-9]{9})0*", args[3])
    if not stamp:
        raise ValueError("SELECTED MP4 TIMESTAMP UNVERIFIED")
    nanos = (int(stamp[2]) * 1_000_000_000 + int(stamp[3])) * (-1 if stamp[1] else 1)
    transfer(Path(args[0]), Path(args[1]), int(args[2]), nanos, int(args[4]), int(args[5]), args[6])


if __name__ == "__main__":
    def terminate(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, terminate)
    try:
        main(sys.argv[1:])
    except KeyboardInterrupt:
        pass
    except (OSError, ValueError, KeyError, RuntimeError) as exc:
        # Avoid propagating local paths from operating-system exceptions.
        report("failed", reason=str(exc) if isinstance(exc, ValueError) else "USB RECEIVER UNAVAILABLE")
        sys.exit(1)
