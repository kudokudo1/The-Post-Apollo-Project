"""R15: fixed hosted launch preparation for the original First Light trial.

No CLI or workflow dispatch; only the trusted original hosted coordinator
may use these functions. No generic command, path or unit execution API.
Native isolation/admission and actual systemd feasibility remain independent.
"""
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass
import ctypes
import os
from pathlib import Path
import re
import stat
import sys
import time

from first_light_diagnostics_r25 import emit
import first_light_stage1 as stage
import first_light_materialize_r12 as layout
from first_light_provider_r14 import RUNTIME, MODELS, SCRATCH

TOKEN = re.compile(r"[0-9a-f]{32}\Z", re.ASCII)
SYSTEMD_RUN = "/usr/bin/systemd-run"
PYTHON = "/usr/bin/python3"
SOURCE = Path("/run/forest-first-light/source")
SUPERVISOR = SOURCE / "tests/forest/first_light_supervisor_r20.py"
STAGING_PARENT = Path("/var/lib")
SCRATCH_BYTES = 64 * 1024 * 1024
HEADLESS_DEVICES = ("/dev/null", "/dev/zero", "/dev/full", "/dev/random", "/dev/urandom")

# Linux prctl constants; invoke only in the original single-threaded child.
PR_SET_KEEPCAPS = 8
PR_CAPBSET_DROP = 24
PR_SET_NO_NEW_PRIVS = 38
PR_CAP_AMBIENT = 47
PR_CAP_AMBIENT_CLEAR_ALL = 4


class HostedHold(ValueError):
    pass


def require(ok, code):
    if not ok:
        raise HostedHold(code)


def _token(value):
    require(type(value) is str and TOKEN.fullmatch(value), "R15_ORIGINAL_ID")
    return value


def _id(value):
    require(type(value) is int and 1000 <= value <= 60000,
            "R15_PAYLOAD_ID")
    return value


def _base(token):
    return STAGING_PARENT / ("forest-first-light-" + _token(token))


def stage_same_run(root):
    """Existing public acquisition and materialization in one original scope.

    Caller must have acquired explicit original execution disposition.
    R11's previous authorization is spent. Run as the dedicated staging
    owner in a fresh private directory, not the trusted root supervisor.
    No auto retry. Original stage timeout must also be enforced externally.
    """
    deadline = time.monotonic() + stage.TOTAL_SECONDS
    stage.run(root, diagnostic=True)
    emit("STAGE_ACQUISITION_VERIFIED")
    emit("MATERIALIZE_BEGIN")
    result = layout.materialize(root, deadline)
    emit("MATERIALIZE_DONE")
    return result


def _dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC)
    return fd


def _identity(fd):
    info = os.fstat(fd)
    return info.st_dev, info.st_ino


def _mount_id(fd):
    with open("/proc/self/fdinfo/%d" % fd, "rb") as source:
        raw = source.read(8193)
    require(len(raw) <= 8192, "R15_MOUNT_ID")
    matches = re.findall(rb"^mnt_id:\s*([0-9]+)$", raw, re.M)
    require(len(matches) == 1, "R15_MOUNT_ID")
    return int(matches[0])


