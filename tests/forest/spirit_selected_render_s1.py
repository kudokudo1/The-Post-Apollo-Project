"""Offline Spirit S1/S2 selected AMD render-policy verifier.

Extends the existing exact CPU-only grammar without changing First Light.
No BPF load, device open, provider launch, authorization or VRAM limit.
A render-only profile explicitly does not qualify ROCm/KFD or CUDA.
"""
import struct
import os
import stat
import select
import re
import time
from contextlib import contextmanager, ExitStack
from dataclasses import dataclass

import heart_drm_client_h4b as heart
import h14d_gated_isolation as spirit
from h14d_resource_witness import require

_WORD = struct.Struct("<BBhi")


def selected_render_identity(original, current):
    """Bind two Heart-selected samples, not provider identity or permission."""
    heart._validate_device_snapshot(original)
    heart._validate_device_snapshot(current)
    require((original.boot, original.device, original.render_minor,
             original.total_bytes) ==
            (current.boot, current.device, current.render_minor,
             current.total_bytes), "SPIRIT_SELECTED_RENDER_CHANGED")
    require(original.ended_ns <= current.started_ns and
            current.ended_ns - original.started_ns <= heart.MAX_WINDOW_NS,
            "SPIRIT_SELECTED_RENDER_STALE")
    return original.boot, original.device, 226, original.render_minor


def verify_selected_render_program(data, original, current):
    """Recognize exact headless allowlist plus one selected DRM r/w rule.

    Preserve all original CPU-only grammar checks by removing exactly the
    selected rule and adjusting the verified success jumps. No policy is
    installed. The caller must independently acquire effective translated
    instructions, establish immutable attachment custody and verify mounts,
    descriptors, credentials, provider/runner identity and lifecycle.
    """
    identity = selected_render_identity(original, current)
    return _verify_selected_render_rules(data, identity)


def _verify_selected_render_rules(data, identity):
    major, minor = identity[2:]
    require(type(data) is bytes and len(data) == (6 + 7 * 6 + 4) * _WORD.size,
            "SPIRIT_SELECTED_RENDER_SHAPE")
    words = list(_WORD.iter_unpack(data))
    end = len(words) - 4
    positions = [i for i in range(6, end, 7)
                 if words[i + 4][3] == major]
    require(len(positions) == 1, "SPIRIT_SELECTED_RENDER_RULE_COUNT")
    pos = positions[0]
    insn = spirit._insn
    expected = [insn(0xbc, 1, 3), insn(0x54, 1, immediate=6),
                insn(0x5d, 1, 3, 4),
                insn(0x55, 2, offset=3, immediate=2),
                insn(0x55, 4, offset=2, immediate=major),
                insn(0x55, 5, offset=1, immediate=minor),
                insn(0x05, offset=len(words)-2-(pos+6)-1)]
    require(words[pos:pos+7] == expected, "SPIRIT_SELECTED_RENDER_RULE")
    # Every rule must already target the same fixed ALLOW footer. Only
    # earlier jumps cross the removed rule and need normalization.
    for i in range(6, end, 7):
        if i == pos:
            continue
        j = i + 6
        require(words[j] == insn(0x05, offset=len(words)-2-j-1),
                "SPIRIT_SELECTED_RENDER_JUMP")
        if i < pos:
            words[j] = insn(0x05, offset=words[j][2]-7)
    del words[pos:pos+7]
    spirit._verify_headless_device_program(b"".join(_WORD.pack(*w) for w in words))
    return identity


@dataclass(frozen=True, slots=True)
class RenderNodePin:
    """Internal metadata handle; valid only inside the retaining context."""
    original: heart.DeviceSnapshot
    identity: tuple
    fd: int
    node: tuple

    @property
    def name(self):
        return "renderD" + str(self.identity[3])


def _node_reference(info, identity):
    require(stat.S_ISCHR(info.st_mode) and
            (os.major(info.st_rdev), os.minor(info.st_rdev)) == identity[2:],
            "SPIRIT_RENDER_NODE_DEVICE")
    return info.st_dev, info.st_ino, info.st_rdev


