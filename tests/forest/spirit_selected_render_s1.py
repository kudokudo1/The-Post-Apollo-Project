"""Offline Spirit S1/S2 selected AMD render-policy verifier.

Extends the existing exact CPU-only grammar without changing First Light.
No BPF load, device open, provider launch, authorization or VRAM limit.
A render-only profile explicitly does not qualify ROCm/KFD or CUDA.
"""
import struct
import os
import stat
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
