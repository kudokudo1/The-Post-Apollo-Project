"""R20 fixed unit-side original supervisor startup.

Only the reviewed hosted coordinator may invoke the unit. Arguments locate
original retained handles, not operator authority. Missing R24 disposition
or independent Spirit observers refuses before release.
No shell, generic commands, provider fallback or acquisition.
"""
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass
import os
from pathlib import Path
import re
import select
import stat
import sys
import threading
import time

# -I deliberately excludes the script directory. Only this exact reviewed
# readonly source view is added by the actual unit entrypoint.
if __name__ == "__main__":
    fixed = Path("/run/forest-first-light/source/tests/forest")
    if Path(__file__) != fixed / "first_light_supervisor_r20.py":
        raise SystemExit(2)
    sys.path.insert(0, str(fixed))

from first_light_hosted_r15 import (require, _token, _id, _identity,
                                    drop_payload_credentials, SOURCE)
from first_light_root_r19 import ROOT_VIEW, enter_payload_root
from first_light_provider_r14 import RUNTIME, MODELS, SCRATCH, LocalProviderPin
from first_light_result_r23 import (run_and_record, verify_result_fd,
    read_retired_payload, seal_result, run_local_and_record,
    verify_local_result_fd, read_local_retired_payload, seal_local_result)
from h14d_runtime_gate_r13 import (GatedOriginal, prepare_supervisor_parent,
    observe_prefix, OriginalWatchdog, retire_original, monitor_original)
from h14d_resource_witness import (prepare_retained_trial, preflight_outer,
    LOCAL_PROFILE, DEVELOPMENT_PROFILE, LOCAL_PROFILES)
from first_light_diagnostics_r25 import emit, reason
from h14d_gated_isolation import (verify_gated_isolation,
    verify_immutable_inputs, observe_effective_device_policy)


@dataclass(frozen=True, slots=True)
class UnitOriginal:
    token: str
    uid: int
    gid: int
    coordinator_pid: int
    coordinator_pidfd: int
    runtime_fd: int
    models_fd: int
    source_fd: int
    host_net_fd: int
    host_mount_fd: int
    root_fd: int
    result_fd: int
    disposition_fd: int | None = None

    def check_live(self):
        require(not select.select([self.coordinator_pidfd], [], [], 0)[0],
                "R20_COORDINATOR_LOST")


@dataclass(frozen=True, slots=True)
class LocalUnitOriginal(UnitOriginal):
    reviewed_sha: str = ""
    local_pin: LocalProviderPin | None = None
    resource_profile: str = LOCAL_PROFILE

    def check_live(self):
        UnitOriginal.check_live(self)
        self.read_authority()

    def read_authority(self):
        from first_light_local_authority import read_local_disposition
        require(self.disposition_fd is not None
                and type(self.local_pin) is LocalProviderPin
                and type(self.resource_profile) is str and self.resource_profile in LOCAL_PROFILES,
                "R40_LOCAL_AUTHORITY_HOLD")
        return read_local_disposition(self.disposition_fd, token=self.token,
            reviewed_sha=self.reviewed_sha, local_pin=self.local_pin,
            uid=self.uid, gid=self.gid, coordinator_pid=self.coordinator_pid,
            coordinator_pidfd=self.coordinator_pidfd,
            **({"resource_profile": DEVELOPMENT_PROFILE}
               if self.resource_profile == DEVELOPMENT_PROFILE else {}))


class LocalGrantPolicy:
    """Join independent Spirit readbacks to the exact local original."""
    def __init__(self, original, inp, device_profile):
        require(type(original) is GatedOriginal and os.geteuid() == 0
                and original.phase == "SETUP_COMPLETE"
                and type(inp) is LocalUnitOriginal
                and original._resource_profile == inp.resource_profile
                and inp.resource_profile in LOCAL_PROFILES, "R40_LOCAL_GRANT_POLICY")
        self.original, self.inp = original, inp
        self.runtime_fd = inp.runtime_fd
        self.device_profile = device_profile
        self.disposition = inp.read_authority()
        self._identity = _identity(inp.disposition_fd)
        self._arm_checked = False

    def check_live(self):
        self.original._owner()
        self.inp.check_live()
        require(_identity(self.inp.disposition_fd) == self._identity
                and self.inp.read_authority() == self.disposition,
                "R40_LOCAL_DISPOSITION_CHANGED")

    def verify_before_arm(self):
        require(not self._arm_checked and self.original.phase == "SETUP_COMPLETE",
                "R24_ARM_POLICY")
        self.check_live()
        from h14d_gated_isolation import verify_local_restricted_root
        i = self.inp
        verify_local_restricted_root(self.original, root_fd=i.root_fd,
            host_mount_fd=i.host_mount_fd, runtime_fd=i.runtime_fd,
            models_fd=i.models_fd, source_fd=i.source_fd, uid=i.uid, gid=i.gid)
        self.check_live()
        require(time.monotonic_ns() < self.original.prefix_ns, "R24_PREFIX_EXPIRED")
        self._arm_checked = True

    def verify_before_post(self):
        require(self._arm_checked and self.original.phase == "RELEASE_SPENT",
                "R24_POST_POLICY")
        self.check_live()
        from h14d_gated_isolation import verify_local_current_post_isolation
        i = self.inp
        verify_local_current_post_isolation(self.original, root_fd=i.root_fd,
            host_net_fd=i.host_net_fd, host_mount_fd=i.host_mount_fd,
            runtime_fd=i.runtime_fd, models_fd=i.models_fd, source_fd=i.source_fd,
            uid=i.uid, gid=i.gid, device_profile=self.device_profile)
        self.check_live()
        require(time.monotonic_ns() < self.original.stop_ns, "R24_POST_EXPIRED")


