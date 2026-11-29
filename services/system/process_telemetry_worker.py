#!/usr/bin/env python3
"""G5 candidate: demand-driven, read-only mini telemetry over inherited pipes.

Not launched by the shell. One request in flight, no timers, no filesystem
writes, no network listener, no subprocesses, no privilege changes.
"""
import json
import math
import os
import sys
import time

VERSION = 1
MAX_ROWS = 4096
MAX_LINE = 2 * 1024 * 1024
MAX_REPLY = 8 * 1024 * 1024
MAX_SAFE = (1 << 53) - 1
MAX_PID = (1 << 31) - 1


def exact_int(value, upper=MAX_SAFE):
    return type(value) is int and 0 < value <= upper


def read_text(path, limit=65536):
    with open(path, "r", encoding="utf-8", errors="replace") as source:
        data = source.read(limit + 1)
    if len(data) > limit:
        raise ValueError("proc observation too large")
    return data


def stat_fields(pid):
    raw = read_text(f"/proc/{pid}/stat")
    end = raw.rfind(")")
    if end < 0 or not raw.startswith(str(pid) + " ("):
        raise ValueError("invalid stat")
    fields = raw[end + 2:].split()
    if len(fields) < 20:
        raise ValueError("incomplete stat")
    start = int(fields[19])
    ticks = int(fields[11]) + int(fields[12])
    if not exact_int(start) or not 0 <= ticks <= MAX_SAFE:
        raise ValueError("invalid counters")
    return start, ticks


def observed_values(path, keys):
    result = {key: None for key in keys}
    seen = set()
    try:
        for line in read_text(path).splitlines():
            key, sep, rest = line.partition(":")
            if not sep or key not in result or key in seen:
                continue
            seen.add(key)
            try:
                value = int(rest.split()[0])
                if 0 <= value <= MAX_SAFE:
                    result[key] = value
            except (ValueError, IndexError):
                pass
    except (OSError, ValueError):
        pass
    return result


def elapsed_text(seconds):
    seconds = max(0, int(seconds))
    days, rem = divmod(seconds, 86400)
    hours, rem = divmod(rem, 3600)
    minutes, secs = divmod(rem, 60)
    clock = f"{hours:02d}:{minutes:02d}:{secs:02d}"
    return f"{days}-{clock}" if days else clock


def validate_request(request, last_id):
    if not isinstance(request, dict) or set(request) != {"v", "id", "kind", "items"}:
        raise ValueError("invalid request fields")
    if type(request["v"]) is not int or request["v"] != VERSION:
        raise ValueError("unsupported version")
    if not exact_int(request["id"]) or request["id"] <= last_id:
        raise ValueError("invalid request sequence")
    if request["kind"] != "mini":
        raise ValueError("unsupported measurement")
    items = request["items"]
    if not isinstance(items, list) or len(items) > MAX_ROWS:
        raise ValueError("invalid batch size")
    seen = set()
    for item in items:
        if not isinstance(item, dict) or set(item) - {"pid", "startTicks", "comm", "fallbackCpu"}:
            raise ValueError("invalid item fields")
        pid, birth = item.get("pid"), item.get("startTicks")
        # Unknown births remain in the legacy census but must not be sampled.
        if not exact_int(pid, MAX_PID) or pid <= 1 or not exact_int(birth) or pid in seen:
            raise ValueError("invalid or duplicate process identity")
        seen.add(pid)
        comm, cpu = item.get("comm", ""), item.get("fallbackCpu", 0)
        if not isinstance(comm, str) or len(comm) > 256:
            raise ValueError("invalid process label")
        if type(cpu) not in (int, float) or not 0 <= cpu <= 100 or not math.isfinite(cpu):
            raise ValueError("invalid fallback CPU")
    return items


