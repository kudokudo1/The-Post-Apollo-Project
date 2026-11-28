"""Private local resource-state directory provisioning; no startup IO."""
import os
from pathlib import Path
import pwd
import stat


def private_state_directory(name):
    if name not in ("post-apollo-kill-priority", "post-apollo-kill-affinity",
                    "post-apollo-kill-io-priority", "post-apollo-kill-group-quota",
                    "post-apollo-kill-existing-group"):
        raise ValueError("unknown resource state directory")
    uid = os.geteuid()
    if uid == 0 or uid != os.getuid():
        raise ValueError("unprivileged journal caller required")
    root = Path(os.environ.get("XDG_STATE_HOME") or
                (Path(pwd.getpwuid(uid).pw_dir) / ".local/state"))
    if not root.is_absolute() or ".." in root.parts or root == Path("/"):
        raise ValueError("invalid local state path")
    path = root / name
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
    fd = os.open("/", flags)
    try:
        for part in path.parts[1:]:
            parent = os.fstat(fd)
            if (parent.st_uid not in (0, uid)
                    or (parent.st_mode & 0o022 and not
                        (parent.st_uid == 0 and parent.st_mode & stat.S_ISVTX))):
                raise ValueError("unsafe state ancestor")
            try:
                child = os.open(part, flags, dir_fd=fd)
            except FileNotFoundError:
                if parent.st_uid != uid or parent.st_mode & 0o022:
                    raise ValueError("state parent not owned")
                try:
                    os.mkdir(part, 0o700, dir_fd=fd)
                except FileExistsError:
                    pass
                os.fsync(fd)
                child = os.open(part, flags, dir_fd=fd)
            os.close(fd)
            fd = child
        info = os.fstat(fd)
        if info.st_uid != uid or stat.S_IMODE(info.st_mode) != 0o700:
            raise ValueError("private owned journal required")
    finally:
        os.close(fd)
    return path

