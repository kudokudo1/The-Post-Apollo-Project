"""R19 fixed restricted filesystem for the original hosted payload.

Fresh Ubuntu 24.04 x86-64 host only. No package installation, downloads,
generic bind list, arbitrary executable or production use. Copy the fixed
public system runtime into a new root; never expose host /etc, /home, /var,
/usr/local, /run sockets or cgroup control files to the payload.
"""
import ctypes
import os
from pathlib import Path
import re
import stat

from first_light_hosted_r15 import require, _identity, HEADLESS_DEVICES

ROOT_VIEW = Path("/run/forest-first-light/payload-root")
PYTHON_TREE = Path("/usr/lib/python3.12")
LIBRARY_TREE = Path("/usr/lib/x86_64-linux-gnu")
# Fixed CPU/Python dependency candidates. Missing or incompatible libraries
# fail the hosted preflight; no fallback to mounting the host /usr.
LIBRARIES = (
    "ld-linux-x86-64.so.2", "libc.so.6", "libm.so.6", "libpthread.so.0",
    "libdl.so.2", "librt.so.1", "libutil.so.1", "libresolv.so.2",
    "libgcc_s.so.1", "libstdc++.so.6", "libgomp.so.1", "libnuma.so.1",
    "libssl.so.3", "libcrypto.so.3", "libsqlite3.so.0", "libz.so.1",
    "libbz2.so.1.0", "liblzma.so.5", "libffi.so.8", "libexpat.so.1",
    "libreadline.so.8", "libncursesw.so.6", "libtinfo.so.6",
    "libuuid.so.1", "libcrypt.so.1", "libgdbm.so.6", "libgdbm_compat.so.4",
    # Ubuntu 24.04 Python 3.12 bundles mpdecimal in its _decimal extension.
    # The real-image fixture checks its ELF dependency table; do not require
    # a nonexistent external libmpdec.so.3 or install a substitute.
    "libzstd.so.1", "libpython3.12.so.1.0",
)
VIEWS = ("runtime", "models", "source", "scratch")
MAX_FILE = 64 * 1024 * 1024
MAX_TOTAL = 256 * 1024 * 1024
MAX_FILES = 6000
CLONE_NEWNS = 0x00020000
MS_RDONLY, MS_NOSUID, MS_NODEV, MS_NOEXEC = 1, 2, 4, 8
MS_REMOUNT, MS_BIND, MS_REC, MS_PRIVATE = 32, 4096, 16384, 1 << 18


def _public_file(path, allowed_root, budget):
    # The root-owned hosted OS is a separate trust input. Resolve only
    # under the fixed library/stdlib directory, then open the regular file.
    resolved = path.resolve(strict=True)
    require(resolved.is_relative_to(allowed_root)
            and resolved != allowed_root, "R19_LIBRARY_ESCAPE")
    for parent in (resolved.parent, *resolved.parent.parents):
        info = parent.stat()
        require(info.st_uid == 0 and not info.st_mode & 0o022,
                "R19_SYSTEM_DIRECTORY")
    fd = os.open(resolved, os.O_RDONLY | os.O_NOFOLLOW |
                 os.O_CLOEXEC | os.O_NONBLOCK)
    try:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and info.st_uid == 0
                and not info.st_mode & 0o022 and 0 <= info.st_size <= MAX_FILE
                and budget[0] + info.st_size <= MAX_TOTAL
                and budget[1] < MAX_FILES, "R19_SYSTEM_FILE")
        budget[0] += info.st_size
        budget[1] += 1
        data = bytearray()
        while len(data) <= info.st_size:
            chunk = os.read(fd, min(65536, info.st_size + 1 - len(data)))
            if not chunk:
                break
            data.extend(chunk)
        require(len(data) == info.st_size
                and os.fstat(fd).st_mtime_ns == info.st_mtime_ns,
                "R19_SYSTEM_FILE_CHANGED")
        return data
    finally:
        os.close(fd)


def _put(root, name, data, *, executable=False):
    # Only the fixed ELF interpreter needs an execute bit in this root.
    # Shared objects and Python source remain nonwritable/nonexecutable.
    require(type(executable) is bool and (not executable or name ==
            "usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2"),
            "R19_ROOT_EXECUTABLE")
    mode = 0o555 if executable else 0o444
    target = root / name
    require(target.is_relative_to(root) and not target.exists(),
            "R19_ROOT_DUPLICATE")
    target.parent.mkdir(mode=0o755, parents=True, exist_ok=True)
    fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL |
                 os.O_NOFOLLOW | os.O_CLOEXEC, mode)
    try:
        with os.fdopen(fd, "wb", closefd=False) as out:
            out.write(data)
        os.fchmod(fd, mode)
    finally:
        os.close(fd)


def _stdlib_entries(tree):
    # No third-party site packages, local customizations, bytecode, tests,
    # or symlinked directory traversal. Only standard interpreter code and
    # its compiled extensions. Python is already running before chroot.
    for directory, dirs, files in os.walk(tree, followlinks=False):
        base = Path(directory)
        dirs[:] = sorted(d for d in dirs if d not in (
            "site-packages", "dist-packages", "__pycache__", "test", "tests")
            and not (base / d).is_symlink())
        for name in sorted(files):
            path = base / name
            if name == "sitecustomize.py" or path.is_symlink():
                continue
            if name.endswith((".py", ".so")):
                yield path


