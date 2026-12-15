#!/usr/bin/env python3
"""Read-only, operator-labelled GitW memory A/B trial using the existing observer."""
import argparse
import json
import os
from pathlib import Path
import statistics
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


def emit(record):
    print(json.dumps(record, sort_keys=True), flush=True)


def confirm(message):
    print(message, file=sys.stderr, flush=True)
    if not sys.stdin.readline():
        raise EOFError("operator input ended")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pid", type=int, required=True, help="Explicit live Quickshell PID")
    parser.add_argument("--mode", choices=("legacy", "retirement-candidate"), required=True,
                        help="Operator-declared launch policy; not independently verified")
    parser.add_argument("--page", choices=("repository", "operations"), default="repository")
    parser.add_argument("--cycles", type=int, default=3, choices=range(1, 6))
    args = parser.parse_args(argv)
    if args.pid <= 1 or not sys.stdin.isatty():
        parser.error("Explicit live PID and interactive terminal input required")
    uid = os.getuid()
    path = Path("/proc") / str(args.pid)
    initial = None
    try:
        start = identity(path, uid)["start"]
        emit({"event": "trial", "pid": args.pid, "startTicks": start,
              "modeDeclared": args.mode, "page": args.page,
              "cycles": args.cycles, "units": "KiB",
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
                  "metrics":summarize(baseline, opened, after, initial)})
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
