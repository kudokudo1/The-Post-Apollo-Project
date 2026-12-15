"""Spirit local fixed-public disposition and original caller custody.

Trusted reviewed root coordinator only. This is not a privileged launcher,
authentication mechanism, UI grant or executable entrypoint. The launcher
must authenticate the explicit local operator invocation and verify source
before minting; root is the trust boundary, not an environment variable.
No arbitrary prompt, recipient path, network, model launch or grant here.
"""
import fcntl
import json
import os
import re
import select
import stat

from first_light_hosted_r15 import require, _token, _id
from first_light_provider_r14 import LocalProviderPin
from first_light_result_r23 import _local_fields
from h14d_resource_witness import LOCAL_PROFILE, DEVELOPMENT_PROFILE, LOCAL_PROFILES

DISPOSITION = "ONE_FIXED_PUBLIC_LOCAL_CHERRY"
DEVELOPMENT_DISPOSITION = "ONE_FIXED_PUBLIC_LOCAL_CHERRY_DEVELOPMENT"
_NAME = "forest-cherry-local-disposition"
_SEALS = (fcntl.F_SEAL_WRITE | fcntl.F_SEAL_GROW |
          fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_SEAL)
_MAX = 2048


def _root():
    require(os.getresuid() == (0, 0, 0), "SPIRIT_LOCAL_COORDINATOR")


def _read(path, cap):
    with open(path, "rb") as source:
        raw = source.read(cap + 1)
    require(0 < len(raw) <= cap, "SPIRIT_LOCAL_READ")
    return raw


def _boot():
    raw = _read("/proc/sys/kernel/random/boot_id", 64).strip()
    require(re.fullmatch(rb"[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}", raw),
            "SPIRIT_LOCAL_BOOT")
    return raw.decode("ascii")


def _process(raw, pid):
    # proc stat comm may contain spaces or parentheses. The final closing
    # parenthesis precedes the fixed numeric fields.
    prefix, sep, tail = raw.rpartition(b") ")
    require(bool(sep) and prefix.startswith(str(pid).encode() + b" ("),
            "SPIRIT_LOCAL_PROCESS")
    fields = tail.split()
    require(len(fields) >= 20 and all(re.fullmatch(rb"-?[0-9]+", fields[i])
                for i in (2, 3, 4, 5, 19)), "SPIRIT_LOCAL_PROCESS")
    pgrp, session, tty, foreground, start = (int(fields[i])
                                            for i in (2, 3, 4, 5, 19))
    require(pgrp > 0 and session > 0 and tty != 0 and foreground == pgrp
            and start > 0 and fields[0] not in (b"Z", b"X", b"x"),
            "SPIRIT_LOCAL_CALLER_CURRENT")
    # Linux proc tty_nr uses new_encode_dev, including high minor bits.
    value = tty & 0xffffffff
    device = os.makedev((value >> 8) & 0xfff,
                        (value & 0xff) | ((value >> 12) & 0xfff00))
    return {"pgrp": pgrp, "session": session, "tty_rdev": device,
            "start_ticks": start}


def _recipient(pid, fd):
    require(type(pid) is int and pid > 1 and type(fd) is int and fd > 2,
            "SPIRIT_LOCAL_CALLER")
    proc = "/proc/%d" % pid
    state = _process(_read(proc + "/stat", 4096), pid)
    info = os.stat(proc + "/fd/%d" % fd)
    require(stat.S_ISCHR(info.st_mode) and info.st_rdev == state["tty_rdev"],
            "SPIRIT_LOCAL_TTY")
    return dict(state, fd=fd, device=info.st_dev, inode=info.st_ino)


def _direct_recipient(fd):
    require(not os.get_inheritable(fd) and os.isatty(fd),
            "SPIRIT_LOCAL_TTY")
    state = _recipient(os.getpid(), fd)
    require(os.tcgetpgrp(fd) == state["pgrp"] == os.getpgrp()
            and os.getsid(0) == state["session"], "SPIRIT_LOCAL_CALLER_CURRENT")
    return state


def _coordinator(pid, pidfd):
    require(type(pid) is int and pid > 1 and type(pidfd) is int and pidfd > 2
            and not os.get_inheritable(pidfd)
            and not select.select([pidfd], [], [], 0)[0],
            "SPIRIT_LOCAL_COORDINATOR_LOST")
    raw = _read("/proc/self/fdinfo/%d" % pidfd, 4096)
    from h14d_gated_isolation import _fields
    fields = _fields(raw, (b"Pid", b"NSpid"))
    expected = str(pid).encode("ascii")
    require(fields[b"Pid"] == expected and fields[b"NSpid"].split() == [expected],
            "SPIRIT_LOCAL_COORDINATOR_LOST")
    status = _read("/proc/%d/status" % pid, 65536)
    require(_fields(status, (b"Uid",))[b"Uid"].split() == [b"0"] * 4,
            "SPIRIT_LOCAL_COORDINATOR")


def _binding(token, reviewed_sha, local_pin, uid, gid, coordinator_pid, *,
             resource_profile=LOCAL_PROFILE):
    require(type(reviewed_sha) is str and re.fullmatch(r"[0-9a-f]{40}", reviewed_sha)
            and type(local_pin) is LocalProviderPin
            and type(coordinator_pid) is int and coordinator_pid > 1,
            "SPIRIT_LOCAL_BINDING")
    require(type(resource_profile) is str and resource_profile in LOCAL_PROFILES,
            "SPIRIT_LOCAL_BINDING")
    return dict(_local_fields(local_pin), token=_token(token),
                reviewed_sha=reviewed_sha, uid=_id(uid), gid=_id(gid),
                coordinator_pid=coordinator_pid, boot_id=_boot(),
                disposition=(DEVELOPMENT_DISPOSITION if resource_profile == DEVELOPMENT_PROFILE
                             else DISPOSITION), resource_profile=resource_profile)


