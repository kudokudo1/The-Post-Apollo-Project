"""Spirit: independent kernel readback on Runtime's original R13 gate.

Trusted supervisor only, no process creation, mutation, model call or grant.
Run at SETUP_COMPLETE before release. The caller independently retains the
original host network namespace FD from before isolated unit creation.
This checks only credentials, inherited descriptors and pre-release network
state. Effective device policy, mount/root isolation, continuing enforcement,
Heart prefix, original effect/recipient admission and retirement remain
mandatory at the integrated owner boundary.
"""
import ctypes
import hashlib
import os
import struct
import sys
import re
import select
import stat
import socket
import time
from contextlib import ExitStack

from h14d_runtime_gate_r13 import GatedOriginal
from h14d_resource_witness import require

_MAX = 65536
_DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC


def _read_at(fd, name, cap=_MAX):
    item = os.open(name, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW,
                   dir_fd=fd)
    try:
        data = bytearray()
        while len(data) <= cap:
            chunk = os.read(item, min(4096, cap + 1 - len(data)))
            if not chunk:
                break
            data.extend(chunk)
        require(len(data) <= cap, "SPIRIT_READ_LIMIT")
        return bytes(data)
    finally:
        os.close(item)


def _fields(raw, keys):
    result = {}
    for line in raw.splitlines():
        key, sep, value = line.partition(b":")
        if key in keys:
            require(bool(sep) and key not in result, "SPIRIT_STATUS_FIELDS")
            result[key] = value.strip()
    require(set(result) == set(keys), "SPIRIT_STATUS_FIELDS")
    return result


def _credentials(raw, uid, gid):
    require(type(uid) is int and type(gid) is int and
            0 < uid < 2**32 - 1 and 0 < gid < 2**32 - 1,
            "SPIRIT_PAYLOAD_IDENTITY")
    caps = (b"CapInh", b"CapPrm", b"CapEff", b"CapBnd", b"CapAmb")
    fields = _fields(raw, (*caps, b"Uid", b"Gid", b"Groups",
                          b"NoNewPrivs", b"Seccomp", b"Threads", b"TracerPid"))
    require(fields[b"Uid"].split() == [str(uid).encode()] * 4
            and fields[b"Gid"].split() == [str(gid).encode()] * 4
            and not fields[b"Groups"].split()
            and all(re.fullmatch(b"0{16}", fields[k]) for k in caps)
            and fields[b"NoNewPrivs"] == b"1" and fields[b"Seccomp"] == b"2"
            and fields[b"Threads"] == b"1" and fields[b"TracerPid"] == b"0",
            "SPIRIT_CREDENTIALS")


def _admission_identity(original):
    """Bind only the exact pre-fork socket pair retained by R13."""
    require(type(original) is GatedOriginal, "SPIRIT_ADMISSION_ORIGINAL")
    names = original.admission_child_fds
    parent = original.admission_control
    child_id = original.admission_child_identity
    parent_id = original.admission_parent_identity
    require(type(names) is tuple and len(names) == 1
            and type(names[0]) is int and names[0] > 2
            and type(parent) is int and parent > 2
            and all(type(i) is tuple and len(i) == 2
                    and all(type(v) is int and v > 0 for v in i)
                    for i in (child_id, parent_id))
            and child_id != parent_id, "SPIRIT_ADMISSION_ORIGINAL")
    st = os.fstat(parent)
    require(stat.S_ISSOCK(st.st_mode)
            and (st.st_dev, st.st_ino) == parent_id
            and not os.get_inheritable(parent), "SPIRIT_ADMISSION_PARENT")
    sock = socket.socket(fileno=parent)
    try:
        require(sock.family == socket.AF_UNIX
                and sock.getsockopt(socket.SOL_SOCKET, socket.SO_TYPE) == socket.SOCK_SEQPACKET
                and sock.getsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED) == 1
                and sock.getsockname() == "" and sock.getpeername() == "",
                "SPIRIT_ADMISSION_PARENT")
    finally:
        sock.detach()
    return str(names[0]), child_id, parent_id