def _decimal(value):
    require(type(value) is str and re.fullmatch(r"[1-9][0-9]{0,9}", value),
            "R20_ORIGINAL_ARGUMENTS")
    return int(value)


def _args(argv):
    require(len(argv) in (11, 12), "R20_ORIGINAL_ARGUMENTS")
    token = _token(argv[0])
    uid, gid = _id(_decimal(argv[1])), _id(_decimal(argv[2]))
    pid = _decimal(argv[3])
    fds = tuple(map(_decimal, argv[4:]))
    require(pid > 1 and pid != os.getpid() and len(set(fds)) == len(fds)
            and all(fd > 2 for fd in fds), "R20_ORIGINAL_ARGUMENTS")
    return token, uid, gid, pid, fds


@contextmanager
def retain_original_handles(argv):
    with _retain_handles(argv) as inp:
        yield inp


@contextmanager
def retain_local_original_handles(argv, *, reviewed_sha, local_pin,
                                  resource_profile=LOCAL_PROFILE):
    """Local-only coordinator handle intake, never a hosted disposition."""
    require(type(reviewed_sha) is str and re.fullmatch(r"[0-9a-f]{40}", reviewed_sha)
            and type(local_pin) is LocalProviderPin and len(argv) == 12
            and resource_profile in LOCAL_PROFILES,
            "R40_LOCAL_AUTHORITY_HOLD")
    with _retain_handles(argv, local=(reviewed_sha, local_pin, resource_profile)) as inp:
        yield inp


