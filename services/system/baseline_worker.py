"""Finite, explicitly opted-in persistent baseline worker qualification.

One process per session, no child processes, no restart or production caller.
Stdout is a bounded stream of JSON records. Caller must drain it and own
termination/deadline; this finite pilot is not a production supervisor.
"""
import argparse
import json
import math
import os
import select
import sys
import time

from baseline_reader import sample, rates

def run(interval_ms, count, max_gap_ms, stop_fd, emit, clock=time.monotonic_ns):
    if (not isinstance(interval_ms, int) or not 100 <= interval_ms <= 10000
            or not isinstance(count, int) or not 1 <= count <= 600
            or not math.isfinite(max_gap_ms) or max_gap_ms < interval_ms
            or max_gap_ms > 60000 or interval_ms * count > 120000):
        raise ValueError("outside finite pilot bounds")
    previous = None
    deadline = clock()
    for sequence in range(1, count + 1):
        # EOF or any stop byte revokes the session. No command parser or queue.
        delay = max(0, (deadline - clock()) / 1e9)
        ready, _, _ = select.select([stop_fd], [], [], delay)
        if ready:
            return
        started = time.process_time_ns()
        current = sample()
        derived = rates(previous, current, max_gap_ms)
        cost = (time.process_time_ns() - started) / 1e6
        row = {"schema": 1, "sequence": sequence, "clock": "monotonic",
               "startMs": current["startNs"] / 1e6, "atMs": current["endNs"] / 1e6,
               "memory": current["memory"], "rates": derived,
               "collectorCpuMs": cost,
               "collectorWallMs": (current["endNs"] - current["startNs"]) / 1e6}
        emit(row)
        previous = current
        # No catch-up bursts: next read is at least one interval after this read began.
        deadline = max(current["startNs"] + interval_ms * 1000000, clock())
        if deadline <= clock():
            deadline = clock() + interval_ms * 1000000

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--interval-ms", type=int, required=True)
    parser.add_argument("--count", type=int, required=True)
    parser.add_argument("--max-gap-ms", type=int, required=True)
    args = parser.parse_args()
    if os.environ.get("POST_APOLLO_BASELINE_PILOT") != "DISPOSABLE_ONLY":
        parser.error("explicit disposable pilot opt-in required")
    def emit(row):
        print(json.dumps(row, allow_nan=False, separators=(",", ":")), flush=True)
    try:
        run(args.interval_ms, args.count, args.max_gap_ms, sys.stdin.fileno(), emit)
    except ValueError as exc:
        parser.error(str(exc))
    except BrokenPipeError:
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
