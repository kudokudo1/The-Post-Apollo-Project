"""Read-only baseline pilot. No loop, subprocess, persistence or production caller.

Caller owns cadence and previous sample. Monotonic timestamps are read bounds,
not claims of simultaneous kernel measurements. Linux procfs only.
"""
import time
from pathlib import Path

def read_text(root, name):
    try:
        return (root / name).read_text(encoding="ascii")
    except (OSError, UnicodeError):
        return ""

def parse_stat(text):
    cpu = tasks = None
    for line in text.splitlines():
        fields = line.split()
        if not fields:
            continue
        try:
            if fields[0] == "cpu" and len(fields) >= 9:
                ticks = tuple(int(x) for x in fields[1:9])
                if all(x >= 0 for x in ticks):
                    cpu = ticks
            elif fields[0] == "processes" and len(fields) == 2:
                value = int(fields[1])
                tasks = value if value >= 0 else None
        except ValueError:
            continue
    return cpu, tasks

def parse_memory(text):
    fields = {}
    for line in text.splitlines():
        key, sep, tail = line.partition(":")
        if not sep or key not in ("MemTotal", "MemAvailable", "SwapTotal", "SwapFree"):
            continue
        parts = tail.split()
        if len(parts) != 2 or parts[1] != "kB":
            continue
        try:
            value = int(parts[0])
            if value >= 0:
                fields[key] = value * 1024
        except ValueError:
            continue
    def used(total, free):
        t, f = fields.get(total), fields.get(free)
        if t is None or f is None or f > t or t <= 0:
            return None
        return 100 * (t - f) / t
    return {"memoryPercent": used("MemTotal", "MemAvailable"),
            "availableBytes": fields.get("MemAvailable"),
            "swapPercent": used("SwapTotal", "SwapFree"),
            "swapActive": None if "SwapTotal" not in fields else fields["SwapTotal"] > 0}

def parse_pressure(text):
    result = {"someTotalUs": None, "fullTotalUs": None}
    for line in text.splitlines():
        fields = line.split()
        if not fields or fields[0] not in ("some", "full"):
            continue
        for field in fields[1:]:
            if field.startswith("total="):
                try:
                    value = int(field[6:])
                    if value >= 0:
                        result[fields[0] + "TotalUs"] = value
                except ValueError:
                    pass
    return result

def sample(root=Path("/proc"), clock=time.monotonic_ns):
    start = clock()
    cpu, tasks = parse_stat(read_text(root, "stat"))
    memory = parse_memory(read_text(root, "meminfo"))
    pressure = {kind: parse_pressure(read_text(root, "pressure/" + kind))
                for kind in ("cpu", "memory", "io")}
    end = clock()
    return {"clock": "monotonic", "startNs": start, "endNs": end,
            "cpuTicks": cpu, "tasksCreated": tasks, "memory": memory,
            "pressure": pressure}

def rates(previous, current, max_gap_ms):
    result = {"cpuPercent": None, "taskCreationsPerSecond": None,
              "pressurePercent": {k: {"some": None, "full": None}
                                  for k in ("cpu", "memory", "io")}}
    if not previous or not current or max_gap_ms <= 0:
        return result
    if previous["clock"] != "monotonic" or current["clock"] != "monotonic":
        return result
    if current["startNs"] < previous["endNs"]:
        return result
    dt = ((current["startNs"] - previous["startNs"])
          + (current["endNs"] - previous["endNs"])) / 2 / 1e9
    if dt <= 0 or dt * 1000 > max_gap_ms:
        return result
    a, b = previous["cpuTicks"], current["cpuTicks"]
    if a is not None and b is not None:
        delta = [y-x for x,y in zip(a,b)]
        if all(x >= 0 for x in delta) and sum(delta) > 0:
            result["cpuPercent"] = 100 * (sum(delta)-delta[3]-delta[4])/sum(delta)
    a, b = previous["tasksCreated"], current["tasksCreated"]
    if a is not None and b is not None and b >= a:
        result["taskCreationsPerSecond"] = (b-a)/dt
    for kind in result["pressurePercent"]:
        for scope in ("some", "full"):
            key = scope + "TotalUs"
            a, b = previous["pressure"][kind][key], current["pressure"][kind][key]
            if a is not None and b is not None and b >= a:
                percent = (b-a)/1e6/dt*100
                if percent <= 100:
                    result["pressurePercent"][kind][scope] = percent
    return result
