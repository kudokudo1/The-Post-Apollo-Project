"""Disposable read-only cost/decision pilot using the actual SYSTEM collector.

No production timers, settings, UI, host task mutations or persisted raw samples.
Run only with the explicit disposable guard; measurements are host-specific.
"""
import json
import math
import os
from pathlib import Path
import resource
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "services/system/SystemTelemetry.qml"
MODES = ("", "MEMORY", "CPU,MEMORY,SWAP,STORAGE,GPU")
ROUNDS = 3

def embedded_script():
    line = next(line.strip() for line in SOURCE.read_text().splitlines()
                if line.strip().startswith('return "import glob'))
    return json.loads(line[len("return "):-1])

def child_cpu_ms():
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    return (usage.ru_utime + usage.ru_stime) * 1000

def sample(script, mode, origin):
    before_cpu = child_cpu_ms()
    started = time.monotonic_ns()
    completed = subprocess.run([sys.executable, "-c", script, mode],
                               capture_output=True, timeout=15, check=False)
    ended = time.monotonic_ns()
    cpu_ms = child_cpu_ms() - before_cpu
    if completed.returncode or completed.stderr:
        raise RuntimeError("collector failed (raw output withheld)")
    payload = json.loads(completed.stdout)
    if payload.get("error") or not isinstance(payload.get("system"), list):
        raise RuntimeError("invalid collector observation")
    rows = {row["id"]: row for row in payload["system"]}
    value = rows["system:memory"]["usage"]
    if not isinstance(value, (int, float)) or not math.isfinite(value) or not 0 <= value <= 100:
        raise RuntimeError("invalid memory reading")
    assert rows["system:memory"]["contributorsObserved"] is ("MEMORY" in mode.split(","))
    if not mode:
        assert all(not row["contributors"] for row in rows.values())
    return {"mode": "SUMMARY" if not mode else "MEMORY" if mode == "MEMORY" else "FULL",
            "atMs": (ended-origin)/1e6, "wallMs": (ended-started)/1e6,
            "cpuMs": cpu_ms, "bytes": len(completed.stdout), "memoryPercent": value}

def main():
    if os.environ.get("POST_APOLLO_ADAPTIVE_PILOT") != "CI_DISPOSABLE_ONLY":
        raise SystemExit("Disposable pilot guard required")
    script = embedded_script()
    origin = time.monotonic_ns()
    samples = []
    # Interleave modes to reduce systematic run-order bias.
    for turn in range(ROUNDS):
        for mode in MODES[turn:] + MODES[:turn]:
            samples.append(sample(script, mode, origin))
    # Pass only coarse measurements and costs, never raw process rows or argv.
    shadow = subprocess.run(["node", str(ROOT / "tests/cpuplus/adaptive_shadow_replay.cjs")],
                            input=json.dumps(samples), text=True, capture_output=True,
                            timeout=10, check=True)
    decisions = json.loads(shadow.stdout)
    assert len(decisions) == len(samples)
    for mode in ("SUMMARY", "MEMORY", "FULL"):
        rows = [s for s in samples if s["mode"] == mode]
        print(json.dumps({"mode": mode, "samples": len(rows),
              "medianWallMs": round(statistics.median(s["wallMs"] for s in rows), 3),
              "medianChildCpuMs": round(statistics.median(s["cpuMs"] for s in rows), 3),
              "maxWallMs": round(max(s["wallMs"] for s in rows), 3),
              "medianPayloadBytes": int(statistics.median(s["bytes"] for s in rows))}))
    print(json.dumps({"shadow": decisions, "productionScheduleChanged": False}))
    print("ADAPTIVE_SHADOW_PILOT_PASS")

if __name__ == "__main__":
    main()
