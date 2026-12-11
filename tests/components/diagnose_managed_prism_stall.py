#!/usr/bin/env python3
"""Failure-only diagnostics in a disposable native test scene.

Never modifies checkout sources. A successful diagnostic cannot waive the
unmodified candidate's failure. Each variant changes exactly one composition
property (or both selection bindings in the explicit combined control).
"""
import os
from pathlib import Path
import signal
import shutil
import subprocess
import sys

def replace_once(path, old, new):
    source = path.read_text()
    if source.count(old) != 1:
        raise RuntimeError(f"expected one diagnostic anchor in {path.name}: {old}")
    path.write_text(source.replace(old, new, 1))

def prepare(scene, mode):
    chrome = scene / "components/WidgetChrome.qml"
    popup = scene / "components/SoulPopup.qml"
    text = scene / "components/SoulPopupText.qml"
    if mode in ("outer-selection-off", "both-selection-off"):
        replace_once(chrome, "selected: root.prismOpen", "selected: false")
    if mode in ("inner-selection-off", "both-selection-off"):
        replace_once(popup, "selected: root.prismHelpOpen", "selected: false")
    if mode == "ancestor-clip-off":
        replace_once(chrome, "    clip: true\n    function requestSize", "    clip: false\n    function requestSize")
    if mode == "text-glow-off":
        replace_once(text, "property bool glowEnabled: true", "property bool glowEnabled: false")

def stack(scene):
    executable = shutil.which("quickshell")
    if not executable:
        raise RuntimeError("missing quickshell")
    args = ["gdb", "--batch", "--nx", "-ex", "set pagination off",
            "-ex", "set confirm off", "-ex", "set debuginfod enabled off",
            "-ex", "set startup-with-shell off", "-ex", "run",
            "-ex", "thread apply all bt 24", "-ex", "kill",
            "--args", executable, "--no-color", "-p", str(scene / "shell.qml")]
    process = subprocess.Popen(args, stdout=subprocess.PIPE,
                               stderr=subprocess.STDOUT, text=True,
                               start_new_session=True)
    interrupted = False
    try:
        try:
            output, _ = process.communicate(timeout=10)
        except subprocess.TimeoutExpired:
            interrupted = True
            process.send_signal(signal.SIGINT)
            try:
                output, _ = process.communicate(timeout=8)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                output, _ = process.communicate()
        print("PRISM_STACK_BEGIN", flush=True)
        print(output, flush=True)
        print(f"PRISM_STACK_END exit={process.returncode} interrupted={interrupted}", flush=True)
    finally:
        if process.poll() is None:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()

if __name__ == "__main__":
    scene = Path(sys.argv[1]).resolve()
    mode = sys.argv[2]
    if mode == "stack":
        stack(scene)
    else:
        prepare(scene, mode)
