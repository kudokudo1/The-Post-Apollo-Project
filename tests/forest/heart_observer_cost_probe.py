#!/usr/bin/env python3
"""Explicit bounded read-only H14-D observer cost probe; no model launch."""
import argparse
import errno
from contextlib import ExitStack
import json
import os
import time

import h14d_resource_witness as witness

I5 = witness.I5
MAX_SAMPLES = 8

# Only fixed reader/parser codes are exported. Never echo exception text,
# scope paths or arbitrary OS filenames.
_REFUSAL_CODES = frozenset((
    "INVALID_CGROUP_SELECTION", "UNSUPPORTED_CGROUP_MOUNT",
    "CGROUP_DEVICE_CHANGED", "CGROUP_SCOPE_CHANGED", "SCOPE_CHANGED",
    "INVALID_SCOPE", "SCOPE_ALREADY_USED", "SCOPE_NOT_ACTIVE",
    "OBSERVATION_LOST", "OBSERVATION_TOO_LARGE", "INVALID_COUNTER",
    "INVALID_COUNTER_NAME", "INVALID_COUNTER_TABLE",
    "INVALID_MEMORY_PRESSURE", "INVALID_MEMORY_EVENTS",
    "EVENT_COUNTER_MISSING", "INVALID_CPU_COUNTER", "INVALID_CPU_QUOTA",
    "INVALID_CPU_PERIOD", "CPUSET_UNAVAILABLE", "INVALID_CPUSET",
    "CPUSET_TOO_LARGE", "HOST_MEMORY_UNKNOWN", "HOST_MEMORY_UNAVAILABLE",
    "PRESSURE_UNKNOWN", "HOST_PRESSURE", "HOST_PRESSURE_CHANGED",
    "HOST_PRESSURE_CHANGED_DURING_READ", "INVALID_PROBE_COUNT",
))
_COUNTER_NAMES = frozenset((
    "memory.current", "memory.max", "memory.high", "memory.events",
    "memory.peak", "memory.swap.current", "memory.swap.max",
    "cpu.max", "cpu.stat", "cpuset.cpus.effective", "pids.current",
    "pids.max", "cgroup.events", "/proc/pressure/memory",
))


def refusal_reference(exc, phase):
    counter = None
    if isinstance(exc, OSError):
        reason = {
            errno.ENOENT: "COUNTER_OR_SCOPE_MISSING",
            errno.EACCES: "READ_ACCESS_DENIED",
            errno.EPERM: "READ_ACCESS_DENIED",
            errno.ENODEV: "DEVICE_UNAVAILABLE",
            errno.EIO: "READ_IO_ERROR",
        }.get(exc.errno, "OBSERVATION_IO_UNAVAILABLE")
        if (phase == "SAMPLE" and type(exc.filename) is str
                and exc.filename in _COUNTER_NAMES):
            counter = exc.filename
    elif (type(exc) in (witness.Hold, I5.CgroupRefusal, ValueError)
            and len(exc.args) == 1 and type(exc.args[0]) is str
            and exc.args[0] in _REFUSAL_CODES):
        reason = exc.args[0]
    else:
        reason = "OBSERVATION_REASON_UNAVAILABLE"
    return {"phase": phase, "reason": reason, "counter_reference": counter}



def measure(path, *, samples=3):
    """Measure the existing Reader on an explicitly selected non-root scope.

    This is not an original Runtime audit or admission evidence. No
    sleeping, retrying, controller writes, workload launch or raw counters.
    """
    if type(samples) is not int or not 1 <= samples <= MAX_SAMPLES:
        raise ValueError("INVALID_PROBE_COUNT")
    parts = I5._parts(path)
    reader = None
    status = "OBSERVED"
    wall_start = time.monotonic_ns()
    cpu_start = time.process_time_ns()
    completed = 0
    phase = "SCOPE_SETUP"
    refusal = None
    try:
        mount = I5._mount()
        with ExitStack() as stack:
            identities = []
            for depth in range(1, len(parts) + 1):
                fd = I5._open_group(parts[:depth])
                stack.callback(os.close, fd)
                identities.append(I5._identity(fd))
            reader = stack.enter_context(witness.Reader(
                path, tuple(identities), leaf=True))
            if reader.mount != mount:
                raise witness.Hold("SCOPE_CHANGED")
            phase = "SAMPLE"
            for _ in range(samples):
                reader.sample()
                completed += 1
            phase = "SCOPE_CLOSE"
    except (witness.Hold, I5.CgroupRefusal, OSError) as exc:
        status = "OBSERVATION_HOLD"
        refusal = refusal_reference(exc, phase)
    cpu_elapsed = time.process_time_ns() - cpu_start
    wall_elapsed = time.monotonic_ns() - wall_start
    cost = reader.observer_cost_reference() if reader is not None else None
    return {
        "status": status,
        "refusal": refusal,
        "requested_samples": samples,
        "completed_samples": completed,
        "reader_cost": cost,
        "probe_process_cpu_ns": cpu_elapsed if cpu_elapsed >= 0 else None,
        "probe_elapsed_ns": wall_elapsed if wall_elapsed >= 0 else None,
        "original_runtime_audit": False,
        "total_monitor_overhead_established": False,
        "model_requirement_established": False,
        "permission_granted": False,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cgroup", required=True)
    parser.add_argument("--samples", type=int, choices=range(1, MAX_SAMPLES + 1), default=3)
    args = parser.parse_args(argv)
    try:
        report = measure(args.cgroup, samples=args.samples)
    except (ValueError, OSError) as exc:
        print(json.dumps({"status": "OBSERVATION_HOLD",
                          "refusal": refusal_reference(exc, "INPUT"),
                          "permission_granted": False}))
        return 1
    print(json.dumps(report, sort_keys=True))
    return 0 if report["status"] == "OBSERVED" else 1


if __name__ == "__main__":
    raise SystemExit(main())
