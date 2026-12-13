#!/usr/bin/env python3
"""Own the existing dictation worker and reap its original Linux descendants.

No recorder or model of its own. A subreaper adopts orphaned descendants,
including separate sessions. Unknown retirement never produces a receipt.
"""
import ctypes
import json
import os
from pathlib import Path
import select
import signal
import subprocess
import sys
import time

UNKNOWN = 75
FAILED = 70
CANCEL_GRACE = 1.5
RETIRE_GRACE = 4.0


def retire_descendants():
    """Kill only adopted direct children; reap before certifying ECHILD."""
    deadline = time.monotonic() + RETIRE_GRACE
    forced = False
    children_path = Path(f"/proc/self/task/{os.getpid()}/children")
    while time.monotonic() < deadline:
        try:
            pid, _ = os.waitpid(-1, os.WNOHANG)
        except ChildProcessError:
            return True, forced
        except InterruptedError:
            continue
        if pid:
            continue
        try:
            for raw in children_path.read_text().split():
                # The unreaped direct child identity cannot be recycled by
                # this single-threaded reaper between enumeration and open.
                try:
                    fd = os.pidfd_open(int(raw))
                except ProcessLookupError:
                    continue
                try:
                    signal.pidfd_send_signal(fd, signal.SIGKILL)
                    forced = True
                except ProcessLookupError:
                    pass
                finally:
                    os.close(fd)
        except (OSError, ValueError, AttributeError):
            return False, forced
        time.sleep(0.02)
    return False, forced


def main():
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(36, 1, 0, 0, 0) != 0:
        return UNKNOWN
    if not hasattr(os, "pidfd_open") or not hasattr(signal, "pidfd_send_signal"):
        return UNKNOWN
    original = Path(__file__).with_name("hospital-live-dictation.py")
    requested_cancel = False

    def stop(_sig, _frame):
        nonlocal requested_cancel
        requested_cancel = True

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        child = subprocess.Popen(
            [sys.executable, str(original), *sys.argv[1:]], stdin=subprocess.PIPE, bufsize=0)
    except OSError:
        return UNKNOWN
    pending = bytearray()
    input_open = True
    stop_sent = False
    cancel_deadline = None

    def send(command):
        try:
            child.stdin.write(command)
            child.stdin.flush()
        except (BrokenPipeError, OSError):
            pass

    try:
        while child.poll() is None:
            if requested_cancel and cancel_deadline is None:
                send(b"CANCEL\n")
                cancel_deadline = time.monotonic() + CANCEL_GRACE
            if cancel_deadline is not None and time.monotonic() >= cancel_deadline:
                child.kill()
                break
            if not input_open:
                time.sleep(0.02)
                continue
            try:
                readable, _, _ = select.select([sys.stdin.fileno()], [], [], 0.02)
                if not readable:
                    continue
                data = os.read(sys.stdin.fileno(), 4096)
            except InterruptedError:
                continue
            if not data:
                input_open = False
                requested_cancel = True
                continue
            pending.extend(data)
            if len(pending) > 4096:
                requested_cancel = True
                input_open = False
                continue
            while b"\n" in pending:
                line, _, rest = pending.partition(b"\n")
                pending[:] = rest
                if line.strip() == b"CANCEL":
                    requested_cancel = True
                elif line.strip() == b"STOP" and not stop_sent and not requested_cancel:
                    send(b"STOP\n")
                    stop_sent = True
    except OSError:
        requested_cancel = True
        if child.poll() is None:
            child.kill()
    finally:
        child.stdin.close()
    # The direct child must be reaped first, so every orphan is ours.
    try:
        code = child.wait(timeout=1.0)
    except subprocess.TimeoutExpired:
        return UNKNOWN
    retired, forced = retire_descendants()
    if not retired:
        return UNKNOWN
    print(json.dumps({"kind": "custody_retired"}), flush=True)
    return FAILED if forced or requested_cancel or code != 0 else 0


if __name__ == "__main__":
    raise SystemExit(main())
