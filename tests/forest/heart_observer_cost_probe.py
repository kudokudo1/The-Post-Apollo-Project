#!/usr/bin/env python3
"""Explicit bounded read-only H14-D observer cost probe; no model launch."""
import argparse
from contextlib import ExitStack
import json
import os
import time

import h14d_resource_witness as witness

I5 = witness.I5
MAX_SAMPLES = 8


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
            for _ in range(samples):
                reader.sample()
                completed += 1
    except (witness.Hold, I5.CgroupRefusal, OSError):
        status = "OBSERVATION_HOLD"
    cpu_elapsed = time.process_time_ns() - cpu_start
    wall_elapsed = time.monotonic_ns() - wall_start
    cost = reader.observer_cost_reference() if reader is not None else None
    return {
        "status": status,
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
    except (ValueError, OSError):
        print(json.dumps({"status": "OBSERVATION_HOLD", "permission_granted": False}))
        return 1
    print(json.dumps(report, sort_keys=True))
    return 0 if report["status"] == "OBSERVED" else 1


if __name__ == "__main__":
    raise SystemExit(main())
