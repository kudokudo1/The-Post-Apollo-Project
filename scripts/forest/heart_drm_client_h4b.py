#!/usr/bin/env python3
"""H4b: explicit AMD DRM client and device observation, not model attribution."""
import argparse
from contextlib import ExitStack
from dataclasses import dataclass
import json
import os
import re
import stat
import sys
import time

import cgroup_observation_i5 as I5
import runtime_membership_i6 as I6
import process_observation_i4 as I4

SCHEMA = "post-apollo.forest.heart-drm-client.h4b"
MAX_WINDOW_NS = 1_000_000_000
MAX_FD = 2**31 - 1
_BDF = re.compile(rb"[0-9a-f]{4}:[0-9a-f]{2}:[0-1][0-9a-f]\.[0-7]\Z")
_FIELDS = (b"drm-driver", b"drm-pdev", b"drm-client-id",
           b"drm-resident-vram", b"drm-memory-vram")
_DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC


@dataclass(frozen=True, slots=True)
class Client:
    bdf: bytes
    client_id: int
    resident: int


def _memory(raw):
    fields = raw.split()
    if not 1 <= len(fields) <= 2:
        raise I5.CgroupRefusal("INVALID_DRM_MEMORY")
    scale = {b"KiB": 1024, b"MiB": 1024**2}
    multiplier = 1 if len(fields) == 1 else scale.get(fields[1])
    value = I5._number(fields[0])
    if multiplier is None or value > I5.MAX_NUMBER // multiplier:
        raise I5.CgroupRefusal("INVALID_DRM_MEMORY")
    return value * multiplier


def _parse(raw):
    if type(raw) is not bytes or len(raw) > I5.MAX_BYTES:
        raise I5.CgroupRefusal("INVALID_DRM_FDINFO")
    values = {}
    for line in raw.splitlines():
        key, sep, value = line.partition(b":")
        if key not in _FIELDS:
            continue
        if not sep or key in values:
            raise I5.CgroupRefusal("INVALID_DRM_FDINFO")
        values[key] = value.strip()
    if values.get(b"drm-driver") != b"amdgpu":
        raise I5.CgroupRefusal("UNSUPPORTED_DRM_DRIVER")
    bdf = values.get(b"drm-pdev", b"")
    if not _BDF.fullmatch(bdf) or b"drm-client-id" not in values:
        raise I5.CgroupRefusal("DRM_CLIENT_REFERENCE_UNAVAILABLE")
    client = I5._number(values[b"drm-client-id"])
    observations = [_memory(values[k]) for k in _FIELDS[3:] if k in values]
    if not observations:
        raise I5.CgroupRefusal("DRM_RESIDENCY_UNAVAILABLE")
    if len(set(observations)) != 1:
        raise I5.CgroupRefusal("DRM_RESIDENCY_ALIAS_MISMATCH")
    return Client(bdf, client, observations[0])


def _fd_reference(procfd, fd_number):
    # Follow only fixed procfs numeric magic link for metadata. Never open
    # the target device, duplicate its descriptor or issue GPU ioctls.
    info = os.stat("fd/" + str(fd_number), dir_fd=procfd)
    if not stat.S_ISCHR(info.st_mode) or os.major(info.st_rdev) != 226:
        raise I5.CgroupRefusal("NOT_DRM_DEVICE")
    return info.st_dev, info.st_ino, info.st_rdev


def _client(procfd, fd_number):
    fd = os.open("fdinfo/" + str(fd_number),
                 os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW, dir_fd=procfd)
    try:
        return _parse(I5._read_fd(fd, I5.MAX_BYTES))
    finally:
        os.close(fd)


def _device_path(bdf):
    return "/sys/bus/pci/devices/" + bdf.decode("ascii")


def _device_identity(path):
    info = os.stat(path)
    if not stat.S_ISDIR(info.st_mode):
        raise I5.CgroupRefusal("DRM_DEVICE_SCOPE_UNAVAILABLE")
    return info.st_dev, info.st_ino


def _link_identity(ref):
    dev = ref[2]
    return _device_identity("/sys/dev/char/" + str(os.major(dev)) + ":" +
                            str(os.minor(dev)) + "/device")


def _counter(fd, name):
    if name not in ("mem_info_vram_total", "mem_info_vram_used"):
        raise I5.CgroupRefusal("INVALID_DRM_COUNTER")
    counter = os.open(name, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW, dir_fd=fd)
    try:
        return I5._number(I5._read_fd(counter, 64).strip())
    finally:
        os.close(counter)


def _sample_device(fd):
    return _counter(fd, "mem_info_vram_total"), _counter(fd, "mem_info_vram_used")