def _recheck_pin(pin):
    require(type(pin) is RenderNodePin, "SPIRIT_RENDER_PIN")
    require(_node_reference(os.fstat(pin.fd), pin.identity) == pin.node,
            "SPIRIT_RENDER_NODE_REPLACED")
    # Reuse Heart's fixed sysfs identity and driver readers; do not sample
    # VRAM again or reinterpret the original capacity commitment.
    path = heart._render_device(pin.identity[3])
    require(heart.I6._boot() == pin.identity[0] and
            heart._device_identity(path) == pin.identity[1],
            "SPIRIT_RENDER_IDENTITY_CHANGED")
    heart._driver_identity(path)
    require(heart._device_identity(path) == pin.identity[1] and
            heart.I6._boot() == pin.identity[0],
            "SPIRIT_RENDER_IDENTITY_CHANGED")


@contextmanager
def pin_selected_render_node(original, host_dri_fd):
    """Retain metadata of the explicitly selected host render node.

    O_PATH never opens the GPU driver for I/O. Trusted supervisor supplies
    the independently held host /dev/dri directory. No new device allowed.
    """
    heart._validate_device_snapshot(original)
    current = heart.observe_device(original.render_minor)
    identity = selected_render_identity(original, current)
    require(current.ended_ns <= time.monotonic_ns() <=
            original.started_ns + heart.MAX_WINDOW_NS,
            "SPIRIT_SELECTED_RENDER_STALE")
    name = "renderD" + str(identity[3])
    fd = os.open(name, os.O_PATH | os.O_NOFOLLOW | os.O_CLOEXEC,
                 dir_fd=host_dri_fd)
    try:
        pin = RenderNodePin(original, identity, fd,
                            _node_reference(os.fstat(fd), identity))
        _recheck_pin(pin)
        require(_node_reference(os.stat(name, dir_fd=host_dri_fd,
                                        follow_symlinks=False), identity) == pin.node,
                "SPIRIT_RENDER_NODE_REPLACED")
        yield pin
    finally:
        os.close(fd)


def verify_isolated_render_view(pin, isolated_dri_fd):
    """Check the one visible render node against the original metadata pin.

    Caller independently verifies the actual root, mount namespace and
    all other paths (including KFD), privileges and inherited descriptors.
    """
    _recheck_pin(pin)
    require(set(os.listdir(isolated_dri_fd)) == {pin.name},
            "SPIRIT_RENDER_VIEW_CONTENTS")
    require(_node_reference(os.stat(pin.name, dir_fd=isolated_dri_fd,
                                    follow_symlinks=False), pin.identity) == pin.node,
            "SPIRIT_RENDER_VIEW_REPLACED")
    require(set(os.listdir(isolated_dri_fd)) == {pin.name},
            "SPIRIT_RENDER_VIEW_CONTENTS")
    _recheck_pin(pin)


def verify_original_render_descriptor(pin, proc_fd, fd_number):
    """Check an explicit live descriptor of a separately authenticated member.

    The trusted Runtime supervisor retains original process identity and
    membership. This is a point-in-time descriptor relationship, not proof
    of GPU compute, continuous access restrictions or physical VRAM usage.
    """
    require(type(fd_number) is int and 0 <= fd_number <= heart.MAX_FD,
            "SPIRIT_RENDER_FD_NUMBER")
    _recheck_pin(pin)
    with ExitStack() as stack:
        fds = os.open("fd", spirit._DIR, dir_fd=proc_fd)
        stack.callback(os.close, fds)
        info = os.open("fdinfo", spirit._DIR, dir_fd=proc_fd)
        stack.callback(os.close, info)
        name = str(fd_number)
        require(_node_reference(os.stat(name, dir_fd=fds), pin.identity) == pin.node,
                "SPIRIT_RENDER_FD_REPLACED")
        flags = spirit._fd_flags(info, name)
        require(flags & os.O_ACCMODE == os.O_RDWR and not flags & os.O_PATH,
                "SPIRIT_RENDER_FD_ACCESS")
        require(_node_reference(os.stat(name, dir_fd=fds), pin.identity) == pin.node
                and spirit._fd_flags(info, name) == flags,
                "SPIRIT_RENDER_FD_CHANGED")
    _recheck_pin(pin)