def _encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=True).encode("ascii")


def _decode(raw):
    require(type(raw) is bytes and 0 < len(raw) <= _MAX,
            "SPIRIT_LOCAL_DISPOSITION_SIZE")
    def pairs(items):
        value = dict(items)
        require(len(value) == len(items), "SPIRIT_LOCAL_DISPOSITION_ENCODING")
        return value
    value = json.loads(raw.decode("ascii"), object_pairs_hook=pairs)
    require(type(value) is dict and raw == _encode(value),
            "SPIRIT_LOCAL_DISPOSITION_ENCODING")
    return value


def new_local_disposition(token, *, reviewed_sha, local_pin, uid, gid,
                          recipient_fd, coordinator_pidfd, resource_profile=LOCAL_PROFILE):
    """Called only after trusted local operator/source verification.

    recipient_fd is a retained CLOEXEC duplicate of the actual controlling
    terminal (e.g. original terminal stdout), not /dev/tty's alias node.
    Root launcher must preserve it exclusively and never transfer it to
    the payload. The passed pidfd must identify this original coordinator.
    No SUDO_UID, environment approval, arbitrary recipient or hosted token.
    """
    _root()
    pid = os.getpid()
    _coordinator(pid, coordinator_pidfd)
    value = _binding(token, reviewed_sha, local_pin, uid, gid, pid,
                     resource_profile=resource_profile)
    value["recipient"] = _direct_recipient(recipient_fd)
    raw = _encode(value)
    require(len(raw) <= _MAX, "SPIRIT_LOCAL_DISPOSITION_SIZE")
    fd = os.memfd_create(_NAME, os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
    try:
        os.fchmod(fd, 0o600)
        require(os.write(fd, raw) == len(raw), "SPIRIT_LOCAL_DISPOSITION_WRITE")
        fcntl.fcntl(fd, fcntl.F_ADD_SEALS, _SEALS)
        read_local_disposition(fd, token=token, reviewed_sha=reviewed_sha,
            local_pin=local_pin, uid=uid, gid=gid, coordinator_pid=pid,
            coordinator_pidfd=coordinator_pidfd, resource_profile=resource_profile)
        return fd
    except BaseException:
        os.close(fd)
        raise


def read_local_disposition(fd, *, token, reviewed_sha, local_pin, uid, gid,
                           coordinator_pid, coordinator_pidfd, resource_profile=LOCAL_PROFILE):
    """Supervisor readback before ARM/POST; no recipient FD opened here.

    The supervisor independently pins coordinator pidfd and inputs. The
    caller remains current only while its exact foreground tty and original
    process identity are retained. Do not infer permission from record alone.
    """
    _root()
    require(type(fd) is int and fd > 2, "SPIRIT_LOCAL_DISPOSITION_HANDLE")
    info = os.fstat(fd)
    require(stat.S_ISREG(info.st_mode) and info.st_uid == 0 and info.st_nlink == 0
            and stat.S_IMODE(info.st_mode) == 0o600 and not os.get_inheritable(fd)
            and os.readlink("/proc/self/fd/%d" % fd) ==
                "/memfd:" + _NAME + " (deleted)"
            and fcntl.fcntl(fd, fcntl.F_GET_SEALS) == _SEALS
            and 0 < info.st_size <= _MAX, "SPIRIT_LOCAL_DISPOSITION_HANDLE")
    raw = os.pread(fd, _MAX + 1, 0)
    require(len(raw) == info.st_size, "SPIRIT_LOCAL_DISPOSITION_SIZE")
    value = _decode(raw)
    _coordinator(coordinator_pid, coordinator_pidfd)
    expected = _binding(token, reviewed_sha, local_pin, uid, gid, coordinator_pid,
                        resource_profile=resource_profile)
    require(set(value) == set(expected) | {"recipient"} and
            all(type(value[k]) is type(v) and value[k] == v for k, v in expected.items()),
            "SPIRIT_LOCAL_BINDING")
    recipient = value["recipient"]
    require(type(recipient) is dict and type(recipient.get("fd")) is int,
            "SPIRIT_LOCAL_TTY")
    current = _recipient(coordinator_pid, recipient["fd"])
    require(_encode(current) == _encode(recipient), "SPIRIT_LOCAL_CALLER_CHANGED")
    _coordinator(coordinator_pid, coordinator_pidfd)
    return value


def verify_local_recipient(fd, *, token, reviewed_sha, local_pin, uid, gid,
                            recipient_fd, coordinator_pidfd, resource_profile=LOCAL_PROFILE):
    """Final coordinator-only recheck before delivering a sealed result.

    Runtime separately verifies original grant, result, terminal empty,
    and Heart audit, and writes only to this exact retained recipient_fd.
    A failed check must never redirect to another terminal or UI.
    """
    value = read_local_disposition(fd, token=token, reviewed_sha=reviewed_sha,
        local_pin=local_pin, uid=uid, gid=gid, coordinator_pid=os.getpid(),
        coordinator_pidfd=coordinator_pidfd, resource_profile=resource_profile)
    require(_encode(value["recipient"]) == _encode(_direct_recipient(recipient_fd)),
            "SPIRIT_LOCAL_CALLER_CHANGED")