def _seal_dir(fd, *, owner, gid, root_device, root_mount, runtime, prefix=()):
    """Change only freshly materialized exact in-tree layout ownership/modes.

    The trusted coordinator owns the exclusive staging tree and its parent;
    this is not safe against concurrent host root/same-UID mutation.
    No symlink dereference, hardlink or mount traversal. Read/execute for
    the dedicated payload group only; files remain root-owned, not writable.
    """
    info = os.fstat(fd)
    require(stat.S_ISDIR(info.st_mode) and info.st_uid == owner
            and info.st_dev == root_device and _mount_id(fd) == root_mount,
            "R15_INPUT_DIRECTORY")
    for name in os.listdir(fd):
        require(name not in (".", ".."), "R15_INPUT_NAME")
        st = os.stat(name, dir_fd=fd, follow_symlinks=False)
        require(st.st_uid == owner and st.st_dev == root_device,
                "R15_INPUT_OWNER")
        if stat.S_ISLNK(st.st_mode):
            require(runtime, "R15_MODEL_SYMLINK")
            # R12 has already validated these runtime-relative links.
            # Never chmod or follow them.
            os.chown(name, 0, gid, dir_fd=fd, follow_symlinks=False)
            continue
        flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC | os.O_NONBLOCK
        if stat.S_ISDIR(st.st_mode):
            flags |= os.O_DIRECTORY
        child = os.open(name, flags, dir_fd=fd)
        try:
            now = os.fstat(child)
            require((now.st_dev, now.st_ino) == (st.st_dev, st.st_ino)
                    and _mount_id(child) == root_mount,
                    "R15_INPUT_REPLACED")
            if stat.S_ISDIR(st.st_mode):
                _seal_dir(child, owner=owner, gid=gid, root_device=root_device,
                          root_mount=root_mount, runtime=runtime, prefix=(*prefix, name))
            else:
                require(stat.S_ISREG(st.st_mode) and st.st_nlink == 1,
                        "R15_INPUT_FILE")
                os.fchown(child, 0, gid)
                mode = (0o550 if runtime and "/".join((*prefix, name))
                        in layout.EXECUTABLE_MEMBERS else 0o440)
                os.fchmod(child, mode)
        finally:
            os.close(child)
    os.fchown(fd, 0, gid)
    os.fchmod(fd, 0o550)


@dataclass(frozen=True, slots=True)
class UnitInputs:
    token: str
    uid: int
    gid: int
    runtime_fd: int
    models_fd: int
    source_fd: int
    host_net_fd: int
    host_mount_fd: int
    coordinator_pid: int
    root_fd: int
    result_fd: int
    disposition_fd: int | None = None


@dataclass(frozen=True, slots=True)
class LocalUnitInputs(UnitInputs):
    """Retained Fedora candidate, not accepted by the hosted unit launcher.

    Exact local model pin is kept with the original handles. Neither this
    type nor the result memfd is an operator disposition.
    """
    manifest_digest: str = ""
    model_size: int = 0


@contextmanager
def retain_local_unit_inputs(token, *, install_fd, store_fd, expected_digest,
                             expected_size, deadline, payload_uid, payload_gid):
    """Stage and seal the actual selected local layout in one private original.

    Trusted root coordinator only, after separate authorization for source
    intake. No UI-supplied paths, service launch, or provider admission.
    Root reads the service-owned files as data; never grant the payload
    access to the original store or change source ownership. The reviewed
    source directory must already be retained by the coordinator. Caller
    owns exclusive base/source custody and failed-original disposal.
    """
    require(os.geteuid() == 0 and sys.platform == "linux", "R36_LOCAL_OWNER")
    uid, gid = _id(payload_uid), _id(payload_gid)
    base = _base(token)
    # Validate the actual Fedora profile before spending the staging slot.
    from first_light_root_r19 import require_fedora_runtime
    require_fedora_runtime()
    stage.remaining(deadline)
    base_fd = _dir(base)
    try:
        info = os.fstat(base_fd)
        require(info.st_uid == 0 and stat.S_IMODE(info.st_mode) == 0o700,
                "R15_BASE_OWNER")
        source_fd = os.open("source", os.O_RDONLY | os.O_DIRECTORY |
                            os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=base_fd)
        try:
            info = os.fstat(source_fd)
            require(info.st_uid == 0 and not info.st_mode & 0o022,
                    "R15_SOURCE_OWNER")
        finally:
            os.close(source_fd)
        # The private base is exclusively owned by the trusted coordinator.
        # R35 copies verified bytes, never executes them. Unlike the hosted
        # network downloader there is no unprivileged acquisition process.
        os.mkdir("stage", mode=0o700, dir_fd=base_fd)
        from first_light_installed_runtime_r35 import stage_local_layout
        stage_local_layout(install_fd, store_fd, base / "stage",
                           expected_digest=expected_digest,
                           expected_size=expected_size, deadline=deadline)
        stage.remaining(deadline)
        with _retain_unit_inputs(token, staging_uid=0, payload_uid=uid,
                                 payload_gid=gid,
                                 local_pin=(expected_digest, expected_size)) as inputs:
            stage.remaining(deadline)
            yield inputs
    finally:
        os.close(base_fd)