def _fd_flags(info, name):
    value = _fields(_read_at(info, name, 4096), (b"flags",))[b"flags"]
    require(re.fullmatch(b"[0-7]{1,16}", value), "SPIRIT_FD_FLAGS")
    return int(value, 8)


def _descriptors(proc, gate_fd, *, original=None):
    """Check actual gated descriptors and the one original admission socket.

    The no-socket form exists for benign R13 primitive tests only. The
    actual verify_gated_isolation always requires the original socket.
    """
    admission = None if original is None else _admission_identity(original)
    with ExitStack() as stack:
        fds = os.open("fd", _DIR, dir_fd=proc)
        stack.callback(os.close, fds)
        info = os.open("fdinfo", _DIR, dir_fd=proc)
        stack.callback(os.close, info)
        names = set(os.listdir(fds))
        fixed = {"0", "1", "2"}
        if admission is not None:
            name, child_id, _ = admission
            fixed.add(name)
            target = os.stat(name, dir_fd=fds)
            flags = _fd_flags(info, name)
            require(stat.S_ISSOCK(target.st_mode)
                    and (target.st_dev, target.st_ino) == child_id
                    and flags & os.O_ACCMODE == os.O_RDWR
                    and flags & os.O_CLOEXEC, "SPIRIT_ADMISSION_CHILD")
        require(len(names) == len(fixed) + 1 and fixed <= names,
                "SPIRIT_FD_SET")
        extra, = names - fixed
        require(re.fullmatch(r"[0-9]{1,10}", extra) and int(extra) > 2,
                "SPIRIT_FD_SET")
        for n in ("0", "1", "2"):
            target = os.stat(n, dir_fd=fds)
            require(stat.S_ISCHR(target.st_mode)
                    and (os.major(target.st_rdev), os.minor(target.st_rdev)) == (1, 3)
                    and _fd_flags(info, n) & os.O_ACCMODE == os.O_RDWR,
                    "SPIRIT_STDIO")
        target = os.stat(extra, dir_fd=fds)
        gate = os.fstat(gate_fd)
        require(stat.S_ISFIFO(target.st_mode) and stat.S_ISFIFO(gate.st_mode)
                and (target.st_dev, target.st_ino) == (gate.st_dev, gate.st_ino),
                "SPIRIT_GATE_FD")
        flags = _fd_flags(info, extra)
        require(flags & os.O_ACCMODE == os.O_RDONLY and flags & os.O_CLOEXEC,
                "SPIRIT_GATE_FD")
        require(set(os.listdir(fds)) == names, "SPIRIT_FD_CHANGED")
        if admission is not None:
            require(_admission_identity(original) == admission,
                    "SPIRIT_ADMISSION_CHANGED")
            return (admission[1][1], admission[2][1])


def _unix_inventory(raw, expected):
    """Only the original unnamed connected SOCK_SEQPACKET pair is allowed."""
    rows = raw.splitlines()
    require(type(expected) is tuple and len(expected) == 2
            and len(set(expected)) == 2
            and all(type(v) is int and v > 0 for v in expected)
            and len(rows) == 3
            and rows[0].split() == [b"Num", b"RefCount", b"Protocol", b"Flags",
                                    b"Type", b"St", b"Inode", b"Path"],
            "SPIRIT_UNIX_INVENTORY")
    found = []
    for row in rows[1:]:
        fields = row.split()
        require(len(fields) == 7
                and re.fullmatch(b"[0-9a-fA-F]+:", fields[0])
                and re.fullmatch(b"[0-9a-fA-F]{8}", fields[1])
                and fields[2:6] == [b"00000000", b"00000000", b"0005", b"03"]
                and re.fullmatch(b"[1-9][0-9]{0,19}", fields[6]),
                "SPIRIT_UNIX_SOCKET")
        found.append(int(fields[6]))
    require(len(set(found)) == 2 and set(found) == set(expected),
            "SPIRIT_UNIX_ORIGINAL")


