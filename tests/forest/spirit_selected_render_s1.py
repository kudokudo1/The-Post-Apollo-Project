"""Offline Spirit S1/S2 selected AMD render-policy verifier.

Extends the existing exact CPU-only grammar without changing First Light.
No BPF load, device open, provider launch, authorization or VRAM limit.
A render-only profile explicitly does not qualify ROCm/KFD or CUDA.
"""
import struct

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
