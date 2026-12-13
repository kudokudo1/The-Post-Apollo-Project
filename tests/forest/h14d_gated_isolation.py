"""Spirit: independent kernel readback on Runtime's original R13 gate.

Trusted supervisor only, no process creation, mutation, model call or grant.
Run at SETUP_COMPLETE before release. The caller independently retains the
original host network namespace FD from before isolated unit creation.
This checks only credentials, inherited descriptors and pre-release network
state. Effective device policy, mount/root isolation, continuing enforcement,
Heart prefix, original effect/recipient admission and retirement remain
mandatory at the integrated owner boundary.
"""
import os
import re
import select
import stat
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


def _descriptors(proc, gate_fd):
    """Check all pre-release descriptors, not just those marked CLOEXEC."""
    with ExitStack() as stack:
        fds = os.open("fd", _DIR, dir_fd=proc)
        stack.callback(os.close, fds)
        info = os.open("fdinfo", _DIR, dir_fd=proc)
        stack.callback(os.close, info)
        names = set(os.listdir(fds))
        require(len(names) == 4 and {"0", "1", "2"} <= names,
                "SPIRIT_FD_SET")
        extra, = names - {"0", "1", "2"}
        require(re.fullmatch(r"[0-9]{1,10}", extra) and int(extra) > 2,
                "SPIRIT_FD_SET")
        for n in ("0", "1", "2"):
            target = os.stat(n, dir_fd=fds)
            require(stat.S_ISCHR(target.st_mode)
                    and (os.major(target.st_rdev), os.minor(target.st_rdev)) == (1, 3),
                    "SPIRIT_STDIO")
        target = os.stat(extra, dir_fd=fds)
        gate = os.fstat(gate_fd)
        require(stat.S_ISFIFO(target.st_mode) and stat.S_ISFIFO(gate.st_mode)
                and (target.st_dev, target.st_ino) == (gate.st_dev, gate.st_ino),
                "SPIRIT_GATE_FD")
        flags = _fields(_read_at(info, extra, 4096), (b"flags",))[b"flags"]
        require(re.fullmatch(b"[0-7]{1,16}", flags)
                and int(flags, 8) & os.O_ACCMODE == os.O_RDONLY,
                "SPIRIT_GATE_FD")
        require(set(os.listdir(fds)) == names, "SPIRIT_FD_CHANGED")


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
        _descriptors(proc, original.gate)
        network = os.open("net", _DIR, dir_fd=proc)
        stack.callback(os.close, network)
        _network(_read_at(network, "dev"), _read_at(network, "route"),
                 _read_at(network, "ipv6_route"))
        # No existing TCP/UDP/raw/Unix sockets at the gated pre-start boundary.
        for name in ("tcp", "tcp6", "udp", "udp6", "raw", "raw6", "unix", "packet"):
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


def verify_immutable_inputs(original, *, host_mount_fd, runtime_fd, models_fd,
                            runtime_path, models_path):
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
    handles = (host_mount_fd, runtime_fd, models_fd)
    require(all(type(fd) is int and fd > 2 for fd in handles)
            and len(set(handles)) == 3, "SPIRIT_INPUT_HANDLES")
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
        first = _mount_records(_read_at(proc, "mountinfo"))
        _readonly_view(first, b"/", _mount_id(root), no_children=False)
        for parts, path, pinned in ((runtime_parts, runtime_path, runtime_fd),
                                    (models_parts, models_path, models_fd)):
            actual = _open_input(root, parts, stack)
            _same_directory(actual, pinned)
            _readonly_view(first, path.encode("ascii"), _mount_id(actual),
                           no_children=True)
        _live(original)
        current = os.stat("ns/mnt", dir_fd=proc)
        require((b.st_dev, b.st_ino) == (current.st_dev, current.st_ino)
                and first == _mount_records(_read_at(proc, "mountinfo")),
                "SPIRIT_MOUNTS_CHANGED")
        require(time.monotonic_ns() < original.prefix_ns, "SPIRIT_PREFIX_DEADLINE")