def _summary(a, b, d1, d2):
    if (a.bdf, a.client_id) != (b.bdf, b.client_id):
        raise I5.CgroupRefusal("DRM_CLIENT_REFERENCE_CHANGED")
    total, used1 = d1
    total2, used2 = d2
    if total != total2 or total <= 0 or not 0 <= max(used1, used2) <= total:
        raise I5.CgroupRefusal("DRM_DEVICE_COUNTER_CHANGED_OR_INVALID")
    return {
        "selected_drm_client_count": 1,
        "client_resident_vram_sampled_max_bytes": max(a.resident, b.resident),
        "device_total_vram_reported_bytes": total,
        "device_used_vram_sampled_max_bytes": max(used1, used2),
        "device_headroom_hint_bytes": total - max(used1, used2),
    }


def _base():
    return {
        "schema": SCHEMA,
        "measurement_scope": "EXPLICIT_SAME_OWNER_AMDGPU_DRM_CLIENT",
        "provider_runtime_instance_verified": False,
        "model_binding_verified": False,
        "all_clients_observed": False,
        "physical_vram_deduplicated": False,
        "ollama_device_mapping_verified": False,
        "selected_preload_device_matched": False,
        "allocatable_vram_established": False,
        "resource_requirements_established": False,
        "resource_reserved": False,
        "safe_to_start_inference": False,
        "permission_granted": False,
        "production_authority": False,
        "safe_actions": [],
    }


def observe(path, pid, fd_number, *, expected_device=None):
    # Optional original pre-load identity. A prior budget reading is not
    # current capacity, provider identity or complete device coverage.
    if expected_device is not None:
        _validate_device_snapshot(expected_device)
    selected = I5._parts(path)
    I6._pids((pid,))
    if type(fd_number) is not int or not 0 <= fd_number <= MAX_FD:
        raise I5.CgroupRefusal("INVALID_DRM_FD_SELECTION")
    if sys.platform != "linux":
        raise I5.CgroupRefusal("LINUX_REQUIRED")
    uid = os.geteuid()
    try:
        started = time.monotonic_ns()
        boot, mount = I6._boot(), I5._mount()
        with ExitStack() as stack:
            groupfd = I5._open_group(selected)
            stack.callback(os.close, groupfd)
            groupid = I5._identity(groupfd)
            procfd = os.open("/proc/" + str(pid), _DIR | os.O_NOFOLLOW)
            stack.callback(os.close, procfd)
            member = I6._member(procfd, pid, selected, uid)
            ref = _fd_reference(procfd, fd_number)
            first = _client(procfd, fd_number)
            device_path = _device_path(first.bdf)
            devicefd = os.open(device_path, _DIR)
            stack.callback(os.close, devicefd)
            deviceid = I5._identity(devicefd)
            if _link_identity(ref) != deviceid:
                raise I5.CgroupRefusal("DRM_PCI_REFERENCE_MISMATCH")
            if expected_device is not None:
                _match_selected_device(expected_device, boot, deviceid, ref, started)
                driver = _driver_identity(_render_device(expected_device.render_minor))
            d1 = _sample_device(devicefd)
            second = _client(procfd, fd_number)
            d2 = _sample_device(devicefd)
            if (_fd_reference(procfd, fd_number) != ref
                    or _link_identity(ref) != deviceid
                    or _device_identity(device_path) != deviceid
                    or I6._member(procfd, pid, selected, uid) != member):
                raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
            for check, identity in (
                    (lambda: I5._open_group(selected), groupid),
                    (lambda: os.open("/proc/" + str(pid), _DIR | os.O_NOFOLLOW),
                     I5._identity(procfd))):
                fd = check()
                try:
                    if I5._identity(fd) != identity:
                        raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
                finally:
                    os.close(fd)
            if I6._boot() != boot or I5._mount() != mount:
                raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
            elapsed = time.monotonic_ns() - started
            if not 0 < elapsed <= MAX_WINDOW_NS:
                raise I5.CgroupRefusal("OBSERVATION_WINDOW_EXCEEDED")
            result = _summary(first, second, d1, d2)
            if expected_device is not None:
                path = _render_device(expected_device.render_minor)
                if (_device_identity(path) != deviceid or _driver_identity(path) != driver
                        or d1[0] != expected_device.total_bytes):
                    raise I5.CgroupRefusal("SELECTED_DEVICE_CHANGED")
                result["selected_preload_device_matched"] = True
    except (OSError, OverflowError, I4.ObservationRefusal):
        raise I5.CgroupRefusal("DRM_OBSERVATION_UNAVAILABLE") from None
    return {**_base(), "status": "OBSERVED", "elapsed_ns": elapsed, **result}