def _network(dev, route, route6):
    rows = dev.splitlines()
    require(len(rows) == 3 and b"|" in rows[0] and b"|" in rows[1],
            "SPIRIT_NETWORK_INTERFACE")
    iface, sep, counters = rows[2].partition(b":")
    require(bool(sep) and iface.strip() == b"lo"
            and len(counters.split()) == 16
            and all(re.fullmatch(b"[0-9]+", x) for x in counters.split()),
            "SPIRIT_NETWORK_INTERFACE")
    rows = route.splitlines()
    require(bool(rows) and rows[0].split()[:3] == [b"Iface", b"Destination", b"Gateway"]
            and all(len(row.split()) == 11 and row.split()[0] == b"lo"
                    for row in rows[1:]), "SPIRIT_NETWORK_ROUTE")
    require(all(len(row.split()) == 10 and row.split()[-1] == b"lo"
                for row in route6.splitlines()), "SPIRIT_NETWORK_ROUTE")


def _live(original):
    original._owner()
    require(original.phase == "SETUP_COMPLETE" and original.status is None
            and type(original.pidfd) is int and type(original.gate) is int
            and time.monotonic_ns() < original.prefix_ns, "SPIRIT_ORIGINAL_PHASE")
    require(not select.select([original.pidfd], [], [], 0)[0],
            "SPIRIT_ORIGINAL_EXITED")
    # pidfd identity and unreaped original direct child prevent PID reuse.
    with open("/proc/self/fdinfo/%d" % original.pidfd, "rb") as source:
        raw = source.read(4097)
    require(len(raw) <= 4096 and
            _fields(raw, (b"Pid",))[b"Pid"] == str(original.pid).encode(),
            "SPIRIT_ORIGINAL_PIDFD")
    original._check_placement()


def verify_gated_isolation(original, *, uid, gid, host_net_fd):
    """Verify specific actual kernel observations; return no permission token.

    The host_net_fd must be the independently retained host namespace, not
    a namespace chosen by the payload. The trusted owner holds all handles
    across setup/progression and must separately prove full effective policy.
    """
    require(type(original) is GatedOriginal and os.geteuid() == 0,
            "SPIRIT_SUPERVISOR")
    require(type(host_net_fd) is int and host_net_fd > 2, "SPIRIT_HOST_NAMESPACE")
    _live(original)
    with ExitStack() as stack:
        proc = os.open("/proc/%d" % original.pid, _DIR)
        stack.callback(os.close, proc)
        identity = os.fstat(proc)
        host = os.fstat(host_net_fd)
        require(re.fullmatch(r"net:\[[0-9]+\]",
                            os.readlink("/proc/self/fd/%d" % host_net_fd)),
                "SPIRIT_HOST_NAMESPACE")
        net = os.open("ns/net", os.O_RDONLY | os.O_CLOEXEC, dir_fd=proc)
        stack.callback(os.close, net)
        private = os.fstat(net)
        require((host.st_dev, host.st_ino) != (private.st_dev, private.st_ino),
                "SPIRIT_HOST_NETWORK_SHARED")
        _credentials(_read_at(proc, "status"), uid, gid)
        pair = _descriptors(proc, original.gate, original=original)
        network = os.open("net", _DIR, dir_fd=proc)
        stack.callback(os.close, network)
        _network(_read_at(network, "dev"), _read_at(network, "route"),
                 _read_at(network, "ipv6_route"))
        # No existing network sockets except the independently pinned
        # anonymous supervisor/client Unix pair in this private namespace.
        _unix_inventory(_read_at(network, "unix"), pair)
        for name in ("tcp", "tcp6", "udp", "udp6", "raw", "raw6", "packet"):
            rows = _read_at(network, name).splitlines()
            require(len(rows) == 1 and bool(rows[0].strip()),
                    "SPIRIT_NETWORK_SOCKET")
        _live(original)
        current = os.stat("/proc/%d" % original.pid)
        current_net = os.stat("ns/net", dir_fd=proc)
        require((identity.st_dev, identity.st_ino) == (current.st_dev, current.st_ino)
                and (private.st_dev, private.st_ino) ==
                    (current_net.st_dev, current_net.st_ino),
                "SPIRIT_ORIGINAL_REPLACED")
        require(time.monotonic_ns() < original.prefix_ns, "SPIRIT_PREFIX_DEADLINE")


