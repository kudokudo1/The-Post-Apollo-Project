"""R15: fixed hosted launch preparation for the original First Light trial.

No CLI or workflow dispatch; only the trusted original hosted coordinator
may use these functions. No generic command, path or unit execution API.
Native isolation/admission and actual systemd feasibility remain independent.
"""
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass
import os
from pathlib import Path
import re
import stat
import sys
import time

import first_light_stage1 as stage
import first_light_materialize_r12 as layout
from first_light_provider_r14 import RUNTIME, MODELS, SCRATCH

TOKEN = re.compile(r"[0-9a-f]{32}\Z", re.ASCII)
SYSTEMD_RUN = "/usr/bin/systemd-run"
PYTHON = "/usr/bin/python3"
SOURCE = Path("/run/forest-first-light/source")
SUPERVISOR = SOURCE / "tests/forest/first_light_hosted_r15.py"
STAGING_PARENT = Path("/var/lib")
SCRATCH_BYTES = 64 * 1024 * 1024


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
    stage.run(root)
    return layout.materialize(root, deadline)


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
                mode = 0o550 if runtime and (*prefix, name) == ("bin", "ollama") else 0o440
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


@contextmanager
def retain_unit_inputs(token, *, staging_uid, payload_uid, payload_gid):
    """Seal exact R12 output and retain original source/namespace handles.

    Root only on the separately approved fresh hosted coordinator. The
    stage process must have exited; dedicated stage and payload identities
    must be distinct. The root-owned base/source must already be verified
    exact reviewed checkout and exclusively controlled. No account creation,
    actual unit launch, namespace mutation or native authority here.
    """
    require(os.geteuid() == 0 and sys.platform == "linux", "R15_HOST_OWNER")
    uid, gid, stage_uid = _id(payload_uid), _id(payload_gid), _id(staging_uid)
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
        yield UnitInputs(token, uid, gid, runtime, models, source, net, mnt, os.getpid())


def unit_argv(inputs):
    """Fixed unit invocation; no caller-defined flags, shell or executable.

    Root coordinator retains inputs until unit disposition; source paths
    are the original pinned descriptors, not a second resolved staging path.
    Actual systemd/kernel support and independent effective policy checks
    are mandatory before progression. This is a configuration, not proof.
    """
    require(type(inputs) is UnitInputs and inputs.coordinator_pid == os.getpid(),
            "R15_COORDINATOR")
    token, uid, gid = _token(inputs.token), _id(inputs.uid), _id(inputs.gid)
    fds = (inputs.runtime_fd, inputs.models_fd, inputs.source_fd,
           inputs.host_net_fd, inputs.host_mount_fd)
    require(len(set(fds)) == 5 and all(type(fd) is int and fd > 2 for fd in fds),
            "R15_INPUT_FDS")
    for fd in fds:
        os.fstat(fd)
    def original(fd):
        return "/proc/%d/fd/%d" % (inputs.coordinator_pid, fd)
    properties = (
        "Delegate=cpu cpuset memory pids",
        "PrivateNetwork=yes", "PrivateDevices=yes", "DevicePolicy=closed",
        "ProtectSystem=strict", "ProtectHome=tmpfs", "PrivateTmp=no",
        "TemporaryFileSystem=/run:ro,size=16M,mode=0755 %s:rw,size=%d,mode=0700,uid=%d,gid=%d"
        % (SCRATCH, SCRATCH_BYTES, uid, gid),
        "BindReadOnlyPaths=%s:%s %s:%s %s:%s" % (
            original(inputs.runtime_fd), RUNTIME, original(inputs.models_fd), MODELS,
            original(inputs.source_fd), SOURCE),
        "InaccessiblePaths=-/tmp -/var/tmp",
        "NoNewPrivileges=yes", "RestrictSUIDSGID=yes",
        "RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6 AF_NETLINK",
        "KillMode=control-group", "SendSIGKILL=yes", "Restart=no",
        "RuntimeMaxSec=65s", "TimeoutStopSec=2s",
        "StandardInput=null", "StandardOutput=null", "StandardError=null",
    )
    # 65s outer systemd backstop is distinct from <=60s original child
    # final accounting. It cannot extend the payload's +50s stop deadline.
    return (SYSTEMD_RUN, "--system", "--wait", "--quiet",
            "--unit=forest-first-light-" + token + ".service", "--service-type=exec",
            *("--property=" + prop for prop in properties),
            "--", PYTHON, "-I", "-B", str(SUPERVISOR))


# No invocation entrypoint until the joint Spirit supervisor/admission
# seam is integrated. Do not execute the candidate unit command yet.