@contextmanager
def retain_unit_inputs(token, *, staging_uid, payload_uid, payload_gid):
    """Seal exact R12 output and retain original source/namespace handles.

    Root only on the separately approved fresh hosted coordinator. The
    stage process must have exited; dedicated stage and payload identities
    must be distinct. The root-owned base/source must already be verified
    exact reviewed checkout and exclusively controlled. No account creation,
    actual unit launch, namespace mutation or native authority here.
    """
    with _retain_unit_inputs(token, staging_uid=_id(staging_uid),
                             payload_uid=payload_uid, payload_gid=payload_gid) as inputs:
        yield inputs


@contextmanager
def _retain_unit_inputs(token, *, staging_uid, payload_uid, payload_gid, local_pin=None):
    require(os.geteuid() == 0 and sys.platform == "linux", "R15_HOST_OWNER")
    uid, gid = _id(payload_uid), _id(payload_gid)
    if local_pin is None:
        stage_uid = _id(staging_uid)
    else:
        require(staging_uid == 0, "R36_LOCAL_OWNER")
        stage_uid = 0
    require(uid != stage_uid, "R15_SEPARATE_STAGING")
    base = _base(token)
    with ExitStack() as stack:
        def keep(path, opener):
            fd = opener(path)
            stack.callback(os.close, fd)
            return fd
        base_fd = keep(base, _dir)
        st = os.fstat(base_fd)
        require(st.st_uid == 0 and stat.S_IMODE(st.st_mode) == 0o700,
                "R15_BASE_OWNER")
        stage_fd = keep(base / "stage", _dir)
        st = os.fstat(stage_fd)
        require(st.st_uid == stage_uid and stat.S_IMODE(st.st_mode) == 0o700,
                "R15_STAGE_OWNER")
        # Spend this owner transfer before touching any nested path.
        os.fchown(stage_fd, 0, 0)
        os.fchmod(stage_fd, 0o700)
        native = keep(base / "stage/native-layout", _dir)
        require(os.fstat(native).st_uid == stage_uid,
                "R15_LAYOUT_OWNER")
        os.fchown(native, 0, 0)
        os.fchmod(native, 0o700)
        runtime = keep(base / "stage/native-layout/runtime", _dir)
        models = keep(base / "stage/native-layout/models", _dir)
        dev = os.fstat(native).st_dev
        mount = _mount_id(native)
        _seal_dir(runtime, owner=stage_uid, gid=gid, root_device=dev,
                  root_mount=mount, runtime=True)
        _seal_dir(models, owner=stage_uid, gid=gid, root_device=dev,
                  root_mount=mount, runtime=False)
        source = keep(base / "source", _dir)
        source_info = os.fstat(source)
        require(source_info.st_uid == 0 and not source_info.st_mode & 0o022,
                "R15_SOURCE_OWNER")
        # The caller must have independently pinned every reviewed source;
        # this root-directory check alone is not a source attestation.
        net = keep("/proc/self/ns/net", lambda path: os.open(path, os.O_RDONLY | os.O_CLOEXEC))
        mnt = keep("/proc/self/ns/mnt", lambda path: os.open(path, os.O_RDONLY | os.O_CLOEXEC))
        from first_light_root_r19 import prepare_payload_root, prepare_fedora_payload_root
        builder = prepare_payload_root if local_pin is None else prepare_fedora_payload_root
        root = keep(builder(base), _dir)
        from first_light_result_r23 import new_result_fd, new_local_result_fd
        result = new_result_fd() if local_pin is None else new_local_result_fd()
        stack.callback(os.close, result)
        fields = (token, uid, gid, runtime, models, source, net, mnt,
                  os.getpid(), root, result)
        if local_pin is None:
            yield UnitInputs(*fields)
        else:
            yield LocalUnitInputs(*fields, manifest_digest=local_pin[0],
                                  model_size=local_pin[1])