def _mount_path(raw):
    # Kernel mountinfo escapes only space, tab, newline and backslash.
    escapes = {b"040": b" ", b"011": b"\t", b"012": b"\n", b"134": b"\\"}
    require(not re.search(rb"\\(?!040|011|012|134)", raw),
            "SPIRIT_MOUNT_ESCAPE")
    path = re.sub(rb"\\([0-7]{3})", lambda m: escapes[m[1]], raw)
    require(path.startswith(b"/") and b"\x00" not in path,
            "SPIRIT_MOUNT_PATH")
    return path


def _mount_records(raw):
    rows = raw.splitlines()
    require(0 < len(rows) <= 1024, "SPIRIT_MOUNT_COUNT")
    result = {}
    for row in rows:
        left, sep, right = row.partition(b" - ")
        fields = left.split()
        require(bool(sep) and len(fields) >= 6 and len(right.split()) == 3
                and re.fullmatch(b"[1-9][0-9]{0,15}", fields[0]),
                "SPIRIT_MOUNT_RECORD")
        number = int(fields[0])
        options = set(fields[5].split(b","))
        require(number not in result and len(options & {b"ro", b"rw"}) == 1,
                "SPIRIT_MOUNT_RECORD")
        result[number] = (_mount_path(fields[4]), b"ro" in options)
    return result


def _input_path(path):
    require(type(path) is str and path.isascii() and len(path) <= 512
            and path.startswith("/") and path != "/",
            "SPIRIT_INPUT_PATH")
    parts = path[1:].split("/")
    require(all(re.fullmatch(r"[A-Za-z0-9_.-]+", part)
                and part not in (".", "..") for part in parts),
            "SPIRIT_INPUT_PATH")
    return parts


def _open_input(root, parts, stack):
    fd = root
    for part in parts:
        fd = os.open(part, _DIR, dir_fd=fd)
        stack.callback(os.close, fd)
    return fd


def _mount_id(fd):
    with open("/proc/self/fdinfo/%d" % fd, "rb") as source:
        raw = source.read(4097)
    require(len(raw) <= 4096, "SPIRIT_MOUNT_FDINFO")
    value = _fields(raw, (b"mnt_id",))[b"mnt_id"]
    require(re.fullmatch(b"[1-9][0-9]{0,15}", value),
            "SPIRIT_MOUNT_FDINFO")
    return int(value)


def _readonly_view(records, path, mount_id, *, no_children):
    require(records.get(mount_id) == (path, True)
            and sum(mount == path for mount, _ in records.values()) == 1,
            "SPIRIT_INPUT_NOT_READONLY")
    if no_children:
        require(not any(mount.startswith(path + b"/")
                        for mount, _ in records.values()),
                "SPIRIT_INPUT_NESTED_MOUNT")


def _same_directory(actual, original):
    a, b = os.fstat(actual), os.fstat(original)
    require(stat.S_ISDIR(a.st_mode) and stat.S_ISDIR(b.st_mode)
            and (a.st_dev, a.st_ino) == (b.st_dev, b.st_ino),
            "SPIRIT_INPUT_REPLACED")


_SOURCE_PATH = "/run/forest-first-light/source"
_SCRATCH_PATH = "/run/forest-first-light/scratch"
_SCRATCH_CAP = 64 * 1024 * 1024


def _scratch_view(records, raw, fd, *, uid, gid):
    path = _SCRATCH_PATH.encode("ascii")
    number = _mount_id(fd)
    require(records.get(number) == (path, False)
            and sum(mount == path for mount, _ in records.values()) == 1
            and not any(mount.startswith(path + b"/")
                        for mount, _ in records.values()),
            "SPIRIT_SCRATCH_MOUNT")
    entries = [line.partition(b" - ")[2].split()
               for line in raw.splitlines()
               if line.split(b" ", 1)[0] == str(number).encode("ascii")]
    require(len(entries) == 1 and entries[0][:1] == [b"tmpfs"],
            "SPIRIT_SCRATCH_FILESYSTEM")
    info = os.fstat(fd)
    usage = os.fstatvfs(fd)
    require(stat.S_ISDIR(info.st_mode) and info.st_uid == uid
            and info.st_gid == gid and stat.S_IMODE(info.st_mode) == 0o700
            and 0 < usage.f_frsize * usage.f_blocks <= _SCRATCH_CAP
            and not usage.f_flag & os.ST_RDONLY
            and usage.f_flag & os.ST_NOSUID
            and usage.f_flag & os.ST_NODEV
            and not os.listdir(fd),
            "SPIRIT_SCRATCH_BOUND")


