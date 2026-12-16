#!/usr/bin/env python3
"""Read-only, operator-labelled GitW memory A/B trial using the existing observer."""
import argparse
import json
import os
from pathlib import Path
import statistics
import select
import sys
import time

from cpuplus_quickshell_memory_observer import identity, observe


def metrics(record):
    return {
        "Pss": record["memoryKiB"]["Pss"],
        "Rss": record["memoryKiB"]["Rss"],
        "PrivateResident": record["privateResidentKiB"],
        "PssPlusSwapPss": record["pssPlusSwapPssKiB"],
        "SwapPss": record["memoryKiB"]["SwapPss"],
    }


def summarize(baseline, opened, closed, initial):
    result = {}
    for key, before in baseline.items():
        increase = opened[key] - before
        residual = closed[key] - before
        result[key] = {
            "baselineKiB": before,
            "settledOpenKiB": opened[key],
            "postCloseKiB": closed[key],
            "openIncrementKiB": increase,
            "retainedIncrementKiB": residual,
            "driftFromInitialKiB": closed[key] - initial[key],
            "recoveredPercent": round(100 * (opened[key] - closed[key]) / increase, 2)
                if increase > 0 else None,
        }
    return result


PAGES = ("repository", "operations", "history", "changes", "branches", "blame")
# Only inspect these fixed flag names. Never emit the rest of /proc/environ.
RETIREMENT_FLAGS = tuple("POST_APOLLO_GIT_" + page + "_RETIREMENT"
                         for page in ("OPERATIONS", "REPOSITORY", "HISTORY", "CHANGES", "BRANCHES", "BLAME"))
PROGRESSIVE_FLAGS = tuple("POST_APOLLO_GIT_" + page + "_PROGRESSIVE"
                          for page in ("OPERATIONS", "REPOSITORY", "HISTORY", "CHANGES", "BRANCHES")) + ("POST_APOLLO_GITHUB_PROGRESSIVE",)
TRIAL_FLAGS = RETIREMENT_FLAGS + PROGRESSIVE_FLAGS


def launch_flags(raw):
    entries = set(raw.split(b"\x00"))
    return {key: key.encode("ascii") + b"=0" not in entries for key in TRIAL_FLAGS}


def validate_launch_policy(mode, flags):
    expected = set() if mode == "legacy" else set(RETIREMENT_FLAGS)
    if mode in ("production", "combined-candidate"):
        expected.update(PROGRESSIVE_FLAGS)
    if {key for key, enabled in flags.items() if enabled} != expected:
        raise ValueError("launch flags do not match declared trial mode")


OPEN_SAMPLE_INTERVAL = 1.0
OPEN_WINDOW_LIMIT = 60.0


def sampled_peak(samples):
    if not samples:
        raise ValueError("no opening samples")
    return {key: max(row[key] for row in samples) for key in samples[0]}


def opening_window(sample, ready, clock=time.monotonic, interval=OPEN_SAMPLE_INTERVAL,
                   limit=OPEN_WINDOW_LIMIT):
    """Sample until operator confirmation; return observed samples and elapsed proxy.

    ready(timeout) waits for terminal input and consumes confirmation when present.
    Never infer a rendered frame or an actual peak from this window.
    """
    start = clock()
    deadline = start + limit
    samples = []
    next_sample = start
    while True:
        now = clock()
        if now >= deadline:
            raise ValueError("opening confirmation timeout")
        if now >= next_sample:
            samples.append(sample(start))
            next_sample = clock() + interval
        remaining = min(next_sample, deadline) - clock()
        if remaining > 0 and ready(remaining):
            if clock() >= deadline:
                raise ValueError("opening confirmation timeout")
            return samples, clock() - start


def terminal_ready(timeout):
    if not select.select([sys.stdin], [], [], timeout)[0]:
        return False
    if not sys.stdin.readline():
        raise EOFError("operator input ended")
    return True


def emit(record):
    print(json.dumps(record, sort_keys=True), flush=True)