def observe_effective_selected_render_policy(original_scope, pin, *, post=False):
    """Read effective cgroup program on the same Runtime original.

    Reuse the existing read-only BPF acquisition and exact selected grammar.
    Only a single effective map-free program is supported. Return its
    internal identity; caller must bind pre/post results and prevent policy
    mutation between samples. No changes to First Light admission.
    """
    require(type(original_scope) is spirit.GatedOriginal and os.geteuid() == 0
            and type(post) is bool, "SPIRIT_SUPERVISOR")
    live = spirit._post_live if post else spirit._live
    live(original_scope)
    _recheck_pin(pin)
    fd = original_scope.inner.fds[-1]
    with ExitStack() as stack:
        ids = spirit._effective_device_ids(fd)
        require(len(ids) == 1, "SPIRIT_DEVICE_PROFILE_COMPOSITION")
        handle, first, data = spirit._read_device_program(ids[0], stack)
        require(spirit._effective_device_ids(fd) == ids,
                "SPIRIT_DEVICE_POLICY_CHANGED")
        _verify_selected_render_rules(data, pin.identity)
        reread = (spirit.ctypes.c_ubyte * len(data))()
        require(spirit._program_info(handle, instructions=reread) == first
                and bytes(reread) == data, "SPIRIT_DEVICE_PROGRAM_CHANGED")
        require(spirit._effective_device_ids(fd) == ids,
                "SPIRIT_DEVICE_POLICY_CHANGED")
        _recheck_pin(pin)
        live(original_scope)
        require(time.monotonic_ns() < (original_scope.stop_ns if post else
                                       original_scope.prefix_ns),
                "SPIRIT_DEVICE_DEADLINE")
        return (pin.identity, first[0][1], first[2],
                spirit._reviewed_program_digest(data))


# Exact original provider + one runner topology for the first mixed profile.
# No general process discovery, provider launch, new permission or fallback.
@dataclass(frozen=True, slots=True)
class AcceleratorMember:
    pid: int
    parent_pid: int
    proc_fd: int
    pidfd: int
    executable: tuple
    member: object


def _member_snapshot(proc_fd, pid, parent_pid, parts, uid, gid, executable):
    status = spirit._read_at(proc_fd, "status")
    spirit._credentials(status, uid, gid, gated=False)
    require(spirit._fields(status, (b"PPid",))[b"PPid"] ==
            str(parent_pid).encode("ascii"), "SPIRIT_ACCELERATOR_PARENT")
    member = heart.I6._member(proc_fd, pid, parts, uid)
    require(member.membership == parts and member.executable_identity == executable,
            "SPIRIT_ACCELERATOR_MEMBER")
    return member


def _verify_pidfd(pidfd, pid):
    require(not select.select([pidfd], [], [], 0)[0],
            "SPIRIT_ACCELERATOR_MEMBER_EXITED")
    with open("/proc/self/fdinfo/%d" % pidfd, "rb") as source:
        raw = source.read(4097)
    require(len(raw) <= 4096 and
            spirit._fields(raw, (b"Pid",))[b"Pid"] == str(pid).encode("ascii"),
            "SPIRIT_ACCELERATOR_PIDFD")


def _pin_member(stack, pid, parent_pid, parts, uid, gid, executable_fd):
    st = os.fstat(executable_fd)
    require(stat.S_ISREG(st.st_mode), "SPIRIT_ACCELERATOR_EXECUTABLE")
    executable = (st.st_dev, st.st_ino)
    pidfd = os.pidfd_open(pid)
    stack.callback(os.close, pidfd)
    _verify_pidfd(pidfd, pid)
    proc_fd = os.open("/proc/%d" % pid, spirit._DIR)
    stack.callback(os.close, proc_fd)
    member = _member_snapshot(proc_fd, pid, parent_pid, parts, uid, gid, executable)
    ref = AcceleratorMember(pid, parent_pid, proc_fd, pidfd, executable, member)
    _recheck_member(ref, parts, uid, gid)
    return ref