@dataclass(frozen=True, slots=True)
class DeviceSnapshot:
    """Selected device-wide counters, not allocatable capacity or reservation."""
    boot: bytes
    device: tuple
    render_minor: int
    started_ns: int
    ended_ns: int
    total_bytes: int
    used_max_bytes: int


def _render_device(minor):
    return "/sys/dev/char/226:" + str(minor) + "/device"


def _driver_identity(path):
    # Metadata only; never open a DRM device or select an alternate GPU.
    driver = os.stat(path + "/driver")
    expected = os.stat("/sys/bus/pci/drivers/amdgpu")
    if (driver.st_dev, driver.st_ino) != (expected.st_dev, expected.st_ino):
        raise I5.CgroupRefusal("UNSUPPORTED_DRM_DRIVER")
    return driver.st_dev, driver.st_ino


def observe_device(render_minor):
    """Actual pre-load VRAM reading for one explicitly selected AMD render node.

    No provider process needs to exist yet. No enumeration, device open,
    ioctl, GPU selection, model load, resource reservation or fallback.
    """
    if type(render_minor) is not int or not 128 <= render_minor <= 255:
        raise I5.CgroupRefusal("INVALID_RENDER_MINOR")
    if sys.platform != "linux":
        raise I5.CgroupRefusal("LINUX_REQUIRED")
    path = _render_device(render_minor)
    started = time.monotonic_ns()
    try:
        boot = I6._boot()
        driver = _driver_identity(path)
        fd = os.open(path, _DIR)
        try:
            device = I5._identity(fd)
            if _device_identity(path) != device:
                raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
            first = _sample_device(fd)
            second = _sample_device(fd)
            if (_device_identity(path) != device or _driver_identity(path) != driver
                    or I6._boot() != boot):
                raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
        finally:
            os.close(fd)
    except (OSError, OverflowError, I4.ObservationRefusal, I6.MembershipRefusal):
        raise I5.CgroupRefusal("DRM_OBSERVATION_UNAVAILABLE") from None
    ended = time.monotonic_ns()
    total, used = first
    total2, used2 = second
    if total != total2 or total <= 0 or not 0 <= min(used, used2) <= max(used, used2) <= total:
        raise I5.CgroupRefusal("DRM_DEVICE_COUNTER_CHANGED_OR_INVALID")
    if not 0 < ended - started <= MAX_WINDOW_NS:
        raise I5.CgroupRefusal("OBSERVATION_WINDOW_EXCEEDED")
    return DeviceSnapshot(boot, device, render_minor, started, ended, total, max(used, used2))


def _device_integer(value):
    return type(value) is int and 0 <= value <= I5.MAX_NUMBER


def _validate_device_snapshot(sample):
    integer = _device_integer
    if (type(sample) is not DeviceSnapshot
            or type(sample.boot) is not bytes or not sample.boot
            or type(sample.device) is not tuple or len(sample.device) != 2
            or not all(integer(v) and v > 0 for v in sample.device)
            or not integer(sample.render_minor) or not 128 <= sample.render_minor <= 255
            or not all(integer(v) for v in (sample.started_ns, sample.ended_ns,
                                             sample.total_bytes, sample.used_max_bytes))
            or not 0 < sample.ended_ns - sample.started_ns <= MAX_WINDOW_NS
            or not 0 <= sample.used_max_bytes <= sample.total_bytes
            or sample.total_bytes == 0):
        raise I5.CgroupRefusal("INVALID_DEVICE_SNAPSHOT")


def _match_selected_device(expected, boot, device, ref, started):
    if (expected.boot != boot or expected.device != device
            or os.minor(ref[2]) != expected.render_minor
            or expected.ended_ns > started
            or _device_identity(_render_device(expected.render_minor)) != device):
        raise I5.CgroupRefusal("SELECTED_DEVICE_CHANGED")


def evaluate_device_budget(original, current, *, demand_bytes, reserve_bytes, now_ns):
    """Compare two same-device pre-load readings to explicit demand + reserve.

    Demand and reserve must be supplied by the model/resource policy owner;
    this function never estimates them from file size or client residency.
    Positive arithmetic is only a candidate fit, not allocatable VRAM.
    """
    integer = _device_integer
    _validate_device_snapshot(original)
    _validate_device_snapshot(current)
    if (original.boot, original.device, original.render_minor, original.total_bytes) != (
            current.boot, current.device, current.render_minor, current.total_bytes):
        raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
    if (not integer(now_ns) or not original.ended_ns <= current.started_ns
            or not current.ended_ns <= now_ns
            or now_ns - original.started_ns > MAX_WINDOW_NS):
        raise I5.CgroupRefusal("DEVICE_BUDGET_STALE")
    if (not integer(demand_bytes) or demand_bytes == 0
            or not integer(reserve_bytes) or reserve_bytes == 0):
        raise I5.CgroupRefusal("DEVICE_DEMAND_OR_RESERVE_UNKNOWN")
    used = max(original.used_max_bytes, current.used_max_bytes)
    free = current.total_bytes - used
    remaining = max(0, free - reserve_bytes)
    return {**_base(), "measurement_scope": "SELECTED_AMDGPU_PRELOAD_DEVICE",
            "status": "CANDIDATE_FIT" if demand_bytes <= remaining else "INSUFFICIENT",
            "device_total_vram_reported_bytes": current.total_bytes,
            "device_used_vram_sampled_max_bytes": used,
            "device_headroom_hint_bytes": free,
            "policy_reserve_bytes": reserve_bytes,
            "candidate_demand_bytes": demand_bytes,
            "headroom_after_reserve_hint_bytes": remaining,
            "demand_source_authenticated": False,
            "resource_budget_enforced": False}