def confirm(message):
    print(message, file=sys.stderr, flush=True)
    if not sys.stdin.readline():
        raise EOFError("operator input ended")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pid", type=int, required=True, help="Explicit live Quickshell PID")
    parser.add_argument("--mode", choices=("legacy", "retirement-candidate", "combined-candidate", "production"), default="production",
                        help="Trial policy checked against fixed process launch flags")
    parser.add_argument("--page", choices=PAGES, default="repository")
    parser.add_argument("--cycles", type=int, default=3, choices=range(1, 6))
    parser.add_argument("--sample-opening", action="store_true",
                        help="Bounded opening samples and manual ready timing (not frame latency)")
    args = parser.parse_args(argv)
    if args.pid <= 1 or not sys.stdin.isatty():
        parser.error("Explicit live PID and interactive terminal input required")
    uid = os.getuid()
    path = Path("/proc") / str(args.pid)
    initial = None
    try:
        start = identity(path, uid)["start"]
        flags = launch_flags((path / "environ").read_bytes())
        if identity(path, uid)["start"] != start:
            raise ValueError("process replaced during flag inspection")
        validate_launch_policy(args.mode, flags)
        emit({"event": "trial", "pid": args.pid, "startTicks": start,
              "launchFlags": flags,
              "modeDeclared": args.mode, "page": args.page,
              "cycles": args.cycles, "units": "KiB",
              "sampleOpening": args.sample_opening,
              "openingIntervalSeconds": OPEN_SAMPLE_INTERVAL if args.sample_opening else None,
              "openingWindowLimitSeconds": OPEN_WINDOW_LIMIT if args.sample_opening else None,
              "timingBasis": "operator confirmation; not actual UI event",
              "scope": "aggregate Quickshell process, not widget attribution"})

        def sample(cycle, phase, confirmed_at):
            record = observe(path, uid, start)
            record.update(cycle=cycle, phase=phase,
                          secondsSinceConfirmation=round(time.monotonic()-confirmed_at, 3))
            emit(record)
            return metrics(record)

        for cycle in range(1, args.cycles+1):
            confirm(f"Cycle {cycle}/{args.cycles}: close GitW; let the desktop settle. Press Enter.")
            stamp = time.monotonic()
            before = []
            for n in range(3):
                if n:
                    time.sleep(1)
                before.append(sample(cycle, "closed_baseline", stamp))
            baseline = {key: int(statistics.median(row[key] for row in before))
                        for key in before[0]}
            if initial is None:
                initial = baseline.copy()

            opening = None
            if args.sample_opening:
                confirm("Prepare to open the requested page. Press Enter, then immediately open GitW.")
                print(f"Open GitW > {args.page.upper()} now. Press Enter when usable. "
                      "Do not edit or run Git actions. Timeout: 60 seconds.",
                      file=sys.stderr, flush=True)
                samples, elapsed = opening_window(
                    lambda start: sample(cycle, "opening_window", start), terminal_ready)
                opening = {"operatorReadySeconds": round(elapsed, 3),
                           "samples": len(samples),
                           "sampledPeakKiB": sampled_peak(samples)}
                confirm("Wait for data to settle, then press Enter.")
            else:
                confirm(f"Open GitW > {args.page.upper()}. Wait for data to settle. "
                        "Do not edit or run Git actions. Press Enter.")
            stamp = time.monotonic()
            opened = sample(cycle, "settled_open", stamp)

            confirm("Close GitW and immediately press Enter. Leave other widgets alone.")
            stamp = time.monotonic()
            after = {}
            for offset in (1, 5, 30):
                time.sleep(max(0, stamp+offset-time.monotonic()))
                after = sample(cycle, f"post_close_{offset}s", stamp)
            emit({"event":"cycle_summary", "cycle":cycle,
                  "metrics":summarize(baseline, opened, after, initial),
                  "opening": opening})
        emit({"event":"complete", "pid":args.pid, "startTicks":start,
              "cycles":args.cycles})
        return 0
    except (OSError, ValueError, IndexError, EOFError, KeyboardInterrupt) as exc:
        # No recovery command, signal, restart, or replacement process selection.
        emit({"event":"incomplete", "reason":type(exc).__name__, "pid":args.pid})
        print("Trial stopped; do not compare incomplete runs.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
