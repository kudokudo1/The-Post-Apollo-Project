"""Bounded optional CPU detail for SystemTelemetry's existing acquisition.

No independent loop, process census, command line, environment or file data.
Only host PSI and the explicitly selected same-birth process's task stats.
"""
import os
import time
from pathlib import Path
from baseline_reader import parse_pressure, rates

MAX_TASKS = 128
MAX_ROWS = 32
MAX_GAP_MS = 3000

def stat(root, pid, report=False):
    try:
        with root.open("rb") as stream:
            raw = stream.read(4097)
        if len(raw) > 4096:
            return None
        head, sep, tail = raw.rpartition(b") ")
        prefix = str(pid).encode("ascii") + b" ("
        fields = tail.split()
        if not sep or not head.startswith(prefix) or len(fields) < 20 or fields[0] in (b"Z", b"X"):
            return None
        ticks = int(fields[11]) + int(fields[12])
        birth = int(fields[19])
        count = int(fields[17])
        if ticks < 0 or birth <= 0 or count <= 0:
            return None
        # Only the short kernel comm, never cmdline, environment or file content.
        comm = head[len(prefix):].decode("utf-8", "replace")
        comm = "".join(ch if ch.isprintable() else "?" for ch in comm)[:64]
        return {"birth": birth, "ticks": ticks, "comm": comm, "count": count}
    except (FileNotFoundError, ProcessLookupError):
        return {"missing": True} if report else None
    except (OSError, ValueError, IndexError):
        return None

def pressure(root, clock):
    begin = clock()
    current = {}
    for kind in ("cpu", "memory", "io"):
        try:
            with (root / "pressure" / kind).open("r", encoding="ascii") as stream:
                current[kind] = parse_pressure(stream.read(4096))
        except (OSError, UnicodeError):
            current[kind] = parse_pressure("")
    return {"clock": "monotonic", "startNs": begin, "endNs": clock(),
            "pressure": current, "cpuTicks": None, "tasksCreated": None}

def selected(root, pid, birth, clock):
    if not pid or not birth:
        return {"status": "idle", "rows": {}, "count": 0, "bounded": False}
    base = root / str(pid)
    initial = stat(base / "stat", pid, True)
    if initial is None:
        return {"status": "unavailable", "rows": {}, "count": 0, "bounded": False}
    if initial.get("missing") or initial["birth"] != birth:
        return {"status": "retired", "rows": {}, "count": 0, "bounded": False}
    count = initial["count"]
    tids = [pid]  # Always retain the main thread even with a bounded inventory.
    try:
        with os.scandir(base / "task") as entries:
            for entry in entries:
                if entry.name.isdecimal() and int(entry.name) != pid:
                    if len(tids) >= MAX_TASKS:
                        break
                    tids.append(int(entry.name))
    except OSError:
        return {"status": "unavailable", "rows": {}, "count": count, "bounded": False}
    rows = {}
    for tid in tids:
        begin = clock()
        row = stat(base / "task" / str(tid) / "stat", tid)
        end = clock()
        if row:
            row["atNs"] = (begin + end) // 2
            rows[tid] = row
    last = stat(base / "stat", pid, True)
    if last is None:
        return {"status": "unavailable", "rows": {}, "count": count, "bounded": False}
    if last.get("missing") or last["birth"] != birth:
        return {"status": "retired", "rows": {}, "count": 0, "bounded": False}
    return {"status": "observed" if rows else "unavailable", "rows": rows,
            "count": last["count"], "bounded": max(count, last["count"]) > len(tids)}

def snapshot(pid=0, birth=0, root=Path("/proc"), clock=time.monotonic_ns):
    return {"pressure": pressure(root, clock), "threads": selected(root, pid, birth, clock)}

def summarize(first, second, pid, birth, tick_hz=None):
    tick_hz = tick_hz or os.sysconf("SC_CLK_TCK")
    p1, p2 = first["pressure"], second["pressure"]
    interval = ((p2["startNs"] + p2["endNs"]) - (p1["startNs"] + p1["endNs"])) / 2e6
    psi = rates(p1, p2, MAX_GAP_MS)["pressurePercent"]
    a, b = first["threads"], second["threads"]
    status = b["status"]
    if a["status"] != "observed" and status == "observed":
        status = "warming"
    rows = []
    for tid, new in b["rows"].items():
        old = a["rows"].get(tid)
        value = None
        dt = None
        if status == "observed" and old and old["birth"] == new["birth"]:
            elapsed_ns = new["atNs"] - old["atNs"]
            delta = new["ticks"] - old["ticks"]
            if 0 < elapsed_ns <= MAX_GAP_MS * 1_000_000 and delta >= 0:
                estimated = 100 * delta * 1e9 / (tick_hz * elapsed_ns)
                # Preserve raw interval estimates, including one-tick
                # quantization above 100%; reject larger inconsistent rates.
                if estimated <= 100 + 100e9 / (tick_hz * elapsed_ns):
                    value = estimated
                    dt = elapsed_ns / 1e6
        name = new["comm"]
        role = "MAIN" if tid == pid else "RENDER NAME" if any(
            key in name.lower() for key in ("render", "scenegraph", "qsg", "rhi")
        ) else "THREAD"
        rows.append({"tid": tid, "startTicks": new["birth"], "comm": name,
                     "role": role, "cpuPercent": value, "intervalMs": dt,
                     "status": "observed" if value is not None else "warming"})
    retired = [{"tid": tid, "startTicks": old["birth"], "comm": old["comm"],
                "role": "MAIN" if tid == pid else "THREAD",
                "cpuPercent": None, "intervalMs": None, "status": "retired"}
               for tid, old in a["rows"].items()
               if status == "observed" and tid not in b["rows"] and not b["bounded"]]
    rows.sort(key=lambda r: (r["cpuPercent"] is None, -(r["cpuPercent"] or 0), r["tid"]))
    # Main is always visible in a bounded output, but remaining rows sorted.
    limit_rows = rows[:MAX_ROWS]
    main = next((r for r in rows if r["tid"] == pid), None)
    if main and main not in limit_rows:
        limit_rows[-1:] = [main]
    limit_rows += retired[:max(0, MAX_ROWS - len(limit_rows))]
    return {"scope": "host", "intervalMs": interval if 0 < interval <= MAX_GAP_MS else None,
            "pressurePercent": psi, "cpuHostFullDefined": False,
            "pid": pid, "startTicks": birth, "threadStatus": status,
            "threadCount": b["count"], "sampledThreads": len(b["rows"]),
            "bounded": a["bounded"] or b["bounded"] or len(rows) + len(retired) > MAX_ROWS,
            "threads": limit_rows}