def verify_immutable_inputs(original, *, host_mount_fd, runtime_fd, models_fd,
                            source_fd, uid, gid, runtime_path, models_path):
    """Inspect original child's actual readonly root and pinned R12 inputs.

    Trusted supervisor supplies exact payload mount paths and retains the
    original same-run materialized directory FDs and pre-unit host mount
    namespace FD. No path supplied by a prompt or payload. The readonly
    views do not protect source bytes against external privileged writers;
    original exclusive source custody and all other mount/device/credential
    restrictions must still be established separately.
    """
    require(type(original) is GatedOriginal and os.geteuid() == 0,
            "SPIRIT_SUPERVISOR")
    handles = (host_mount_fd, runtime_fd, models_fd, source_fd)
    require(all(type(fd) is int and fd > 2 for fd in handles)
            and len(set(handles)) == 4, "SPIRIT_INPUT_HANDLES")
    require(runtime_path == "/run/forest-first-light/runtime"
            and models_path == "/run/forest-first-light/models"
            and type(uid) is int and type(gid) is int
            and 1000 <= uid <= 60000 and 1000 <= gid <= 60000,
            "SPIRIT_FIXED_INPUT_PROFILE")
    runtime_parts, models_parts = _input_path(runtime_path), _input_path(models_path)
    require(runtime_parts != models_parts
            and runtime_parts[:len(models_parts)] != models_parts
            and models_parts[:len(runtime_parts)] != runtime_parts,
            "SPIRIT_INPUT_OVERLAP")
    _live(original)
    with ExitStack() as stack:
        proc = os.open("/proc/%d" % original.pid, _DIR)
        stack.callback(os.close, proc)
        require(re.fullmatch(r"mnt:\[[0-9]+\]",
                            os.readlink("/proc/self/fd/%d" % host_mount_fd)),
                "SPIRIT_HOST_MOUNT_NAMESPACE")
        namespace = os.open("ns/mnt", os.O_RDONLY | os.O_CLOEXEC, dir_fd=proc)
        stack.callback(os.close, namespace)
        a, b = os.fstat(host_mount_fd), os.fstat(namespace)
        require((a.st_dev, a.st_ino) != (b.st_dev, b.st_ino),
                "SPIRIT_HOST_MOUNTS_SHARED")
        # proc root is a kernel-owned magic link to the actual child root.
        root = os.open("root", os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC,
                       dir_fd=proc)
        stack.callback(os.close, root)
        raw_mounts = _read_at(proc, "mountinfo")
        first = _mount_records(raw_mounts)
        _readonly_view(first, b"/", _mount_id(root), no_children=False)
        for parts, path, pinned in ((runtime_parts, runtime_path, runtime_fd),
                                    (models_parts, models_path, models_fd),
                                    (_input_path(_SOURCE_PATH), _SOURCE_PATH, source_fd)):
            actual = _open_input(root, parts, stack)
            _same_directory(actual, pinned)
            _readonly_view(first, path.encode("ascii"), _mount_id(actual),
                           no_children=True)
        scratch = _open_input(root, _input_path(_SCRATCH_PATH), stack)
        _scratch_view(first, raw_mounts, scratch, uid=uid, gid=gid)
        _live(original)
        current = os.stat("ns/mnt", dir_fd=proc)
        require((b.st_dev, b.st_ino) == (current.st_dev, current.st_ino)
                and first == _mount_records(_read_at(proc, "mountinfo")),
                "SPIRIT_MOUNTS_CHANGED")
        require(time.monotonic_ns() < original.prefix_ns, "SPIRIT_PREFIX_DEADLINE")


# Linux x86-64 UAPI: only read-only BPF commands. No program load, attach,
# detach, test-run or device-open probe. Struct layouts use explicit offsets
# from linux/bpf.h; unsupported host ABI is a refusal, not a fallback.
_BPF_GET_FD_BY_ID = 13
_BPF_INFO_BY_FD = 15
_BPF_QUERY = 16
_BPF_DEVICE_ATTACH = 6
_BPF_DEVICE_TYPE = 15
_BPF_EFFECTIVE = 1
_MAX_DEVICE_PROGRAMS = 16
_MAX_PROGRAM_BYTES = 8192


