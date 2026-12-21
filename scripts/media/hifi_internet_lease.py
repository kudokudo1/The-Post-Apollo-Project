#!/usr/bin/env python3
"""Session-lived permission for Hi-Fi-owned networking, never a host network setting."""
from contextlib import contextmanager
import fcntl
import os
from pathlib import Path
import re
import socket
import stat
import threading
import sys
from uuid import uuid4

from hifi_owner_identity import birth_ticks


def _open(runtime, create=False):
    root = Path(runtime)
    info = root.lstat()
    if (not root.is_absolute() or root.resolve(strict=True) != root or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise ValueError("unverified private Hi-Fi runtime")
    fd = os.open(root/"post-apollo-hifi-internet", os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK
                 | (os.O_RDWR | os.O_CREAT if create else os.O_RDONLY), 0o600)
    info = os.fstat(fd)
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o600:
        os.close(fd)
        raise ValueError("unverified Hi-Fi permission")
    return fd


def current(runtime=None):
    """Return one exact live grant, or None even if a stale marker remains."""
    try:
        fd = _open(runtime or os.environ["XDG_RUNTIME_DIR"])
        try:
            try:
                fcntl.flock(fd, fcntl.LOCK_SH | fcntl.LOCK_NB)
                return None
            except BlockingIOError:
                raw = os.read(fd, 120).decode("ascii")
            m = re.fullmatch(r"([1-9][0-9]*):([1-9][0-9]*):[a-f0-9]{32}",raw)
            if m and birth_ticks(int(m[1])) == int(m[2]):
                return raw
        finally:
            os.close(fd)
    except (OSError, ValueError, RuntimeError, OverflowError, KeyError):
        pass
    return None


@contextmanager
def interrupt_on_revoke(response, permission, grant):
    """Cancel a verified owned response read, preserving caller cleanup."""
    endpoint = None
    if permission is not None:
        try:
            endpoint = socket.fromfd(response.fileno(), socket.AF_INET, socket.SOCK_STREAM)
        except (AttributeError, OSError, ValueError):
            pass
    if endpoint is None:
        yield
        return
    done = threading.Event()
    def monitor():
        while not done.wait(.1):
            if permission() != grant:
                try:
                    endpoint.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
                return
    thread = threading.Thread(target=monitor, daemon=True)
    thread.start()
    try:
        yield
    finally:
        done.set()
        thread.join()
        endpoint.close()


def hold(runtime):
    fd = _open(runtime, True)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        os.ftruncate(fd, 0)
        os.write(fd, f"{os.getpid()}:{birth_ticks(os.getpid())}:{uuid4().hex}".encode("ascii"))
        print("HIFI INTERNET READY", flush=True)
        # Closing the owning deck process pipe releases the lease. Process
        # termination also releases the lock even if the marker wasn't wiped.
        sys.stdin.buffer.read(1)
        os.ftruncate(fd, 0)
    finally:
        os.close(fd)


if __name__ == "__main__":
    try:
        if sys.argv[1:] != ["hold"]:
            raise ValueError("explicit Hi-Fi grant required")
        hold(os.environ["XDG_RUNTIME_DIR"])
    except (OSError, ValueError, RuntimeError, KeyError):
        raise SystemExit(65)
