#!/usr/bin/env python3
"""Independent local descendant retirement witness for the existing dictation worker.
No recorder or model of its own. Linux subreaper owns orphaned descendants even
when they create another process group. Never emit release while a child exists.
"""
import ctypes
import errno
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


def main():
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(36, 1, 0, 0, 0) != 0:  # PR_SET_CHILD_SUBREAPER
        return 70
    original = Path(__file__).with_name("hospital-live-dictation.py")
    # The original worker consumes stdin; no competing reader or new recorder.
    child = subprocess.Popen([sys.executable, str(original), *sys.argv[1:]])
    def stop(_sig, _frame):
        if child.poll() is None:
            child.terminate()
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    code = child.wait()
    deadline = time.monotonic() + 5
    while True:
        try:
            pid, _ = os.waitpid(-1, os.WNOHANG)
        except ChildProcessError:
            # ECHILD is a kernel observation, not a logical completion flag.
            print(json.dumps({"kind": "custody_retired"}), flush=True)
            return code if code >= 0 else 70
        except OSError as exc:
            if exc.errno == errno.EINTR:
                continue
            return 70
        if pid == 0:
            if time.monotonic() >= deadline:
                return 70
            time.sleep(0.02)


if __name__ == "__main__":
    raise SystemExit(main())
