#!/usr/bin/env python3
"""Explicit, fixed GTK user-service recovery for the existing Kill Restart gate.

No arbitrary units, app termination, process relaunch, automatic retry or raw
portal methods. The ephemeral UI receipt is not authorization on its own:
the exact current service, supported requesting owners and request set are
re-observed immediately before a single systemd user-manager action.
"""
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

spec = importlib.util.spec_from_file_location("app_support_health", Path(__file__).with_name("app_support_health_probe.py"))
probe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(probe)

MAX_REVIEW_MS = 90000
RESTART = ("/usr/bin/systemctl", "--user", "--no-pager", "--no-ask-password",
           "try-restart", probe.SERVICE["unit"])
REVIEW_KEYS = {"serviceId","pid","startTicks","comm","digest","serviceDigest",
               "pendingRequests","observedAtMs"}


def valid_review(receipt, now_ms):
    if not isinstance(receipt,dict) or set(receipt)!=REVIEW_KEYS:
        return False
    return (receipt["serviceId"]==probe.SERVICE["id"]
            and receipt["comm"]=="xdg-desktop-por"
            and type(receipt["pid"]) is int and 1<receipt["pid"]<2**31
            and type(receipt["startTicks"]) is int and receipt["startTicks"]>0
            and type(receipt["pendingRequests"]) is int and 0<receipt["pendingRequests"]<=probe.MAX_PENDING
            and type(receipt["observedAtMs"]) is int
            and 0<=now_ms-receipt["observedAtMs"]<=MAX_REVIEW_MS
            and all(isinstance(receipt[k],str) and re.fullmatch("[0-9a-f]{64}",receipt[k]) for k in ("digest","serviceDigest")))


def same_review(expected, fresh):
    return isinstance(fresh,dict) and set(fresh)==REVIEW_KEYS and all(
        expected[k]==fresh[k] for k in REVIEW_KEYS-{"observedAtMs"})


def restart_once(argv):
    try:
        result=subprocess.run(argv,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL,timeout=8,check=False,
                              env={**os.environ,"LC_ALL":"C","SYSTEMD_COLORS":"0"})
        return result.returncode==0
    except (OSError,subprocess.SubprocessError):
        return False


def recover(expected, observe=probe.observe, read=probe.run_read,
            process=probe.process_identity, restart=restart_once, now_ms=None,
            monotonic=time.monotonic):
    """Return code only; never log private IPC/argv/path or claim an app recovered.

    2: not dispatched; 3: manager action outcome uncertain; 4: command accepted
    but new active backend not verified; 0/6/7: new service verified and
    Desktop pending requests zero/nonzero/unavailable respectively.
    """
    now_ms=int(time.time()*1000) if now_ms is None else now_ms
    if not valid_review(expected,now_ms):
        return 2
    current=observe()
    fresh=current.get("recovery") if isinstance(current,dict) else None
    if not same_review(expected,fresh):
        return 2
    deadline=monotonic()+3
    before=probe.unit_identity(read(list(probe.UNIT),deadline))
    old_process=process(expected["pid"])
    if (before is None or before[0]!=expected["pid"] or not probe.gtk_process(old_process)
            or old_process[0]!=expected["startTicks"]
            or probe.witness_digest([before,old_process])!=expected["serviceDigest"]):
        return 2
    # Systemd offers no compare-and-restart primitive. The exact recheck
    # immediately precedes the fixed active-only manager request; it never
    # starts an inactive unit or signals a numerically recycled PID directly.
    if not restart(list(RESTART)):
        return 3
    deadline=monotonic()+3
    after=probe.unit_identity(read(list(probe.UNIT),deadline))
    if after is None or after[1]==before[1]:
        return 4
    live=process(after[0])
    if not probe.gtk_process(live) or (after[0],live[0])==(before[0],old_process[0]):
        return 4
    bus=probe.BUS+("call",probe.DBUS,"/org/freedesktop/DBus",probe.DBUS)
    owner=probe.unique_owner(read(list(bus+("GetNameOwner","s",probe.GTK_BACKEND)),deadline))
    if (not owner or probe.get_owner_pid(read(list(bus+("GetConnectionUnixProcessID","s",owner)),deadline))!=after[0]
            or probe.unit_identity(read(list(probe.UNIT),deadline))!=after
            or process(after[0])!=live):
        return 4
    pending=probe.pending_paths(read(list(probe.BUS+("--list","tree",probe.DESKTOP)),deadline))
    if probe.unit_identity(read(list(probe.UNIT),deadline))!=after or process(after[0])!=live:
        return 4
    return 7 if pending is None else 6 if pending else 0


def main(argv):
    if len(argv)!=1 or len(argv[0])>2048:
        return 2
    try:
        receipt=json.loads(argv[0])
    except (ValueError,TypeError):
        return 2
    try:
        return recover(receipt)
    except (OSError,ValueError,TypeError,KeyError,IndexError):
        return 3  # outcome unknown; never falsely claim no dispatch or retry


if __name__=="__main__":
    raise SystemExit(main(sys.argv[1:]))
