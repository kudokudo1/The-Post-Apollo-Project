#!/usr/bin/env python3
"""Disposable original-worker stand-in; never opens a device or a model."""
import json
import os
from pathlib import Path
import signal
import sys
import time

root = Path(__file__).resolve().parent
if os.environ.get("SHARED_MIC_FIXTURE") != str(root):
    raise SystemExit("fixture outside temporary test config")

count_path = root / "fixture-count"
count = int(count_path.read_text()) + 1 if count_path.exists() else 1
count_path.write_text(str(count))
print(json.dumps({"kind": "partial", "text": "Synthetic phrase."}), flush=True)
command = sys.stdin.readline().strip()
if command == "STOP":
    print(json.dumps({"kind": "done"}), flush=True)
    time.sleep(0.45)
    if count == 6:
        # Simulate loss of the *disposable* supervisor, not any external PID.
        parent = os.getppid()
        argv = Path(f"/proc/{parent}/cmdline").read_bytes().split(b"\0")
        expected = os.fsencode(root / "hospital-dictation-custody.py")
        if expected not in argv:
            raise SystemExit("unexpected fixture supervisor")
        fd = os.pidfd_open(parent)
        try:
            signal.pidfd_send_signal(fd, signal.SIGKILL)
        finally:
            os.close(fd)
elif command != "CANCEL":
    raise SystemExit(1)