def _prctl(option, arg=0):
    libc = ctypes.CDLL(None, use_errno=True)
    call = libc.prctl
    call.argtypes = (ctypes.c_int, ctypes.c_ulong, ctypes.c_ulong,
                     ctypes.c_ulong, ctypes.c_ulong)
    call.restype = ctypes.c_int
    if call(option, arg, 0, 0, 0) != 0:
        raise HostedHold("R15_PRIVILEGE_TRANSITION")


def _cap_last():
    with open("/proc/sys/kernel/cap_last_cap", "rb") as source:
        raw = source.read(32).strip()
    require(re.fullmatch(rb"[0-9]{1,2}", raw), "R15_CAP_LAST")
    value = int(raw)
    require(0 <= value <= 63, "R15_CAP_LAST")
    return value


def _payload_status():
    with open("/proc/self/status", "rb") as source:
        raw = source.read(65537)
    require(len(raw) <= 65536, "R15_STATUS_SIZE")
    return raw


def _check_payload_status(raw, uid, gid):
    expected = {b"Uid": [str(uid).encode()] * 4,
                b"Gid": [str(gid).encode()] * 4, b"Groups": [],
                b"NoNewPrivs": [b"1"], b"Seccomp": [b"2"],
                b"Threads": [b"1"], b"TracerPid": [b"0"]}
    for name in (b"CapInh", b"CapPrm", b"CapEff", b"CapBnd", b"CapAmb"):
        expected[name] = [b"0000000000000000"]
    seen = {}
    for line in raw.splitlines():
        key, sep, value = line.partition(b":")
        if key in expected:
            require(bool(sep) and key not in seen, "R15_PAYLOAD_STATUS")
            seen[key] = value.split()
    require(seen == expected, "R15_PAYLOAD_STATUS")


def drop_payload_credentials(*, uid, gid, supervisor_pid):
    """Irreversible setup for the original gated child only, never the owner.

    Called after placement and before the ready marker. Unit must already
    supply its seccomp filter and no-new-privileges; independent Spirit
    observation of the actual child remains mandatory. Any failure spends
    this child; never retry with weaker credentials or in the supervisor.
    """
    uid, gid = _id(uid), _id(gid)
    require(sys.platform == "linux" and os.getresuid() == (0, 0, 0)
            and type(supervisor_pid) is int and supervisor_pid > 1
            and os.getppid() == supervisor_pid and os.getpid() != supervisor_pid,
            "R15_CHILD_OWNER")
    last = _cap_last()
    _prctl(PR_SET_NO_NEW_PRIVS, 1)
    _prctl(PR_CAP_AMBIENT, PR_CAP_AMBIENT_CLEAR_ALL)
    _prctl(PR_SET_KEEPCAPS, 0)
    for cap in range(last + 1):
        _prctl(PR_CAPBSET_DROP, cap)
    os.setgroups([])
    os.setresgid(gid, gid, gid)
    os.setresuid(uid, uid, uid)
    _check_payload_status(_payload_status(), uid, gid)


def unit_argv(inputs):
    """Fixed unit invocation; no caller-defined flags, shell or executable.

    Root coordinator retains inputs until unit disposition; source paths
    are the original pinned descriptors, not a second resolved staging path.
    Actual systemd/kernel support and independent effective policy checks
    are mandatory before progression. This is a configuration, not proof.
    """
    require(type(inputs) is UnitInputs, "R15_COORDINATOR")
    return _unit_argv(inputs)


