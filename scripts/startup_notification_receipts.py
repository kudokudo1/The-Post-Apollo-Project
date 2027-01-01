#!/usr/bin/python3
"""Bounded private handoff from the explicit startup witness to Apollo history."""
import argparse
import json
import os
from pathlib import Path
import re
import stat
import sys
import tempfile
import time
sys.path.insert(0, str(Path(__file__).resolve().parent))
import startup_milestones as milestones

ID = re.compile(r"[0-9a-f]{32}")
MAX_RECEIPTS = 32
MAX_BYTES = 8192
MAX_HISTORY_BYTES = 128 * 1024 * 1024
TASKS = ("spawn", "config", "top", "dock")


def root():
    base = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    return base / "post-apollo" / "startup-receipts"


def directory(create=False):
    p = root()
    if create:
        p.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        s = p.lstat()
    except FileNotFoundError:
        return None
    if not stat.S_ISDIR(s.st_mode) or s.st_uid != os.getuid() or s.st_mode & 0o077:
        raise ValueError("Unsafe startup receipt directory")
    return p


def integer(v, lo, hi):
    return type(v) is int and lo <= v <= hi


def valid(row):
    keys = {"version", "generation", "completedAt", "elapsedMs", "outcome", "status", "popupSuppressed", "rows"}
    if not isinstance(row, dict) or row.get("version") not in (1, 2):
        return False
    if set(row) != (keys | {"milestones"} if row["version"] == 2 else keys):
        return False
    if not isinstance(row["generation"], str) or not ID.fullmatch(row["generation"]):
        return False
    if not integer(row["completedAt"], 1, 2**53-1) or not integer(row["elapsedMs"], 0, 24*60*60*1000):
        return False
    if row["version"] == 2 and not milestones.valid(row["milestones"], row["elapsedMs"]):
        return False
    if row["outcome"] not in ("ready", "failed", "incomplete") or type(row["popupSuppressed"]) is not bool:
        return False
    if not isinstance(row["status"], str) or not re.fullmatch(r"[A-Za-z0-9 +/()_-]{1,160}", row["status"]):
        return False
    if not isinstance(row["rows"], list) or len(row["rows"]) != 4:
        return False
    for key, item in zip(TASKS, row["rows"]):
        if not isinstance(item, dict) or set(item) != {"key", "status", "percent", "elapsedMs"} or item["key"] != key:
            return False
        if item["status"] not in ("ready", "failed", "unfinished", "not-started") or not integer(item["percent"], 0, 100):
            return False
        if item["elapsedMs"] is not None and not integer(item["elapsedMs"], 0, row["elapsedMs"]):
            return False
        if item["status"] == "ready" and (item["percent"] != 100 or item["elapsedMs"] is None):
            return False
        if item["status"] == "not-started" and (item["percent"] != 0 or item["elapsedMs"] is not None):
            return False
    return row["outcome"] != "ready" or all(x["status"] == "ready" for x in row["rows"])


def from_report(report, generation, suppressed, completed_at=None):
    if report.ended is None:
        raise ValueError("Startup report not terminal")
    elapsed = max(0, round(report.elapsed(report.ended) * 1000))
    rows = []
    for key, (_, _, status, seconds, fraction, failed) in zip(TASKS, report.rows(report.ended)):
        rows.append({"key": key, "status": "failed" if failed else "not-started" if seconds is None else "ready" if fraction == 1 else "unfinished",
                     "percent": round(fraction * 100), "elapsedMs": None if seconds is None else min(elapsed, max(0, round(seconds*1000)))})
    outcome = "ready" if report.ready else "incomplete" if report.reason and "not verified" in report.reason else "failed"
    result = {"version": 1, "generation": generation, "completedAt": completed_at if completed_at is not None else time.time_ns() // 1_000_000,
              "elapsedMs": elapsed, "outcome": outcome, "status": report.label(),
              "popupSuppressed": bool(suppressed), "rows": rows}
    if report.milestones:
        result.update(version=2, milestones=report.milestones)
    if not valid(result):
        raise ValueError("Invalid terminal startup receipt")
    return result