def prepare_payload_root(base):
    """Create only the fresh original coordinator-owned root, never adopt one."""
    require(os.geteuid() == 0 and isinstance(base, Path), "R19_ROOT_OWNER")
    info = base.stat()
    require(info.st_uid == 0 and stat.S_IMODE(info.st_mode) == 0o700
            and not base.is_symlink(), "R19_ROOT_OWNER")
    root = base / "payload-root"
    root.mkdir(mode=0o700)
    budget = [0, 0]
    for name in LIBRARIES:
        path = LIBRARY_TREE / name
        _put(root, "usr/lib/x86_64-linux-gnu/" + name,
             _public_file(path, LIBRARY_TREE, budget),
             executable=name == "ld-linux-x86-64.so.2")
    for path in _stdlib_entries(PYTHON_TREE):
        _put(root, str(path.relative_to("/")),
             _public_file(path, PYTHON_TREE, budget))
    # Recreate only the standard loader aliases; never copy host /etc.
    (root / "lib").symlink_to("usr/lib")
    (root / "usr/lib64").mkdir(mode=0o755)
    (root / "usr/lib64/ld-linux-x86-64.so.2").symlink_to(
        "../lib/x86_64-linux-gnu/ld-linux-x86-64.so.2")
    (root / "lib64").symlink_to("usr/lib64")
    for name in ("proc", "dev", "etc", "tmp", "sys", "run/forest-first-light",
                 "var", "home", "usr/bin", *("run/forest-first-light/" + v for v in VIEWS)):
        (root / name).mkdir(mode=0o755, parents=True, exist_ok=True)
    for device in HEADLESS_DEVICES:
        _put(root, device.lstrip("/"), b"")
    # No copied host users, resolver configuration, secrets or environment.
    _put(root, "etc/passwd", b"root:x:0:0:root:/:/usr/sbin/nologin\n")
    _put(root, "etc/group", b"root:x:0:\n")
    _put(root, "etc/nsswitch.conf", b"passwd: files\ngroup: files\nhosts: files\n")
    _put(root, "etc/hosts", b"127.0.0.1 localhost\n")
    for directory, dirs, files in os.walk(root, topdown=False, followlinks=False):
        os.chmod(directory, 0o555)
    return root


def _mount(source, target, kind, flags, data=None):
    libc = ctypes.CDLL(None, use_errno=True)
    fn = libc.mount
    fn.argtypes = (ctypes.c_char_p, ctypes.c_char_p, ctypes.c_char_p,
                   ctypes.c_ulong, ctypes.c_char_p)
    fn.restype = ctypes.c_int
    encode = lambda value: None if value is None else os.fsencode(value)
    require(fn(encode(source), encode(target), encode(kind), flags,
               encode(data)) == 0, "R19_MOUNT_FAILED")


def _bind(source, target, *, readonly, nodev=True, noexec=False):
    _mount(source, target, None, MS_BIND)
    flags = MS_BIND | MS_REMOUNT | MS_NOSUID
    if readonly:
        flags |= MS_RDONLY
    if nodev:
        flags |= MS_NODEV
    if noexec:
        flags |= MS_NOEXEC
    _mount(None, target, None, flags)


def _seal_root_mount():
    # The original systemd bind is already readonly. Set the exact
    # additional flags explicitly, rather than assume inherited /run
    # flags. ELF interpreter and libraries must permit execution/mmap.
    require(os.statvfs(ROOT_VIEW).f_flag & os.ST_RDONLY, "R19_ROOT_READONLY")
    _mount(None, ROOT_VIEW, None,
           MS_BIND | MS_REMOUNT | MS_RDONLY | MS_NOSUID | MS_NODEV)
    flags = os.statvfs(ROOT_VIEW).f_flag
    expected = os.ST_RDONLY | os.ST_NOSUID | os.ST_NODEV
    require(flags & expected == expected and not flags & os.ST_NOEXEC,
            "R19_ROOT_FLAGS")


def enter_payload_root(*, supervisor_pid, expected_root):
    """Original root child only, after placement and before dropping creds.

    Separate private mount namespace, exact nonrecursive source binds, no
    controller access. Proc process visibility restricted to the dedicated
    UID after credential drop; global kernel metrics remain read-only for
    CPU runtime feasibility. The actual mount layout must be independently
    read back by Spirit. No fallback on failure.
    """
    require(os.getresuid() == (0, 0, 0)
            and os.getppid() == supervisor_pid and os.getpid() != supervisor_pid
            and type(expected_root) is tuple, "R19_ORIGINAL_ROOT")
    fd = os.open(ROOT_VIEW, os.O_PATH | os.O_DIRECTORY |
                 os.O_NOFOLLOW | os.O_CLOEXEC)
    try:
        require(_identity(fd) == expected_root, "R19_ORIGINAL_ROOT")
    finally:
        os.close(fd)
    libc = ctypes.CDLL(None, use_errno=True)
    require(libc.unshare(CLONE_NEWNS) == 0, "R19_MOUNT_NAMESPACE")
    _mount(None, "/", None, MS_REC | MS_PRIVATE)
    _seal_root_mount()
    for view in VIEWS:
        source = Path("/run/forest-first-light") / view
        target = ROOT_VIEW / "run/forest-first-light" / view
        _bind(source, target, readonly=view != "scratch",
              noexec=view in ("models", "source", "scratch"))
    for device in HEADLESS_DEVICES:
        _bind(device, ROOT_VIEW / device.lstrip("/"), readonly=True,
              nodev=False, noexec=True)
    _mount("proc", ROOT_VIEW / "proc", "proc",
           MS_RDONLY | MS_NOSUID | MS_NODEV | MS_NOEXEC, "hidepid=2")
    os.chroot(ROOT_VIEW)
    os.chdir("/")
    require(os.statvfs("/").f_flag & os.ST_RDONLY
            and not os.path.exists("/sys/fs/cgroup"), "R19_ROOT_READONLY")