def _recheck_member(ref, parts, uid, gid):
    _verify_pidfd(ref.pidfd, ref.pid)
    st = os.stat("/proc/%d" % ref.pid, follow_symlinks=False)
    require((st.st_dev, st.st_ino) == ref.member.directory_identity and
            _member_snapshot(ref.proc_fd, ref.pid, ref.parent_pid, parts,
                             uid, gid, ref.executable) == ref.member,
            "SPIRIT_ACCELERATOR_MEMBER_CHANGED")
    _verify_pidfd(ref.pidfd, ref.pid)


def _scope_members(original_scope, provider_pid, runner_pid):
    from first_light_supervisor_r17 import _pid_set
    from h14d_resource_witness import _read
    spirit._post_live(original_scope)
    require(type(provider_pid) is int and type(runner_pid) is int and
            1 < provider_pid <= heart.I4.MAX_PID and
            1 < runner_pid <= heart.I4.MAX_PID and
            len({original_scope.pid, provider_pid, runner_pid}) == 3,
            "SPIRIT_ACCELERATOR_MEMBER_SELECTION")
    require(_pid_set(_read(original_scope.inner.fds[-1], "cgroup.procs")) ==
            {original_scope.pid, provider_pid, runner_pid},
            "SPIRIT_ACCELERATOR_SCOPE")


def _selected_member_fds(pin, member):
    """Bounded inventory of character devices, not full FD isolation."""
    allowed = {(1, minor) for minor in spirit._ROOT_DEVICES.values()}
    with ExitStack() as stack:
        fds = os.open("fd", spirit._DIR, dir_fd=member.proc_fd)
        stack.callback(os.close, fds)
        names = set(os.listdir(fds))
        require({"0", "1", "2"} <= names and len(names) <= 512,
                "SPIRIT_ACCELERATOR_FD_SET")
        selected = []
        for name in sorted(names):
            require(re.fullmatch(r"[0-9]{1,10}", name) is not None and
                    name == str(int(name)) and int(name) <= heart.MAX_FD,
                    "SPIRIT_ACCELERATOR_FD_SET")
            st = os.stat(name, dir_fd=fds)
            require(not stat.S_ISBLK(st.st_mode), "SPIRIT_ACCELERATOR_FOREIGN_DEVICE")
            if not stat.S_ISCHR(st.st_mode):
                continue
            dev = (os.major(st.st_rdev), os.minor(st.st_rdev))
            if dev in allowed:
                continue
            require(dev == pin.identity[2:], "SPIRIT_ACCELERATOR_FOREIGN_DEVICE")
            verify_original_render_descriptor(pin, member.proc_fd, int(name))
            selected.append(int(name))
        require(set(os.listdir(fds)) == names, "SPIRIT_ACCELERATOR_FD_SET_CHANGED")
        return tuple(selected)


@contextmanager
def pin_original_accelerator_members(original_scope, *, provider_pid, runner_pid,
                                     provider_executable_fd, runner_executable_fd,
                                     uid, gid):
    """Retain original explicit provider and runner PID/exec/ancestry evidence.

    Only the trusted supervisor may supply already authenticated immutable
    executable handles and the live Runtime original. Not an issuer.
    """
    require(type(original_scope) is spirit.GatedOriginal and os.geteuid() == 0,
            "SPIRIT_SUPERVISOR")
    _scope_members(original_scope, provider_pid, runner_pid)
    parts = original_scope.inner.parts
    with ExitStack() as stack:
        provider = _pin_member(stack, provider_pid, original_scope.pid, parts,
                               uid, gid, provider_executable_fd)
        runner = _pin_member(stack, runner_pid, provider_pid, parts,
                             uid, gid, runner_executable_fd)
        _scope_members(original_scope, provider_pid, runner_pid)
        yield provider, runner