@contextmanager
def _retain_handles(argv, *, local=None):
    """Reopen only the original external coordinator's pinned descriptors.

    PID and FD numbers locate custody; actual identities are compared to
    mounted views and original namespace links. Coordinator must stay live.
    The root-owned reviewed launcher remains a prerequisite, not a token
    inferred from argv. No path or action supplied by a prompt.
    """
    require(sys.platform == "linux" and os.getresuid() == (0, 0, 0),
            "R20_SUPERVISOR")
    token, uid, gid, pid, fds = _args(argv)
    with ExitStack() as stack:
        def keep(path, flags):
            fd = os.open(path, flags | os.O_CLOEXEC)
            stack.callback(os.close, fd)
            return fd
        pidfd = os.pidfd_open(pid)
        stack.callback(os.close, pidfd)
        require(not select.select([pidfd], [], [], 0)[0], "R20_COORDINATOR_LOST")
        proc = Path("/proc") / str(pid)
        require(proc.stat().st_uid == 0, "R20_COORDINATOR_OWNER")
        original = []
        for index, number in enumerate(fds):
            path = proc / "fd" / str(number)
            if index in (3, 4):
                kind = "net" if index == 3 else "mnt"
                require(re.fullmatch(kind + r":\[[0-9]+\]", os.readlink(path)),
                        "R20_NAMESPACE_HANDLE")
                fd = keep(path, os.O_RDONLY)
            elif index == 6:
                fd = keep(path, os.O_RDWR)
                verifier = verify_result_fd if local is None else verify_local_result_fd
                verifier(fd, fresh=True)
            elif index == 7:
                fd = keep(path, os.O_RDONLY)
                if local is None:
                    from first_light_authority_r24 import read_disposition
                    read_disposition(fd, token=token)
            else:
                fd = keep(path, os.O_RDONLY | os.O_DIRECTORY)
                require(os.fstat(fd).st_uid == 0, "R20_INPUT_OWNER")
            original.append(fd)
        if local is None:
            inp = UnitOriginal(token, uid, gid, pid, pidfd, *original)
        else:
            inp = LocalUnitOriginal(token, uid, gid, pid, pidfd, *original,
                                    reviewed_sha=local[0], local_pin=local[1],
                                    resource_profile=local[2])
            inp.check_live()
        for path, fd in ((RUNTIME, inp.runtime_fd), (MODELS, inp.models_fd),
                         (SOURCE, inp.source_fd), (ROOT_VIEW, inp.root_fd)):
            mounted = keep(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
            require(_identity(mounted) == _identity(fd)
                    and os.fstatvfs(mounted).f_flag & os.ST_RDONLY,
                    "R20_MOUNT_IDENTITY")
        inp.check_live()
        yield inp
        inp.check_live()


def _selected_cpus():
    available = sorted(os.sched_getaffinity(0))
    require(len(available) >= 4, "R20_CPU_SELECTION")
    return tuple(available[:2])


def _child_setup(inp, *, supervisor_pid, root_identity):
    # Capture only scalar configuration; no inherited root/host FD is
    # available inside the original child after R13 descriptor sanitization.
    enter_payload_root(supervisor_pid=supervisor_pid, expected_root=root_identity)
    drop_payload_credentials(uid=inp.uid, gid=inp.gid, supervisor_pid=supervisor_pid)
    # B2 inherits no ambient unit secrets or host temporary path. No file is
    # created before the original provider preflight checks empty scratch.
    os.environ.clear()
    os.environ.update({"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8",
                       "HOME": str(SCRATCH), "TMPDIR": str(SCRATCH)})


def prepare_original(inp):
    """Join actual existing startup operations in one retained lifetime.

    Never opens progression before independent restricted-root verification
    and original execution disposition. All failure/hold paths retain
    original retirement custody; no automatic retry.
    """
    require(type(inp) is UnitOriginal and threading.active_count() == 1,
            "R20_SUPERVISOR")
    return _prepare_original(inp, local=False)


def prepare_local_original(inp):
    """Full local original supervisor, only for the reviewed root coordinator."""
    require(type(inp) is LocalUnitOriginal and threading.active_count() == 1
            and inp.disposition_fd is not None and inp.resource_profile in LOCAL_PROFILES,
            "R40_LOCAL_AUTHORITY_HOLD")
    return _prepare_original(inp, local=True)


def _prepare_original(inp, *, local):
    inp.check_live()
    selected = _selected_cpus()
    supervisor_pid = os.getpid()
    root_identity = _identity(inp.root_fd)
    unit = ("forest-local-first-light-" if local else "forest-first-light-") + inp.token + ".service"
    profile = {"profile": inp.resource_profile} if local else {}
    child_profile = {"resource_profile": inp.resource_profile} if local else {}
    def run(fd, deadline):
        if local:
            run_local_and_record(deadline_ns=deadline, control_fd=fd,
                original_token=inp.token, local_pin=inp.local_pin)
        else:
            run_and_record(deadline_ns=deadline, control_fd=fd, original_token=inp.token)
    if local and inp.resource_profile == DEVELOPMENT_PROFILE:
        emit("DEVELOPMENT_PRESSURE_OBSERVE_ONLY")
    emit("RESOURCE_SETUP_BEGIN")
    with prepare_supervisor_parent(unit, **profile) as parent:
        emit("RESOURCE_PARENT_READY")
        with prepare_retained_trial(parent, selected=selected, **profile) as trial:
            emit("RESOURCE_TRIAL_READY")
            parent_sample, baseline = parent.sample(), trial.outer.sample()
            emit("RESOURCE_BASELINE_SAMPLED")
            preflight_outer(parent_sample, baseline, selected=selected,
                now_ns=time.monotonic_ns(), expected_leaf=trial.outer.expected[-1], **profile)
            emit("RESOURCE_PREFLIGHT_VERIFIED")
            child = GatedOriginal(
                setup=lambda: _child_setup(inp, supervisor_pid=supervisor_pid,
                                           root_identity=root_identity),
                run=run, admission_socket=True, hosted_deadline=True, **child_profile)
            child.hosted_diagnostic = True
            monitor_started = False
            try:
                emit("CHILD_PLACEMENT_BEGIN")
                child.place_and_setup(trial.inner)
                emit("CHILD_SETUP_DONE")
                OriginalWatchdog(child, trial)
                emit("WATCHDOG_ARMED")
                first = observe_prefix(child, parent, trial, parent_sample, baseline,
                                       selected=selected)
                emit("HEART_PREFIX_VERIFIED")
                verify_gated_isolation(child, uid=inp.uid, gid=inp.gid,
                                       host_net_fd=inp.host_net_fd)
                emit("SPIRIT_GATE_VERIFIED")
                verify_immutable_inputs(child, host_mount_fd=inp.host_mount_fd,
                    runtime_fd=inp.runtime_fd, models_fd=inp.models_fd,
                    source_fd=inp.source_fd, uid=inp.uid, gid=inp.gid,
                    runtime_path=str(RUNTIME), models_path=str(MODELS))
                emit("IMMUTABLE_INPUTS_VERIFIED")
                device_profile = observe_effective_device_policy(child)
                emit("DEVICE_POLICY_VERIFIED")
                inp.check_live()
                require(inp.disposition_fd is not None,
                        "R20_ROOT_AND_ORIGINAL_AUTHORITY_HOLD")
                from first_light_authority_r24 import HostedGrantPolicy
                from first_light_supervisor_r17 import (
                    OriginalAdmissionExchange, HostedAdmissionMonitor,
                    LocalOriginalAdmissionExchange, LocalAdmissionMonitor)
                policy_type = LocalGrantPolicy if local else HostedGrantPolicy
                exchange_type = LocalOriginalAdmissionExchange if local else OriginalAdmissionExchange
                monitor_type = LocalAdmissionMonitor if local else HostedAdmissionMonitor
                policy = policy_type(child, inp, device_profile)
                policy.verify_before_arm()
                emit("RESTRICTED_ROOT_VERIFIED")
                with retain_original_scratch(child, inp) as scratch_fd:
                    exchange = exchange_type(child, token=inp.token,
                        uid=inp.uid, gid=inp.gid)
                    exchange.queue_arm()
                    monitor = monitor_type(exchange, trial,
                        runtime_fd=inp.runtime_fd, grant_policy=policy)
                    child.release()
                    monitor_started = True
                    emit("CHILD_RELEASED")
                    audit = monitor_original(child, trial, parent_sample, baseline,
                        first, selected=selected, cancelled=threading.Event(),
                        admission=monitor)
                    emit("CHILD_EMPTY")
                    if local:
                        result = finish_local_original(inp, child, trial, exchange, scratch_fd, audit)
                    else:
                        result = finish_original(inp, child, trial, exchange, scratch_fd, audit)
                    emit("RESULT_SEALED")
                    return result
            finally:
                # monitor_original owns retirement after entry; a second
                # watchdog finish would corrupt the original terminal evidence.
                if not monitor_started:
                    retire_original(child, trial)


@contextmanager
def retain_original_scratch(child, inp):
    """Retain the original empty scratch across release and terminal read."""
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
    with ExitStack() as stack:
        parent_fd = os.open(SCRATCH, flags)
        stack.callback(os.close, parent_fd)
        actual = os.open("/proc/%d/root%s" % (child.pid, SCRATCH), flags)
        stack.callback(os.close, actual)
        st = os.fstat(parent_fd)
        require(_identity(parent_fd) == _identity(actual)
                and st.st_uid == inp.uid and st.st_gid == inp.gid
                and stat.S_IMODE(st.st_mode) == 0o700
                and not os.listdir(parent_fd),
                "R24_SCRATCH_IDENTITY")
        yield parent_fd


def finish_original(inp, child, trial, exchange, scratch_fd, audit):
    """Publish only after successful original monitor/retirement, never on HOLD."""
    inp.check_live()
    require(exchange.original is child and child.inner is trial.inner,
            "R23_ORIGINAL_SCOPE")
    result = read_retired_payload(exchange, trial, scratch_fd, audit)
    seal_result(inp.result_fd, result)
    inp.check_live()
    return result


def finish_local_original(inp, child, trial, exchange, scratch_fd, audit):
    require(type(inp) is LocalUnitOriginal and exchange.original is child
            and child.inner is trial.inner, "R23_ORIGINAL_SCOPE")
    inp.check_live()
    result = read_local_retired_payload(exchange, trial, scratch_fd, audit,
                                        local_pin=inp.local_pin, resource_profile=inp.resource_profile)
    inp.check_live()
    seal_local_result(inp.result_fd, result, local_pin=inp.local_pin)
    inp.check_live()
    return result


def main(argv):
    emit("SUPERVISOR_HANDLES_BEGIN")
    with retain_original_handles(argv) as inp:
        emit("SUPERVISOR_HANDLES_DONE")
        prepare_original(inp)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except Exception as exc:
        emit(reason(exc), failure=True)
        raise SystemExit(2)