def collect_mini(items):
    clk = os.sysconf("SC_CLK_TCK")
    uptime = float(read_text("/proc/uptime").split()[0])
    if clk <= 0 or not math.isfinite(uptime) or uptime < 0:
        raise ValueError("invalid system clock")
    mem_total = observed_values("/proc/meminfo", ("MemTotal",))["MemTotal"]
    rows, unavailable = [], []
    for item in items:
        pid, expected = item["pid"], item["startTicks"]
        try:
            cpu_begin = time.monotonic_ns() // 1000
            start, ticks = stat_fields(pid)
            cpu_end = time.monotonic_ns() // 1000
            if start != expected:
                unavailable.append({"pid": pid, "startTicks": expected, "reason": "birth-mismatch"})
                continue
            rss_begin = time.monotonic_ns() // 1000
            rss = observed_values(f"/proc/{pid}/status", ("VmRSS",))["VmRSS"]
            rss_end = time.monotonic_ns() // 1000
            io_begin = time.monotonic_ns() // 1000
            io = observed_values(f"/proc/{pid}/io", ("read_bytes", "write_bytes"))
            io_end = time.monotonic_ns() // 1000
            comm = item.get("comm", "").strip()
            if not comm:
                try:
                    comm = read_text(f"/proc/{pid}/comm", 256).strip()
                except (OSError, ValueError):
                    comm = "PROCESS"
            final, _ = stat_fields(pid)
            if final != start:
                unavailable.append({"pid": pid, "startTicks": expected, "reason": "birth-mismatch"})
                continue
            age = max(0.0, uptime - start / clk)
            mem = rss / mem_total * 100 if rss is not None and mem_total else None
            rows.append({"pid": pid, "startTicks": start, "comm": comm, "ticks": ticks,
                         "tickRate": clk, "read": io["read_bytes"], "write": io["write_bytes"],
                         "rss": rss, "mem": mem, "ageSeconds": age, "elapsed": elapsed_text(age),
                         "fallbackCpu": item.get("fallbackCpu", 0),
                         "cpuReadStartUs": cpu_begin, "cpuReadEndUs": cpu_end,
                         "rssReadStartUs": rss_begin, "rssReadEndUs": rss_end,
                         "ioReadStartUs": io_begin, "ioReadEndUs": io_end})
        except (OSError, ValueError, IndexError):
            unavailable.append({"pid": pid, "startTicks": expected, "reason": "unavailable"})
    return rows, unavailable


def send(reply):
    encoded = json.dumps(reply, ensure_ascii=True, allow_nan=False,
                         separators=(",", ":")).encode("ascii")
    if len(encoded) > MAX_REPLY:
        encoded = json.dumps({"v": VERSION, "id": reply["id"], "ok": False,
                              "error": "reply too large"}, separators=(",", ":")).encode("ascii")
    sys.stdout.buffer.write(encoded + b"\n")
    sys.stdout.buffer.flush()


def serve():
    last_id = 0
    while True:
        raw = sys.stdin.buffer.readline(MAX_LINE + 1)
        if not raw:
            return 0
        # Close on oversized or unterminated framing instead of losing sync.
        if len(raw) > MAX_LINE or not raw.endswith(b"\n"):
            return 2
        request_id = None
        try:
            request = json.loads(raw)
            if isinstance(request, dict) and exact_int(request.get("id")):
                request_id = request["id"]
            items = validate_request(request, last_id)
            last_id = request_id
        except (ValueError, UnicodeError, RecursionError):
            send({"v": VERSION, "id": request_id, "ok": False, "error": "invalid request"})
            continue
        started = time.monotonic_ns()
        try:
            rows, unavailable = collect_mini(items)
            send({"v": VERSION, "id": request_id, "ok": True, "kind": "mini",
                  "durationNs": time.monotonic_ns() - started,
                  "rows": rows, "unavailable": unavailable})
        except (OSError, ValueError, IndexError, OverflowError):
            send({"v": VERSION, "id": request_id, "ok": False, "error": "acquisition unavailable"})


if __name__ == "__main__":
    try:
        raise SystemExit(serve())
    except BrokenPipeError:
        # Parent disconnected. Do not retry or spawn another worker.
        os._exit(0)
