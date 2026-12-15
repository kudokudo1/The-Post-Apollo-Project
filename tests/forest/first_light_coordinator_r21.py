"""R21 original external hosted coordinator preparation.

No CLI, workflow dispatch, account creation, native permission or final
grant. Exact reviewed source is exported from Git objects, not a dirty
checkout. One separately disposed staging run is required; never reuse
a prior artifact directory or activate a production service.
"""
from contextlib import contextmanager
from dataclasses import dataclass
import hashlib
import os
from pathlib import Path
import re
import select
import signal
import stat
import subprocess
import threading
import time

from first_light_hosted_r15 import (
    require, _base, _token, _id, stage_same_run, retain_unit_inputs,
    unit_argv, stage, UnitInputs,
)
from h14d_runtime_gate_r13 import _close_except
from first_light_result_r23 import read_sealed_result
from first_light_diagnostics_r25 import emit, reason, report_bytes

_SHA = re.compile(r"[0-9a-f]{40}\Z")
_NAME = re.compile(rb"[A-Za-z0-9_.-]{1,128}\Z")
MAX_OBJECT = 2 * 1024 * 1024
MAX_SOURCE = 16 * 1024 * 1024
MAX_FILES = 256
GIT = "/usr/bin/git"
SYSTEMCTL = "/usr/bin/systemctl"
STAGE_UID = 31000
PAYLOAD_UID = 31001
HOST_KEYS = ("RUNNER_ENVIRONMENT", "RUNNER_ARCH", "ImageOS", "ImageVersion",
             "GITHUB_ACTIONS", "GITHUB_EVENT_NAME", "GITHUB_RUN_ATTEMPT")