def local_unit_argv(inputs, *, reviewed_sha, resource_profile=None):
    """Same fixed isolation configuration, distinct local entrypoint."""
    from first_light_provider_r14 import LocalProviderPin
    from h14d_resource_witness import LOCAL_PROFILE, DEVELOPMENT_PROFILE
    require(resource_profile in (None, LOCAL_PROFILE, DEVELOPMENT_PROFILE), "R41_LOCAL_INPUT")
    require(type(inputs) is LocalUnitInputs and inputs.disposition_fd is not None
            and type(reviewed_sha) is str and re.fullmatch(r"[0-9a-f]{40}", reviewed_sha),
            "R41_LOCAL_INPUT")
    pin = LocalProviderPin(inputs.manifest_digest, inputs.model_size)
    return _unit_argv(inputs, local=(reviewed_sha, pin.manifest_digest, str(pin.model_size),
        *((DEVELOPMENT_PROFILE,) if resource_profile == DEVELOPMENT_PROFILE else ())))


def _unit_argv(inputs, *, local=None):
    require(inputs.coordinator_pid == os.getpid(), "R15_COORDINATOR")
    token, uid, gid = _token(inputs.token), _id(inputs.uid), _id(inputs.gid)
    fds = (inputs.runtime_fd, inputs.models_fd, inputs.source_fd,
           inputs.host_net_fd, inputs.host_mount_fd, inputs.root_fd, inputs.result_fd)
    if inputs.disposition_fd is not None:
        fds += (inputs.disposition_fd,)
    require(len(set(fds)) == len(fds) and all(type(fd) is int and fd > 2 for fd in fds),
            "R15_INPUT_FDS")
    for fd in fds:
        os.fstat(fd)
    def original(fd):
        return "/proc/%d/fd/%d" % (inputs.coordinator_pid, fd)
    properties = (
        "Delegate=cpu cpuset memory pids",
        "PrivateNetwork=yes", "PrivateDevices=yes", "DevicePolicy=strict",
        *("DeviceAllow=" + path + " rw" for path in HEADLESS_DEVICES),
        "ProtectSystem=strict", "ProtectHome=tmpfs", "PrivateTmp=no",
        "TemporaryFileSystem=/run:ro,size=16M,mode=0755 %s:rw,size=%d,mode=0700,uid=%d,gid=%d,nodev,nosuid"
        % (SCRATCH, SCRATCH_BYTES, uid, gid),
        "BindReadOnlyPaths=%s:%s %s:%s %s:%s %s:/run/forest-first-light/payload-root" % (
            original(inputs.runtime_fd), RUNTIME, original(inputs.models_fd), MODELS,
            original(inputs.source_fd), SOURCE, original(inputs.root_fd)),
        "InaccessiblePaths=-/tmp -/var/tmp",
        "NoNewPrivileges=yes", "RestrictSUIDSGID=yes",
        "RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6 AF_NETLINK",
        "KillMode=control-group", "SendSIGKILL=yes", "Restart=no",
        "RuntimeMaxSec=65s", "TimeoutStopSec=2s",
        "StandardInput=null", "StandardOutput=journal", "StandardError=journal",
    )
    # 65s outer systemd backstop is distinct from <=60s original child
    # final accounting. It cannot extend the payload's +50s stop deadline.
    prefix = "forest-first-light-" if local is None else "forest-local-first-light-"
    supervisor = SUPERVISOR if local is None else SOURCE / "tests/forest/first_light_local_supervisor.py"
    return (SYSTEMD_RUN, "--system", "--wait", "--quiet",
            "--unit=" + prefix + token + ".service", "--service-type=exec",
            *("--property=" + prop for prop in properties),
            "--", PYTHON, "-I", "-B", str(supervisor),
            token, str(uid), str(gid), str(inputs.coordinator_pid),
            *(str(fd) for fd in fds), *(() if local is None else local))


# The fixed supervisor entrypoint performs gated preparation only.
# No invocation/dispatch authority until independent root and final
# original recipient policy are integrated. Do not execute this candidate.
