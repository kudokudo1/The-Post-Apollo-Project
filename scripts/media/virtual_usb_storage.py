"""App-private storage for one explicit Shelf copy.

Not a hardware mount, transport, CLI, or authority issuer. A trusted local gear
owner must supply a private state directory and synchronously serialize live
mount validation with writes. Persist the gear ID, never its mount generation.
"""
from contextlib import contextmanager
from dataclasses import dataclass
import os
from pathlib import Path
import re
import stat
import uuid

MAX_BYTES = 256 * 1024 * 1024
CHUNK = 256 * 1024
DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
SRC_FLAGS = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC
DRIVE_ID = re.compile(r"[0-9a-f]{32}")
STORE = "virtual-usb-drives"


@dataclass(frozen=True)
class Mount:
    drive: str
    socket: str
    generation: int


@dataclass(frozen=True)
class SelectedFile:
    folder: Path
    folder_device: int
    folder_inode: int
    name: str
    device: int
    inode: int
    size: int
    mtime_ns: int


@contextmanager
def directory(path):
    if not isinstance(path, Path) or path.anchor != "/" or ".." in path.parts:
        raise ValueError("DIRECTORY MUST BE ABSOLUTE")
    fd = os.open("/", DIR_FLAGS)
    try:
        for part in path.parts[1:]:
            child = os.open(part, DIR_FLAGS, dir_fd=fd)
            os.close(fd)
            fd = child
        yield fd
    finally:
        os.close(fd)


def private_directory(fd):
    info = os.fstat(fd)
    if info.st_uid != os.geteuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise ValueError("PRIVATE APP STATE DIRECTORY REQUIRED")


@contextmanager
def private_child(parent, name):
    try:
        os.mkdir(name, mode=0o700, dir_fd=parent)
        os.fsync(parent)
    except FileExistsError:
        pass
    fd = os.open(name, DIR_FLAGS, dir_fd=parent)
    try:
        private_directory(fd)
        yield fd
    finally:
        os.close(fd)


def node(info):
    return info.st_dev, info.st_ino


def signature(info):
    return (*node(info), info.st_size, info.st_mtime_ns, info.st_ctime_ns)


def assert_source(folder_fd, source_fd, selected, expected):
    path_info = os.stat(selected.name, dir_fd=folder_fd, follow_symlinks=False)
    if signature(os.fstat(source_fd)) != expected or signature(path_info) != expected:
        raise ValueError("SELECTED FILE CHANGED")


def write_selected(app_state, allowed_folder, selected, mount, current_mount):
    """Copy exactly one direct regular file; never replace; return name/bytes.

    app_state/allowed_folder come from the trusted calling owner, not from a
    loose gear item. current_mount(drive) must cheaply return its exact *live*
    Mount or None, and commit must be serialized with attach/detach by the
    caller. Do not bind this to the generic Tray→Optical or Shelf inbox leases.
    """
    if (not isinstance(mount, Mount) or not DRIVE_ID.fullmatch(mount.drive)
            or not mount.socket or len(mount.socket) > 128
            or type(mount.generation) is not int or mount.generation < 1):
        raise ValueError("EXACT STORAGE MOUNT REQUIRED")
    if (not isinstance(selected, SelectedFile) or selected.folder != allowed_folder
            or not selected.name or selected.name.startswith(".") or "/" in selected.name
            or len(os.fsencode(selected.name)) > 255 or any(ord(c) < 32 for c in selected.name)
            or not 0 <= selected.size <= MAX_BYTES):
        raise ValueError("SELECT ONE VISIBLE FILE UP TO 256 MIB")

    def live():
        if current_mount(mount.drive) != mount:
            raise ValueError("STORAGE MOUNT NO LONGER CURRENT")

    live()
    with directory(app_state) as state_fd, directory(allowed_folder) as source_dir:
        private_directory(state_fd)
        folder_witness = (selected.folder_device, selected.folder_inode)
        if node(os.fstat(source_dir)) != folder_witness:
            raise ValueError("SELECTED FOLDER CHANGED")
        source_fd = os.open(selected.name, SRC_FLAGS, dir_fd=source_dir)
        with os.fdopen(source_fd, "rb", buffering=0) as source:
            info = os.fstat(source.fileno())
            expected = signature(info)
            if (not stat.S_ISREG(info.st_mode) or info.st_mode & 0o111
                    or expected[:4] != (selected.device, selected.inode, selected.size, selected.mtime_ns)):
                raise ValueError("SELECTED FILE CHANGED OR NOT A NON-EXECUTABLE FILE")
            assert_source(source_dir, source_fd, selected, expected)
            with private_child(state_fd, STORE) as store, private_child(store, mount.drive) as drive:
                if os.fstat(drive).st_dev != os.fstat(state_fd).st_dev:
                    raise ValueError("STORAGE IS NOT IN APP STATE")
                space = os.fstatvfs(drive)
                if space.f_bavail * space.f_frsize < selected.size + CHUNK:
                    raise ValueError("NOT ENOUGH PRIVATE STORAGE SPACE")
                temporary = ".partial-" + uuid.uuid4().hex
                target_fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL
                                    | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600, dir_fd=drive)
                try:
                    with os.fdopen(target_fd, "wb") as target:
                        remaining = selected.size
                        while remaining:
                            live()
                            block = source.read(min(remaining, CHUNK))
                            if not block:
                                raise ValueError("SELECTED FILE CHANGED")
                            target.write(block)
                            remaining -= len(block)
                        if source.read(1):
                            raise ValueError("SELECTED FILE CHANGED")
                        target.flush()
                        os.fsync(target.fileno())
                    assert_source(source_dir, source_fd, selected, expected)
                    with directory(allowed_folder) as current:
                        if node(os.fstat(current)) != folder_witness:
                            raise ValueError("SELECTED FOLDER CHANGED")
                        assert_source(current, source_fd, selected, expected)
                    store_info = os.stat(STORE, dir_fd=state_fd, follow_symlinks=False)
                    drive_info = os.stat(mount.drive, dir_fd=store, follow_symlinks=False)
                    if node(store_info) != node(os.fstat(store)) or node(drive_info) != node(os.fstat(drive)):
                        raise ValueError("PRIVATE STORAGE DIRECTORY CHANGED")
                    live()
                    os.link(temporary, selected.name, src_dir_fd=drive, dst_dir_fd=drive, follow_symlinks=False)
                    os.fsync(drive)
                finally:
                    os.unlink(temporary, dir_fd=drive)
    return {"name": selected.name, "bytes": selected.size}
