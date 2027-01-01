#!/usr/bin/env python3
"""Evidence-only probe for explicitly supported app-support user services.

No restart, D-Bus method on a portal object, content retrieval or auto-start.
Raw journal messages, request paths/senders and executable paths never leave
this process. The fixed pilot distinguishes a pending Desktop portal request
from proof of a specific GTK backend call.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import time

SERVICE = {"id": "gtk-file-picker", "unit": "xdg-desktop-portal-gtk.service"}
DESKTOP = "org.freedesktop.portal.Desktop"
DBUS = "org.freedesktop.DBus"
BUS = ("/usr/bin/busctl", "--user", "--no-pager", "--no-legend",
       "--auto-start=no", "--timeout=2")
UNIT = ("/usr/bin/systemctl", "--user", "--no-pager", "show", SERVICE["unit"],
        "--property=LoadState,ActiveState,SubState,MainPID,InvocationID,ExecMainStartTimestampMonotonic")
WINDOW_SECONDS = 300
MAX_TIMEOUTS = 200
MAX_PENDING = 256
MAX_SENDERS = 8
REQUEST = re.compile(r"/org/freedesktop/portal/desktop/request/(1_[0-9]+)/[A-Za-z0-9_]+\Z")
KNOWN_APPS = {"/usr/lib/chatgpt/ChatGPT": ("chatgpt", "ChatGPT")}
TIMEOUT_FIELDS = "__REALTIME_TIMESTAMP,__MONOTONIC_TIMESTAMP,_PID,_SYSTEMD_INVOCATION_ID"

def run_read(argv, deadline):
    remaining = deadline - time.monotonic()
    if remaining <= 0:
        return None
    try:
        reply = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               text=True, timeout=min(2.0, remaining), check=False,
                               env={**os.environ, "LC_ALL": "C", "SYSTEMD_COLORS": "0"})
    except (OSError, ValueError, subprocess.SubprocessError):
        return None
    if len(reply.stdout) > 160_000:
        return None
    # systemd journalctl --grep intentionally exits 1 on no match. Only
    # its explicit no-entry witness with no diagnostics is a measured zero.
    if (argv[0] == "/usr/bin/journalctl" and reply.returncode == 1
            and reply.stdout.strip() == "-- No entries --" and not reply.stderr.strip()):
        return ""
    if reply.returncode or "No journal files were found" in reply.stderr:
        return None
    return reply.stdout

def unit_identity(raw):
    if raw is None:
        return None
    rows = dict(line.split("=", 1) for line in raw.splitlines() if "=" in line)
    if rows.get("LoadState") != "loaded" or rows.get("ActiveState") != "active" or rows.get("SubState") != "running":
        return None
    try:
        pid = int(rows["MainPID"])
        start = int(rows["ExecMainStartTimestampMonotonic"])
        invocation = rows["InvocationID"]
        if not 1 < pid < 2**31 or start <= 0 or not re.fullmatch(r"[0-9a-f]{32}", invocation):
            return None
    except (KeyError, ValueError, TypeError):
        return None
    return pid, invocation, start

def timeout_count(raw, identity, now_ms):
    if raw is None:
        return None
    pid, invocation, start = identity
    count = 0
    try:
        for line in raw.splitlines():
            if not line.strip():
                continue
            row = json.loads(line)
            stamp = int(row["__REALTIME_TIMESTAMP"])
            monotonic = int(row["__MONOTONIC_TIMESTAMP"])
            # Restrict to the actual active invocation; monotonic witness
            # prevents PID reuse from making a previous service look hung.
            if (str(row.get("_PID", "")) != str(pid) or monotonic < start
                    or row.get("_SYSTEMD_INVOCATION_ID", invocation) != invocation):
                continue
            if not (now_ms * 1000 - WINDOW_SECONDS * 1_000_000 <= stamp <= now_ms * 1000 + 1_000_000):
                continue
            count += 1
    except (KeyError, TypeError, ValueError):
        return None
    return min(count, MAX_TIMEOUTS)

def pending_paths(raw):
    if raw is None:
        return None
    rows = [line.strip() for line in raw.splitlines() if line.strip()]
    # The actual Desktop object must be present in a complete flat tree.
    # A malformed/partial reply cannot become a false zero or clearance.
    if ("/org/freedesktop/portal/desktop" not in rows
            or any(not re.fullmatch(r"/(?:[A-Za-z0-9_]+(?:/[A-Za-z0-9_]+)*)?", row) for row in rows)):
        return None
    paths = {}
    for value in rows:
        match = REQUEST.fullmatch(value)
        if match:
            paths[value] = ":" + match.group(1).replace("_", ".")
    if len(paths) > MAX_PENDING:
        return None
    return paths

def get_owner_pid(raw):
    match = re.fullmatch(r"u\s+([0-9]+)\s*", raw or "")
    if not match:
        return None
    value = int(match.group(1))
    return value if 1 < value < 2**31 else None

def process_identity(pid):
    """Same-user PID/birth and real executable, for label lookup only."""
    try:
        root = Path("/proc") / str(pid)
        if root.stat().st_uid != os.getuid():
            return None
        stat = (root / "stat").read_text(encoding="utf8")
        fields = stat[stat.rfind(")") + 2:].split()
        birth = int(fields[19])
        exe = os.readlink(root / "exe")
        if birth <= 0 or fields[0] == "Z" or not exe.startswith("/") or exe.endswith(" (deleted)"):
            return None
        return birth, exe
    except (OSError, ValueError, IndexError):
        return None

def observe(run=run_read, process=process_identity, now_ms=None, monotonic=time.monotonic):
    now_ms = int(time.time() * 1000) if now_ms is None else now_ms
    deadline = monotonic() + 8.0
    def call(argv):
        return run(list(argv), deadline)
    def unavailable(reason):
        return {"schema": 1, "serviceId": SERVICE["id"], "state": "unavailable",
                "reason": reason, "observedAtMs": now_ms}
    before = unit_identity(call(UNIT))
    if before is None:
        return unavailable("service-not-active")
    journal = ("/usr/bin/journalctl", "--user", "--user-unit=" + SERVICE["unit"], "--boot=0",
               "--since=-5min", "--grep=Timeout was reached", "--case-sensitive=yes",
               "--no-pager", "--output=json", "--output-fields=" + TIMEOUT_FIELDS,
               "--lines=" + str(MAX_TIMEOUTS + 1))
    recent = timeout_count(call(journal), before, now_ms)
    if recent is None:
        return unavailable("journal-unavailable")
    dbus_call = BUS + ("call", DBUS, "/org/freedesktop/DBus", DBUS)
    if (call(dbus_call + ("NameHasOwner", "s", DESKTOP)) or "").strip() != "b true":
        return unavailable("portal-unavailable")
    tree = BUS + ("--list", "tree", DESKTOP)
    pending = pending_paths(call(tree))
    if pending is None:
        return unavailable("portal-unavailable")
    owners = {}
    # Only evaluate bounded unique D-Bus senders. The portal request path
    # token is used internally for one exact recheck, never emitted.
    for sender in sorted(set(pending.values()))[:MAX_SENDERS]:
        lookup = dbus_call + ("GetConnectionUnixProcessID", "s", sender)
        pid = get_owner_pid(call(lookup))
        first = process(pid) if pid else None
        if first is None:
            continue
        if get_owner_pid(call(lookup)) != pid or process(pid) != first:
            continue
        owners[sender] = (pid, first)
    # Do not alert from vanished requests or a replaced backend. A changed
    # pending set may still be counted correctly from the latest observation,
    # but only previously verified *same leaf* owners are included.
    latest = pending_paths(call(tree))
    if latest is None:
        return unavailable("observation-changed")
    confirmed = {}
    for sender in sorted({sender for leaf, sender in latest.items()
                          if pending.get(leaf) == sender and sender in owners}):
        pid, ident = owners[sender]
        lookup = dbus_call + ("GetConnectionUnixProcessID", "s", sender)
        if get_owner_pid(call(lookup)) == pid and process(pid) == ident:
            confirmed[sender] = ident
    app_counts = {}
    verified = 0
    for leaf, sender in latest.items():
        if pending.get(leaf) != sender or sender not in confirmed:
            continue
        verified += 1
        app = KNOWN_APPS.get(confirmed[sender][1])
        if app:
            app_counts[app] = app_counts.get(app, 0) + 1
    if unit_identity(call(UNIT)) != before:
        return unavailable("observation-changed")
    return {"schema": 1, "serviceId": SERVICE["id"], "state": "observed",
            "servicePid": before[0], "active": True, "timeoutWindowSeconds": WINDOW_SECONDS,
            "recentTimeouts": recent, "pendingRequests": len(latest),
            "verifiedOwnerRequests": verified,
            "apps": [{"id": k[0], "label": k[1], "requests": n}
                     for k, n in sorted(app_counts.items())],
            "observedAtMs": now_ms}

if __name__ == "__main__":
    print(json.dumps(observe(), separators=(",", ":")))