def observe_original_accelerator(original_scope, pin, *, provider, runner,
                                 uid, gid, device_profile):
    """Bind a selected runner FD and effective policy to original live members.

    The supplied policy must be the original pre-release readback. Full
    isolation and immutable attachment custody remain mandatory elsewhere.
    This is observation, not a GPU computation/VRAM or retirement claim.
    """
    require(type(original_scope) is spirit.GatedOriginal and os.geteuid() == 0
            and type(provider) is AcceleratorMember and type(runner) is AcceleratorMember
            and provider.parent_pid == original_scope.pid
            and runner.parent_pid == provider.pid,
            "SPIRIT_ACCELERATOR_ORIGINAL")
    _scope_members(original_scope, provider.pid, runner.pid)
    parts = original_scope.inner.parts
    for ref in (provider, runner):
        _recheck_member(ref, parts, uid, gid)
    _recheck_pin(pin)
    require(observe_effective_selected_render_policy(original_scope, pin, post=True)
            == device_profile, "SPIRIT_ACCELERATOR_POLICY_CHANGED")
    provider_fds = _selected_member_fds(pin, provider)
    runner_fds = _selected_member_fds(pin, runner)
    require(bool(runner_fds), "SPIRIT_ACCELERATOR_RUNNER_DEVICE_MISSING")
    require(_selected_member_fds(pin, provider) == provider_fds and
            _selected_member_fds(pin, runner) == runner_fds,
            "SPIRIT_ACCELERATOR_FD_SET_CHANGED")
    for ref in (provider, runner):
        _recheck_member(ref, parts, uid, gid)
    require(observe_effective_selected_render_policy(original_scope, pin, post=True)
            == device_profile, "SPIRIT_ACCELERATOR_POLICY_CHANGED")
    _scope_members(original_scope, provider.pid, runner.pid)
    return {"selected_device_identity": pin.identity,
            "provider_selected_fd_count": len(provider_fds),
            "runner_selected_fd_count": len(runner_fds),
            "gpu_computation_verified": False,
            "retirement_verified": False,
            "permission_granted": False}


def _retirement_scope(original, trial, *, terminal):
    from h14d_resource_witness import PreparedTrial
    require(type(original) is spirit.GatedOriginal and
            type(trial) is PreparedTrial and original.inner is trial.inner and
            trial.inner.parts == trial.outer.parts + ("payload",) and
            trial.inner.expected[:-1] == trial.outer.expected,
            "SPIRIT_RETIREMENT_SCOPE")
    original._owner()
    trial.outer._check()
    trial.inner._check()
    if terminal:
        require(original.phase == "REAPED" and type(original.status) is int and
                time.monotonic_ns() < original.final_ns,
                "SPIRIT_RETIREMENT_TERMINAL")
    else:
        spirit._post_live(original)
    return (trial.outer.mount, trial.outer.expected, trial.inner.expected,
            original.pid, original.launch_ns)


def _retirement_empty(trial):
    require(trial.outer.retirement_empty() and trial.inner.retirement_empty(),
            "SPIRIT_RETIREMENT_NOT_EMPTY")


def _retirement_device(pin, start_ns, deadline_ns):
    first = heart.observe_device(pin.identity[3])
    second = heart.observe_device(pin.identity[3])
    identity = selected_render_identity(first, second)
    require(identity == pin.identity and first.total_bytes == pin.original.total_bytes,
            "SPIRIT_RETIREMENT_DEVICE_CHANGED")
    now = time.monotonic_ns()
    require(start_ns <= first.started_ns < first.ended_ns <= second.started_ns
            < second.ended_ns <= now < deadline_ns and
            now - start_ns <= heart.MAX_WINDOW_NS,
            "SPIRIT_RETIREMENT_DEVICE_WINDOW")
    return first, second