def read(path):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        s = os.fstat(fd)
        if not stat.S_ISREG(s.st_mode) or s.st_uid != os.getuid() or s.st_mode & 0o077 or s.st_size > MAX_BYTES:
            raise ValueError("Unsafe startup receipt")
        data = os.read(fd, MAX_BYTES+1)
    finally:
        os.close(fd)
    row = json.loads(data)
    if not valid(row) or path.name != row["generation"]+".json":
        raise ValueError("Invalid startup receipt")
    return row


def fsync_dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try: os.fsync(fd)
    finally: os.close(fd)


def write(row):
    if not valid(row):
        raise ValueError("Invalid startup receipt")
    p = directory(True)
    target = p / (row["generation"]+".json")
    if target.exists():
        if read(target) == row:
            return
        raise ValueError("Generation already has a different receipt")
    if sum(1 for f in p.iterdir() if ID.fullmatch(f.stem) and f.suffix == ".json") >= MAX_RECEIPTS:
        raise ValueError("Receipt spool full; existing reports retained")
    fd, temporary = tempfile.mkstemp(prefix=".receipt-", dir=p)
    try:
        with os.fdopen(fd, "wb") as out:
            out.write(json.dumps(row, separators=(",", ":")).encode()+b"\n")
            out.flush(); os.fsync(out.fileno())
        os.link(temporary, target, follow_symlinks=False)
        fsync_dir(p)
    finally:
        Path(temporary).unlink(missing_ok=True)


def scan():
    p = directory()
    if p is None:
        return []
    out = []
    for f in sorted(p.iterdir()):
        if f.suffix != ".json" or not ID.fullmatch(f.stem):
            continue
        if len(out) >= MAX_RECEIPTS:
            break
        try:
            out.append(read(f))
        except (ValueError, OSError):
            continue
    return sorted(out, key=lambda r: (r["completedAt"], r["generation"]))


def ack(generation, history=None, discard=False):
    if not ID.fullmatch(generation):
        return False
    p = directory()
    if p is None or not (p/(generation+".json")).exists():
        return True
    f = p/(generation+".json")
    row = read(f)
    if not discard:
        # Read only the exact local notification history, never write it.
        if history is None or history.name != "notifications-history.json":
            return False
        try:
            fd = os.open(history, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        except OSError:
            return False
        try:
            s = os.fstat(fd)
            if not stat.S_ISREG(s.st_mode) or s.st_uid != os.getuid() or s.st_size > MAX_HISTORY_BYTES:
                return False
            with os.fdopen(fd, "rb", closefd=False) as stream:
                doc = json.load(stream)
        finally:
            os.close(fd)
        rows = doc if isinstance(doc,list) else doc.get("notifications",[])
        if not any(isinstance(x,dict) and x.get("id") == "apollo-startup-"+generation
                   and x.get("sourceId") == "apollo-startup"
                   and isinstance(x.get("context"),dict)
                   and x["context"].get("generation") == generation
                   and x["context"].get("elapsedMs") == row["elapsedMs"]
                   and x["context"].get("outcome") == row["outcome"]
                   and (row["version"] == 1 or x["context"].get("milestones") == row["milestones"]) for x in rows):
            return False
    f.unlink();fsync_dir(p)
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=["scan","ack","discard"])
    parser.add_argument("generation", nargs="?")
    parser.add_argument("history", nargs="?", type=Path)
    args = parser.parse_args()
    try:
        if args.operation == "scan":
            print(json.dumps(scan(), separators=(",", ":")))
            return 0
        return 0 if ack(args.generation or "", args.history, args.operation=="discard") else 1
    except (OSError, ValueError, TypeError, AttributeError):
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