def _git_digest(kind, raw):
    return hashlib.sha1(kind.encode("ascii") + b" " +
                        str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()


def _checked_object(kind, oid, raw):
    require(type(oid) is str and _SHA.fullmatch(oid)
            and type(raw) is bytes and len(raw) <= MAX_OBJECT
            and _git_digest(kind, raw) == oid, "R21_SOURCE_OBJECT")
    return raw


def _tree(raw):
    """Parse Git's actual raw tree entries, with no shell/text filename split."""
    entries = {}
    while raw:
        head, sep, tail = raw.partition(b"\0")
        require(bool(sep) and len(tail) >= 20, "R21_TREE_FORMAT")
        mode, space, name = head.partition(b" ")
        require(space == b" " and mode in (b"40000", b"100644", b"100755",
                                           b"120000", b"160000")
                and name and b"/" not in name and name not in (b".", b"..")
                and name not in entries, "R21_TREE_ENTRY")
        entries[name] = (mode, tail[:20].hex())
        raw = tail[20:]
    return entries


def _source_entries(read, sha):
    """Find exact direct Python files via verified commit/tree/blob hashes."""
    commit = _checked_object("commit", sha, read("commit", sha))
    first = commit.split(b"\n", 1)[0]
    require(re.fullmatch(rb"tree [0-9a-f]{40}", first), "R21_SOURCE_COMMIT")
    root_oid = first[5:].decode("ascii")
    root = _tree(_checked_object("tree", root_oid, read("tree", root_oid)))
    result = {}
    total = 0
    for area in (b"scripts", b"tests"):
        mode, oid = root.get(area, (None, None))
        require(mode == b"40000", "R21_SOURCE_TREE")
        parent = _tree(_checked_object("tree", oid, read("tree", oid)))
        mode, oid = parent.get(b"forest", (None, None))
        require(mode == b"40000", "R21_SOURCE_TREE")
        forest = _tree(_checked_object("tree", oid, read("tree", oid)))
        for name, (mode, oid) in sorted(forest.items()):
            if not name.endswith(b".py"):
                continue
            require(mode == b"100644" and _NAME.fullmatch(name)
                    and len(result) < MAX_FILES, "R21_SOURCE_FILE")
            data = _checked_object("blob", oid, read("blob", oid))
            total += len(data)
            require(total <= MAX_SOURCE, "R21_SOURCE_LIMIT")
            result[(area + b"/forest/" + name).decode("ascii")] = data
    require(all(name in result for name in (
        "tests/forest/first_light_supervisor_r20.py",
        "tests/forest/first_light_hosted_r15.py",
        "scripts/forest/first_light_trial_host.py")), "R21_SOURCE_REQUIRED")
    return result


def _bounded_stdout(argv, *, cap, timeout, **options):
    """Collect only bounded bytes, not subprocess.run's unbounded PIPE."""
    deadline = time.monotonic() + timeout
    with subprocess.Popen(argv, stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            close_fds=True, **options) as proc:
        data = bytearray()
        try:
            while True:
                left = deadline - time.monotonic()
                require(left > 0 and bool(select.select(
                    [proc.stdout], [], [], left)[0]), "R22_COMMAND_TIMEOUT")
                chunk = os.read(proc.stdout.fileno(), min(65536, cap+1-len(data)))
                if not chunk:
                    break
                data.extend(chunk)
                require(len(data) <= cap, "R22_OUTPUT_LIMIT")
            require(proc.wait(timeout=max(0, deadline-time.monotonic())) == 0,
                    "R22_COMMAND_FAILED")
            return bytes(data)
        except BaseException:
            if proc.poll() is None:
                proc.kill()
            proc.wait(timeout=2)
            raise


def _read_git(checkout, *, reader_uid, reader_gid):
    # The runner checkout is not trusted as root configuration. Git executes
    # under its existing nonroot reader UID with a fixed clean environment;
    # only independently hash-verified object bytes cross back to root.
    require(isinstance(checkout, Path) and checkout.is_absolute()
            and not checkout.is_symlink()
            and checkout.stat().st_uid == reader_uid
            and reader_uid != 0 and reader_gid != 0
            and not (checkout / ".git").is_symlink()
            and (checkout / ".git").is_dir(), "R21_CHECKOUT")
    env = {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8",
           "HOME": "/nonexistent", "GIT_CONFIG_NOSYSTEM": "1",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_NO_REPLACE_OBJECTS": "1"}
    def read(kind, oid):
        require(kind in ("commit", "tree", "blob") and _SHA.fullmatch(oid),
                "R21_SOURCE_OBJECT")
        args = [GIT, "--no-replace-objects", "--git-dir=" + str(checkout / ".git"),
                "cat-file"]
        options = dict(env=env, cwd="/", user=reader_uid,
                       group=reader_gid, extra_groups=[])
        raw_size = _bounded_stdout(args + ["-s", oid], cap=9, timeout=5, **options)
        require(re.fullmatch(rb"[0-9]{1,8}\n", raw_size)
                and int(raw_size) <= MAX_OBJECT, "R21_SOURCE_LIMIT")
        data = _bounded_stdout(args + [kind, oid], cap=int(raw_size),
                               timeout=5, **options)
        require(len(data) == int(raw_size), "R21_SOURCE_OBJECT")
        return data
    return read


def export_source(base, checkout, *, reviewed_sha, reader_uid, reader_gid):
    """Export exclusively into the fresh private root-owned coordinator base."""
    require(os.geteuid() == 0 and _SHA.fullmatch(reviewed_sha)
            and base.stat().st_uid == 0
            and stat.S_IMODE(base.stat().st_mode) == 0o700
            and not base.is_symlink(), "R21_SOURCE_OWNER")
    files = _source_entries(_read_git(checkout, reader_uid=reader_uid,
                                     reader_gid=reader_gid), reviewed_sha)
    source = base / "source"
    source.mkdir(mode=0o755)
    for name, data in files.items():
        target = source / name
        target.parent.mkdir(parents=True, mode=0o755, exist_ok=True)
        fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL |
                     os.O_NOFOLLOW | os.O_CLOEXEC, 0o444)
        with os.fdopen(fd, "wb") as out:
            out.write(data)
            os.fchmod(out.fileno(), 0o444)
    for directory, _, _ in os.walk(source, topdown=False):
        os.chmod(directory, 0o555)
    return source


def _host_env(values):
    require(type(values) is dict and set(values) == set(HOST_KEYS)
            and all(type(v) is str for v in values.values())
            and values["RUNNER_ENVIRONMENT"] == "github-hosted"
            and values["RUNNER_ARCH"] == "X64"
            and values["ImageOS"] == "ubuntu24"
            and re.fullmatch(r"[0-9.]+", values["ImageVersion"])
            and values["GITHUB_ACTIONS"] == "true"
            and values["GITHUB_EVENT_NAME"] == "workflow_dispatch"
            and values["GITHUB_RUN_ATTEMPT"] == "1", "R21_HOST_SCOPE")
    return {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", **values}


def _uid_in_use(uid, *, exclude=()):
    # Dedicated UID must not be shared with another host process. This
    # inventory is a refusal check, not protection against hostile host root.
    for name in os.listdir("/proc"):
        if not name.isdecimal() or int(name) in exclude:
            continue
        try:
            raw = (Path("/proc") / name / "status").read_bytes()
        except FileNotFoundError:
            continue
        match = re.search(rb"^Uid:\s+([0-9]+)\s+([0-9]+)\s+([0-9]+)\s+([0-9]+)$",
                          raw, re.M)
        require(match is not None, "R21_UID_INVENTORY")
        if uid in map(int, match.groups()):
            return True
    return False


def _stage_child(directory, env, diagnostic_fd):
    os.setsid()
    # Enter before dropping privilege: the private root parent is 0700.
    os.chdir(directory)
    null = os.open("/dev/null", os.O_RDWR | os.O_CLOEXEC)
    try:
        for fd in (0, 1, 2):
            os.dup2(null, fd)
        os.dup2(diagnostic_fd, 2)
    finally:
        if null > 2:
            os.close(null)
    _close_except({0, 1, 2})
    os.setgroups([])
    os.setresgid(STAGE_UID, STAGE_UID, STAGE_UID)
    os.setresuid(STAGE_UID, STAGE_UID, STAGE_UID)
    os.environ.clear()
    os.environ.update(env)
    stage_same_run(Path("."))


def stage_original(base, metadata):
    """Run only one already separately authorized public artifact stage.

    Retain original PID until exit, group cancellation on timeout, and
    verify dedicated UID empty before ownership transfer. No stage retry.
    No CLI or workflow uses this candidate yet.
    """
    require(os.geteuid() == 0 and threading.active_count() == 1
            and not _uid_in_use(STAGE_UID) and not _uid_in_use(PAYLOAD_UID),
            "R21_STAGE_OWNER")
    env = _host_env(metadata)
    directory = base / "stage"
    directory.mkdir(mode=0o700)
    os.chown(directory, STAGE_UID, STAGE_UID)
    deadline = time.monotonic() + stage.TOTAL_SECONDS + 10
    diag_r, diag_w = os.pipe2(os.O_CLOEXEC | os.O_NONBLOCK)
    try:
        pid = os.fork()
    except BaseException:
        os.close(diag_r)
        os.close(diag_w)
        raise
    if pid == 0:
        os.close(diag_r)
        try:
            _stage_child(directory, env, diag_w)
            os._exit(0)
        except BaseException as exc:
            emit(reason(exc), failure=True)
            os._exit(2)
    os.close(diag_w)
    pidfd = None
    try:
        pidfd = os.pidfd_open(pid)
        require(bool(select.select([pidfd], [], [], max(0, deadline-time.monotonic()))[0]),
                "R21_STAGE_TIMEOUT")
        # Observe without reaping first so the original PID/PGID cannot be
        # reused while verifying its dedicated stage descendants.
        result = os.waitid(os.P_PID, pid, os.WEXITED | os.WNOWAIT)
        require(result.si_code == os.CLD_EXITED and result.si_status == 0
                and not _uid_in_use(STAGE_UID, exclude=(pid,)),
                "R21_STAGE_FAILED")
    except BaseException:
        # The unreaped leader still owns its PID. Never kill a foreign
        # process group. Unknown remaining stage occupancy forbids sealing.
        try:
            if os.getpgid(pid) == pid:
                os.killpg(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            if pidfd is not None:
                signal.pidfd_send_signal(pidfd, signal.SIGKILL)
            else:
                os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        raise
    finally:
        if pidfd is not None:
            os.close(pidfd)
        try:
            end = time.monotonic() + 2
            while True:
                waited, _ = os.waitpid(pid, os.WNOHANG)
                if waited == pid:
                    break
                require(time.monotonic() < end, "R21_STAGE_RETIREMENT_UNKNOWN")
                time.sleep(0.02)
            require(not _uid_in_use(STAGE_UID), "R21_STAGE_RETIREMENT_UNKNOWN")
            emit("STAGE_UID_EMPTY")
        except BaseException:
            emit("STAGE_RETIREMENT_UNKNOWN", failure=True)
            raise
        finally:
            try:
                report_bytes(os.read(diag_r, 8193))
            except OSError:
                emit("STAGE_DIAGNOSTIC_UNAVAILABLE", failure=True)
            finally:
                os.close(diag_r)


@contextmanager
def prepare_coordinator(*, token, reviewed_sha, checkout, reader_uid,
                        reader_gid, metadata):
    """Original fresh coordinator preparation, no actual unit invocation.

    Invocation requires separately approved actual-run disposition; source
    SHA identifies bytes, not permission. Retain original base on any
    uncertainty, never delete or retry automatically.
    """
    require(os.geteuid() == 0 and threading.active_count() == 1,
            "R21_COORDINATOR")
    _host_env(metadata)
    require(type(reviewed_sha) is str and _SHA.fullmatch(reviewed_sha),
            "R21_SOURCE_COMMIT")
    base = _base(_token(token))
    base.mkdir(mode=0o700)
    emit("SOURCE_EXPORT_BEGIN")
    export_source(base, checkout, reviewed_sha=reviewed_sha,
                  reader_uid=reader_uid, reader_gid=reader_gid)
    emit("SOURCE_EXPORT_DONE")
    emit("STAGE_BEGIN")
    stage_original(base, metadata)
    emit("INPUT_SEAL_BEGIN")
    with retain_unit_inputs(token, staging_uid=STAGE_UID,
                            payload_uid=PAYLOAD_UID, payload_gid=PAYLOAD_UID) as inputs:
        # Caller retains this context through original systemd unit terminal
        # disposition; no root-path fallback or second stage is permitted.
        emit("INPUT_SEAL_DONE")
        yield inputs, unit_argv(inputs)


# The external service launch is deliberately separate from preparation.
# No public dispatch/CLI calls this until the independently reviewed
# original disposition and complete Spirit root observer are connected.
_UNIT_FIELDS = ("Id", "LoadState", "ActiveState", "SubState",
                "Result", "ExecMainStatus", "ControlGroup", "InvocationID")
_UNIT_ENV = {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8"}
_UNIT_TIMEOUT = 75


def _check_unit(unit):
    require(type(unit) is str and re.fullmatch(
        r"forest-(?:local-)?first-light-[0-9a-f]{32}\.service", unit), "R22_UNIT")


def _unit_snapshot(unit):
    _check_unit(unit)
    argv = [SYSTEMCTL, "--system", "show", "--no-pager",
            *("--property=" + k for k in _UNIT_FIELDS), "--", unit]
    raw = _bounded_stdout(argv, cap=4096, timeout=3, env=_UNIT_ENV, cwd="/")
    fields = {}
    for line in raw.decode("ascii").splitlines():
        key, sep, value = line.partition("=")
        require(sep == "=" and key in _UNIT_FIELDS and key not in fields,
                "R22_UNIT_SNAPSHOT")
        fields[key] = value
    require(set(fields) == set(_UNIT_FIELDS) and fields["Id"] == unit,
            "R22_UNIT_SNAPSHOT")
    return fields


def _unit_absent(snapshot):
    return (snapshot["LoadState"] == "not-found"
            and snapshot["ActiveState"] == "inactive"
            and snapshot["SubState"] == "dead"
            and not snapshot["ControlGroup"]
            and snapshot["InvocationID"] in ("", "0"*32))


def _scope_absent(unit, *, fresh=False):
    # Fixed candidate scope only; no deletion or fallback adoption.
    _check_unit(unit)
    scope = Path("/sys/fs/cgroup/system.slice") / unit
    try:
        info = scope.lstat()
    except FileNotFoundError:
        return True
    require(stat.S_ISDIR(info.st_mode), "R22_UNIT_SCOPE")
    if fresh:
        return False
    events = (scope / "cgroup.events").read_text().splitlines()
    pids = (scope / "cgroup.procs").read_text().strip()
    return events.count("populated 0") == 1 and not pids


@dataclass(frozen=True, slots=True)
class UnitTerminal:
    exit_status: int
    unit_state: str
    empty_observed: bool
    # Process exit is not an inference receipt or authority.
    inference_verified: bool = False
    result: dict | None = None


def _unit_diagnostics(unit):
    # Fixed original unit journal; never relay arbitrary journal messages.
    try:
        raw = _bounded_stdout(["/usr/bin/journalctl", "--no-pager",
            "--output=cat", "--lines=64", "--unit="+unit],
            cap=8192, timeout=3, env=_UNIT_ENV, cwd="/")
        report_bytes(raw)
    except Exception:
        emit("UNIT_JOURNAL_UNAVAILABLE", failure=True)


def _invoke_original_unit(inputs):
    """Fixed original transient unit transport, no authority inferred.

    Internal use only AFTER separate original disposition; no caller or
    workflow currently invokes it. No arbitrary command or unit input.
    Keep the coordinator's original input context open throughout.
    Do not retry a refused launch, or report provider success from a
    systemd-run exit code. A lost/ambiguous unit remains a HOLD.
    """
    require(type(inputs) is UnitInputs and os.geteuid() == 0
            and inputs.coordinator_pid == os.getpid(),
            "R22_ORIGINAL_COORDINATOR")
    unit = "forest-first-light-" + _token(inputs.token) + ".service"
    return _invoke_unit(inputs, unit, lambda: unit_argv(inputs))


def invoke_local_unit(inputs, *, reviewed_sha, recipient_fd, coordinator_pidfd,
                      resource_profile=None):
    """Only the original local coordinator may launch and read this receipt."""
    from first_light_hosted_r15 import LocalUnitInputs, local_unit_argv
    from first_light_provider_r14 import LocalProviderPin
    from first_light_local_authority import verify_local_recipient
    from h14d_resource_witness import LOCAL_PROFILE, DEVELOPMENT_PROFILE
    require(resource_profile in (None, LOCAL_PROFILE, DEVELOPMENT_PROFILE), "R41_LOCAL_INPUT")
    profile_options = {"resource_profile": DEVELOPMENT_PROFILE} if resource_profile == DEVELOPMENT_PROFILE else {}
    require(type(inputs) is LocalUnitInputs and os.getresuid() == (0,0,0)
            and inputs.coordinator_pid == os.getpid() and inputs.disposition_fd is not None,
            "R22_ORIGINAL_COORDINATOR")
    pin = LocalProviderPin(inputs.manifest_digest, inputs.model_size)
    def current():
        verify_local_recipient(inputs.disposition_fd, token=inputs.token,
            reviewed_sha=reviewed_sha, local_pin=pin, uid=inputs.uid, gid=inputs.gid,
            recipient_fd=recipient_fd, coordinator_pidfd=coordinator_pidfd, **profile_options)
    current()
    unit = "forest-local-first-light-" + _token(inputs.token) + ".service"
    terminal = _invoke_unit(inputs, unit, lambda: local_unit_argv(inputs, reviewed_sha=reviewed_sha, **profile_options),
                            local_pin=pin, current=current)
    current()
    return terminal


def _invoke_unit(inputs, unit, build_argv, *, local_pin=None, current=None):
    emit("UNIT_PREFLIGHT_BEGIN")
    require(_unit_absent(_unit_snapshot(unit)) and _scope_absent(unit, fresh=True)
            and not _uid_in_use(inputs.uid), "R22_UNIT_NOT_FRESH")
    argv = build_argv()
    if current is not None:
        current()
    emit("UNIT_LAUNCH_BEGIN")
    proc = subprocess.Popen(argv, stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        env=_UNIT_ENV, cwd="/", close_fds=True)
    try:
        status = proc.wait(timeout=_UNIT_TIMEOUT)
    except BaseException:
        # The systemd unit's independent 65s/2s stop bounds remain.
        # Killing the CLI is not evidence that the service retired.
        if proc.poll() is None:
            proc.kill()
        proc.wait(timeout=2)
        emit("UNIT_RETIREMENT_UNKNOWN", failure=True)
        raise
    finally:
        _unit_diagnostics(unit)
    terminal = _unit_snapshot(unit)
    absent = _unit_absent(terminal)
    retained = (terminal["LoadState"] == "loaded"
                and terminal["ActiveState"] in ("inactive", "failed")
                and terminal["SubState"] in ("dead", "failed")
                and re.fullmatch(r"[0-9a-f]{32}", terminal["InvocationID"])
                and terminal["InvocationID"] != "0"*32
                and terminal["ControlGroup"] in ("", "/system.slice/" + unit))
    require((absent or retained) and _scope_absent(unit)
            and not _uid_in_use(inputs.uid), "R22_UNIT_RETIREMENT_UNKNOWN")
    emit("UNIT_EMPTY")
    require(status >= 0, "R22_UNIT_EXIT_UNKNOWN")
    if status == 0:
        # No successful service exit without the original sealed receipt.
        if local_pin is None:
            result = read_sealed_result(inputs.result_fd, token=inputs.token)
        else:
            from first_light_result_r23 import read_local_sealed_result
            current()
            result = read_local_sealed_result(inputs.result_fd, token=inputs.token,
                                              local_pin=local_pin)
        return UnitTerminal(status, "ABSENT" if absent else "TERMINAL_RETAINED",
                            True, True, result)
    emit("R25_UNIT_EXEC_FAILED", failure=True)
    return UnitTerminal(status, "ABSENT" if absent else "TERMINAL_RETAINED", True)