def _bpf(command, attr):
    require(sys.platform == "linux" and os.uname().machine == "x86_64"
            and struct.calcsize("P") == 8 and sys.byteorder == "little"
            and command in (_BPF_GET_FD_BY_ID, _BPF_INFO_BY_FD, _BPF_QUERY),
            "SPIRIT_BPF_ABI")
    buf = (ctypes.c_ubyte * len(attr)).from_buffer(attr)
    libc = ctypes.CDLL(None, use_errno=True)
    libc.syscall.restype = ctypes.c_long
    result = libc.syscall(ctypes.c_long(321), ctypes.c_uint(command),
                          ctypes.byref(buf), ctypes.c_uint(len(attr)))
    require(result >= 0, "SPIRIT_DEVICE_QUERY_UNAVAILABLE")
    return result


def _effective_device_ids(fd):
    ids = (ctypes.c_uint32 * _MAX_DEVICE_PROGRAMS)()
    attr = bytearray(32)
    struct.pack_into("<IIIIQI", attr, 0, fd, _BPF_DEVICE_ATTACH,
                     _BPF_EFFECTIVE, 0, ctypes.addressof(ids), len(ids))
    require(_bpf(_BPF_QUERY, attr) == 0, "SPIRIT_DEVICE_QUERY")
    count = struct.unpack_from("<I", attr, 24)[0]
    require(0 < count <= len(ids), "SPIRIT_DEVICE_POLICY_MISSING")
    result = tuple(ids[:count])
    require(all(result) and len(set(result)) == count,
            "SPIRIT_DEVICE_QUERY")
    return result


def _program_info(fd, *, instructions=None):
    # Read the prefix through map_ids of struct bpf_prog_info. The
    # kernel returns actual info_len; a short response is not evidence.
    info = (ctypes.c_ubyte * 64)()
    if instructions is not None:
        struct.pack_into("<I", info, 20, len(instructions))
        struct.pack_into("<Q", info, 32, ctypes.addressof(instructions))
    attr = bytearray(struct.pack("<IIQ", fd, len(info), ctypes.addressof(info)))
    require(_bpf(_BPF_INFO_BY_FD, attr) == 0
            and struct.unpack_from("<I", attr, 4)[0] == len(info),
            "SPIRIT_DEVICE_PROGRAM_INFO")
    return (struct.unpack_from("<II", info, 0),
            struct.unpack_from("<I", info, 20)[0],
            struct.unpack_from("<Q", info, 40)[0],
            struct.unpack_from("<I", info, 52)[0])


def _read_device_program(program_id, stack):
    fd = _bpf(_BPF_GET_FD_BY_ID, bytearray(struct.pack("<III", program_id, 0, 0)))
    stack.callback(os.close, fd)
    first = _program_info(fd)
    identity, length, load_time, maps = first
    require(identity == (_BPF_DEVICE_TYPE, program_id) and maps == 0
            and 0 < length <= _MAX_PROGRAM_BYTES and length % 8 == 0
            and load_time > 0, "SPIRIT_DEVICE_PROGRAM_UNSUPPORTED")
    data = (ctypes.c_ubyte * length)()
    require(_program_info(fd, instructions=data) == first,
            "SPIRIT_DEVICE_PROGRAM_CHANGED")
    return fd, first, bytes(data)


def _reviewed_program_digest(data):
    """Identity of translated instructions, NOT semantic validation.

    Only a separately independently reviewed map-free profile can be used
    as a positive comparison. Never enroll a digest discovered here as
    approved, or accept program tag/ID alone.
    """
    require(type(data) is bytes and 0 < len(data) <= _MAX_PROGRAM_BYTES
            and len(data) % 8 == 0, "SPIRIT_DEVICE_PROGRAM_UNSUPPORTED")
    return hashlib.sha256(data).hexdigest()


