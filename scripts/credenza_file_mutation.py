"""Credenza-only mkdir and no-clobber same-directory rename."""
import argparse
import contextlib
import ctypes
import errno
import json
import os
import stat
import sys


def name(value):
    if not value or value in (".", "..") or "/" in value or "\0" in value:
        raise ValueError("Enter one file or folder name.")
    return value


def identity(st):
    return [str(st.st_dev), str(st.st_ino)]


@contextlib.contextmanager
def folder(path):
    home = os.path.realpath(os.path.expanduser("~"))
    if path != os.path.normpath(path) or not os.path.isabs(path):
        raise ValueError("Folder is not available.")
    if os.path.commonpath((home, path)) != home:
        raise ValueError("Changes are available only inside Home.")
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
    fd = os.open(home, flags)
    try:
        if path != home:
            for part in os.path.relpath(path, home).split(os.sep):
                child = os.open(part, flags, dir_fd=fd)
                os.close(fd)
                fd = child
        if os.fstat(fd).st_uid != os.getuid():
            raise ValueError("You do not own this folder.")
        yield fd
    finally:
        os.close(fd)


def source_identity(fd, old):
    st = os.stat(name(old), dir_fd=fd, follow_symlinks=False)
    if st.st_uid != os.getuid() or not (stat.S_ISREG(st.st_mode) or stat.S_ISDIR(st.st_mode)):
        raise ValueError("Only your regular files and folders can be renamed.")
    return identity(st) + [str(st.st_ctime_ns)]


def rename_no_replace(fd, old, new):
    libc = ctypes.CDLL(None, use_errno=True)
    renameat2 = getattr(libc, "renameat2", None)
    if renameat2 is None:
        raise OSError(errno.ENOSYS, "Safe rename unavailable")
    renameat2.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_uint]
    renameat2.restype = ctypes.c_int
    if renameat2(fd, os.fsencode(old), fd, os.fsencode(new), 1) != 0:  # RENAME_NOREPLACE
        failure = ctypes.get_errno()
        raise OSError(failure, os.strerror(failure))


def run(action, path, old="", new="", receipt=None):
    with folder(path) as fd:
        now = {"folder": identity(os.fstat(fd)),
               "source": source_identity(fd, old) if old else None}
        if action == "prepare":
            return now
        if (action == "rename") != bool(old) or now != receipt:
            raise ValueError("Folder or selection changed. Start again.")
        name(new)
        if action == "mkdir":
            os.mkdir(new, mode=0o777, dir_fd=fd)
        elif action == "rename":
            if new == old:
                raise ValueError("Choose a different name.")
            rename_no_replace(fd, old, new)
        else:
            raise ValueError("Unsupported action.")
        return True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("prepare", "mkdir", "rename"))
    parser.add_argument("--folder", required=True)
    parser.add_argument("--old", default="")
    parser.add_argument("--new", default="")
    parser.add_argument("--receipt", default="null")
    args = parser.parse_args()
    try:
        result = run(args.action, args.folder, args.old, args.new, json.loads(args.receipt))
        print(json.dumps({"ok": True, "result": result}))
    except (ValueError, OSError) as failure:
        messages = {errno.EEXIST: "That name already exists.",
                    errno.ENOENT: "Folder or selection is no longer available.",
                    errno.ENOSYS: "Safe rename is unavailable here.",
                    errno.EOPNOTSUPP: "Safe rename is unavailable here.",
                    errno.EINVAL: "This filesystem refused the change.",
                    errno.ENOTDIR: "Folder is unavailable or is a link.",
                    errno.ELOOP: "Links are not editable here.",
                    errno.EACCES: "This folder is not writable.",
                    errno.EROFS: "This folder is read-only."}
        message = str(failure) if isinstance(failure, ValueError) else messages.get(
            failure.errno, "The filesystem refused this change.")
        print(json.dumps({"ok": False, "message": message}))


if __name__ == "__main__":
    sys.exit(main())
