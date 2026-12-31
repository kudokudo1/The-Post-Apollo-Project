#!/usr/bin/env python3
"""Fixed, explicit desktop handoff; no inspection or mutation of connections.

A started process is not a window receipt. Preserve independent GUI lifetime,
report immediate launch/exit failures, and never invoke a shell or auto-retry.
"""
import json
import os
import subprocess
from pathlib import Path

EDITOR = Path("/usr/bin/nm-connection-editor")
START_WINDOW = .45


def launch(editor=EDITOR, spawn=subprocess.Popen):
    # The production entry point accepts no arguments. The injectable pure
    # function is used solely by tests with a private fixture executable.
    if not editor.is_file() or not os.access(editor, os.X_OK):
        return {"ok": False, "state": "missing"}
    try:
        child = spawn([str(editor)], stdin=subprocess.DEVNULL,
                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                      start_new_session=True, close_fds=True)
    except OSError:
        return {"ok": False, "state": "start-failed"}
    try:
        code = child.wait(timeout=START_WINDOW)
    except subprocess.TimeoutExpired:
        return {"ok": True, "state": "started"}
    if code == 0:
        return {"ok": True, "state": "handed-off"}
    return {"ok": False, "state": "failed", "exitCode": code}


if __name__ == "__main__":
    # Refuse unexpected argv; this is not a configurable command launcher.
    import sys
    if len(sys.argv) != 1:
        raise SystemExit(2)
    print(json.dumps(launch(), separators=(",", ":")), flush=True)