class AcceleratorRetirement:
    """Single original active-to-terminal evidence context, not a release token.

    Runtime owns terminal/reap and disposal. Heart owns commitment custody.
    Unknown or interrupted evidence is sticky HOLD. Original provider and
    runner pidfds are retained through final readback.
    """
    def __init__(self, original, trial, pin, identity, pidfds):
        self._original = original
        self._trial = trial
        self._pin = pin
        self._identity = identity
        self._pidfds = pidfds
        self._state = "ACTIVE"

    def observe_terminal(self):
        require(self._state == "ACTIVE", "SPIRIT_RETIREMENT_SPENT")
        self._state = "UNKNOWN_HOLD"
        original, trial, pin = self._original, self._trial, self._pin
        start_ns = time.monotonic_ns()
        require(_retirement_scope(original, trial, terminal=True) == self._identity,
                "SPIRIT_RETIREMENT_SCOPE_CHANGED")
        _recheck_pin(pin)
        require(len(self._pidfds) == 2 and len(set(self._pidfds)) == 2 and
                all(select.select([fd], [], [], 0)[0] == [fd]
                    for fd in self._pidfds), "SPIRIT_RETIREMENT_MEMBER_LIVE")
        _retirement_empty(trial)
        first, second = _retirement_device(pin, start_ns, original.final_ns)
        _retirement_empty(trial)
        require(_retirement_scope(original, trial, terminal=True) == self._identity,
                "SPIRIT_RETIREMENT_SCOPE_CHANGED")
        _recheck_pin(pin)
        require(all(select.select([fd], [], [], 0)[0] == [fd]
                    for fd in self._pidfds), "SPIRIT_RETIREMENT_MEMBER_LIVE")
        end_ns = time.monotonic_ns()
        require(start_ns < end_ns < original.final_ns and
                end_ns - start_ns <= heart.MAX_WINDOW_NS,
                "SPIRIT_RETIREMENT_DEVICE_WINDOW")
        used = max(first.used_max_bytes, second.used_max_bytes)
        self._state = "OBSERVED"
        return {
            "status": "ORIGINAL_PROCESS_RETIREMENT_OBSERVED",
            "selected_device_identity": pin.identity,
            "original_scope_identity": self._identity,
            "original_child_exit": original.status,
            "observed_start_ns": start_ns,
            "observed_end_ns": end_ns,
            "device_total_vram_bytes": second.total_bytes,
            "device_used_vram_sampled_max_bytes": used,
            "device_used_above_original_preload": used > pin.original.used_max_bytes,
            "physical_vram_release_verified": False,
            "accelerator_commitment_release_permitted": False,
            "permission_granted": False,
        }


@contextmanager
def retain_accelerator_retirement(original, trial, pin, *, provider, runner,
                                  uid, gid, device_profile):
    """Capture active mapping and retain original pidfds until retirement.

    Must start while both members are alive; no reconstruction after exit.
    Failure before capture remains unqualified, not free. Caller keeps
    the original trial and RenderNodePin contexts alive through retirement.
    """
    identity = _retirement_scope(original, trial, terminal=False)
    with ExitStack() as stack:
        copies = []
        for member in (provider, runner):
            require(type(member) is AcceleratorMember, "SPIRIT_ACCELERATOR_ORIGINAL")
            _verify_pidfd(member.pidfd, member.pid)
            fd = os.dup(member.pidfd)
            stack.callback(os.close, fd)
            _verify_pidfd(fd, member.pid)
            copies.append(fd)
        observe_original_accelerator(original, pin, provider=provider, runner=runner,
                                     uid=uid, gid=gid, device_profile=device_profile)
        require(_retirement_scope(original, trial, terminal=False) == identity,
                "SPIRIT_RETIREMENT_SCOPE_CHANGED")
        for fd, member in zip(copies, (provider, runner)):
            _verify_pidfd(fd, member.pid)
        witness = AcceleratorRetirement(original, trial, pin, identity, tuple(copies))
        try:
            yield witness
        finally:
            witness._state = "CLOSED"