# Narrow systemd v255 straight-line allowlist recognizer, not an eBPF
# interpreter. Reference: src/core/bpf-devices.c at systemd v255.
# The admitted profile is a headless CPU-only service: exactly the five
# standard memory pseudo-devices, read/write only; no wildcard, block
# device, mknod, maps, calls, arithmetic beyond this exact grammar, or
# alternative exit. Unknown kernel-translated instruction forms refuse.
_DEVICE_MINORS = frozenset((3, 5, 7, 8, 9))


def _insn(code, dst=0, src=0, offset=0, immediate=0):
    return (code, dst | src << 4, offset, immediate)


def _verify_headless_device_program(data):
    require(type(data) is bytes and 0 < len(data) <= _MAX_PROGRAM_BYTES
            and len(data) % 8 == 0, "SPIRIT_DEVICE_PROGRAM_UNSUPPORTED")
    code = tuple(struct.iter_unpack("<BBhi", data))
    # The only context reads are access_type (twice), major and minor.
    header = (_insn(0x61, 2, 1), _insn(0x54, 2, immediate=65535),
              _insn(0x61, 3, 1), _insn(0x74, 3, immediate=16),
              _insn(0x61, 4, 1, 4), _insn(0x61, 5, 1, 8))
    footer = (_insn(0xb7, immediate=0), _insn(0x05, offset=1),
              _insn(0xb7, immediate=1), _insn(0x95))
    require(len(code) == len(header) + 7 * len(_DEVICE_MINORS) + len(footer)
            and code[:len(header)] == header and code[-len(footer):] == footer,
            "SPIRIT_DEVICE_PROFILE_SHAPE")
    allowed = set()
    end = len(code) - len(footer)
    for pos in range(len(header), end, 7):
        rule = code[pos:pos + 7]
        minor = rule[5][3]
        # Only r/w (bits 2 and 4), char type (2), memory major 1.
        # A mismatch skips exactly this rule; its sole success branch
        # goes directly to the fixed ALLOW return in the footer.
        expected = (_insn(0xbc, 1, 3), _insn(0x54, 1, immediate=6),
                    _insn(0x5d, 1, 3, 4),
                    _insn(0x55, 2, offset=3, immediate=2),
                    _insn(0x55, 4, offset=2, immediate=1),
                    _insn(0x55, 5, offset=1, immediate=minor),
                    _insn(0x05, offset=len(code) - 2 - (pos + 6) - 1))
        require(rule == expected and minor in _DEVICE_MINORS and minor not in allowed,
                "SPIRIT_DEVICE_PROFILE_RULE")
        allowed.add(minor)
    require(allowed == _DEVICE_MINORS, "SPIRIT_DEVICE_PROFILE_INCOMPLETE")


def observe_effective_device_policy(original):
    """Read actual effective inherited cgroup-device program identities.

    Requires the exact reviewed, map-free headless profile in the actual
    translated instructions. Additional inherited programs or unfamiliar
    encodings refuse. Returns only internal bounded identity tuples, not
    permission; prevention of attachment mutation for the original
    lifetime and all other admission conditions remain mandatory.
    """
    require(type(original) is GatedOriginal and os.geteuid() == 0,
            "SPIRIT_SUPERVISOR")
    _live(original)
    inner = original.inner
    fd = inner.fds[-1]
    with ExitStack() as stack:
        ids = _effective_device_ids(fd)
        require(len(ids) == 1, "SPIRIT_DEVICE_PROFILE_COMPOSITION")
        programs = tuple(_read_device_program(i, stack) for i in ids)
        require(_effective_device_ids(fd) == ids, "SPIRIT_DEVICE_POLICY_CHANGED")
        for handle, first, data in programs:
            _verify_headless_device_program(data)
            reread = (ctypes.c_ubyte * len(data))()
            require(_program_info(handle, instructions=reread) == first
                    and bytes(reread) == data, "SPIRIT_DEVICE_PROGRAM_CHANGED")
        require(_effective_device_ids(fd) == ids, "SPIRIT_DEVICE_POLICY_CHANGED")
        _live(original)
        require(time.monotonic_ns() < original.prefix_ns, "SPIRIT_PREFIX_DEADLINE")
        return tuple((first[0][1], first[2], _reviewed_program_digest(data))
                     for _, first, data in programs)