def observe_preload_capacity(render_minor):
    """One bounded real host/selected GPU observation, no model launch."""
    from performance_snapshot_p0 import _host_memory_available_mib
    from heart_memory_headroom_h3 import _host_pressure

    begin = time.monotonic_ns()
    host_a = _host_memory_available_mib()
    pressure_a = _host_pressure()
    first = observe_device(render_minor)
    second = observe_device(render_minor)
    pressure_b = _host_pressure()
    host_b = _host_memory_available_mib()
    end = time.monotonic_ns()
    if (not _device_integer(host_a) or not _device_integer(host_b)
            or not 0 < end - begin <= MAX_WINDOW_NS):
        raise I5.CgroupRefusal("HOST_CAPACITY_OBSERVATION_UNAVAILABLE")
    # The same-device/time checks are shared with H4c. No guessed demand:
    # one-byte values are not supplied to the budget evaluator.
    _validate_device_snapshot(first)
    _validate_device_snapshot(second)
    if (first.boot, first.device, first.render_minor, first.total_bytes) != (
            second.boot, second.device, second.render_minor, second.total_bytes):
        raise I5.CgroupRefusal("DRM_SCOPE_CHANGED")
    if not begin <= first.started_ns < first.ended_ns <= second.started_ns < second.ended_ns <= end:
        raise I5.CgroupRefusal("DEVICE_BUDGET_STALE")
    if any(pressure_b[k][3] < pressure_a[k][3] for k in (b"some", b"full")):
        raise I5.CgroupRefusal("HOST_PRESSURE_COUNTER_CHANGED")
    used = max(first.used_max_bytes, second.used_max_bytes)
    return {
        **_base(),
        "status": "OBSERVED",
        "measurement_scope": "HOST_AND_EXPLICIT_AMDGPU_PRELOAD_DEVICE",
        "elapsed_ns": end - begin,
        "render_minor": render_minor,
        "host_available_mib_sampled_min": min(host_a, host_b),
        "device_total_vram_reported_bytes": second.total_bytes,
        "device_used_vram_sampled_max_bytes": used,
        "device_headroom_hint_bytes": second.total_bytes - used,
        "host_memory_pressure_observed": any(
            any(row[:3]) for values in (pressure_a, pressure_b) for row in values.values()
        ) or any(pressure_b[k][3] > pressure_a[k][3] for k in (b"some", b"full")),
        "host_memory_stall_delta_us": {
            k.decode("ascii"): pressure_b[k][3] - pressure_a[k][3]
            for k in (b"some", b"full")
        },
        "host_allocatable_capacity_established": False,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description="H4b: read-only selected DRM client or pre-load capacity")
    commands = parser.add_subparsers(dest="command", required=True)
    client = commands.add_parser("observe")
    client.add_argument("--cgroup", required=True)
    client.add_argument("--pid", type=int, required=True)
    client.add_argument("--fd", type=int, required=True)
    preload = commands.add_parser("preload")
    preload.add_argument("--render-minor", type=int, required=True)
    args = parser.parse_args(argv)
    try:
        if args.command == "preload":
            result = observe_preload_capacity(args.render_minor)
        else:
            result = observe(args.cgroup, args.pid, args.fd)
        code = 0
    except (I5.CgroupRefusal, I6.MembershipRefusal) as exc:
        result, code = {**_base(), "status": "UNAVAILABLE", "reason": str(exc)}, 2
    except OSError:
        result, code = {**_base(), "status": "UNAVAILABLE", "reason": "OBSERVATION_UNAVAILABLE"}, 2
    except KeyboardInterrupt:
        result, code = {**_base(), "status": "UNAVAILABLE", "reason": "CANCELLED"}, 2
    print(json.dumps(result, separators=(",", ":"), ensure_ascii=True))
    return code


if __name__ == "__main__":
    sys.exit(main())
