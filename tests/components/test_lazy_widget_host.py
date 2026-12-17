#!/usr/bin/env python3
"""Memory PR 1: AppControl and Git are built on first open, never torn down.

Source contract for the resident host and its shell wiring, plus a native
offscreen Quickshell run of the host's build/sync semantics (skipped when
quickshell is not installed).
"""
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
host = (ROOT / "components/LazyWidgetHost.qml").read_text()
shell = (ROOT / "shell.qml").read_text()
git = (ROOT / "widgets/GitW.qml").read_text()
appcontrol = (ROOT / "widgets/AppControlW.qml").read_text()

# No teardown: active only latches on first open or the prewarm env flag.
assert "active: host.everOpened || host.prewarmed" in host
assert "everOpened = false" not in host
assert "loader.active ? loader.item : null" in host
assert "loader.loading = true" in host
assert 'Quickshell.env("POST_APOLLO_PREWARM_WIDGETS")' in host
assert "LazyLoader {" in host and "Loader {" not in host.replace("LazyLoader {", "")
assert "LazyWidgetHost 1.0 LazyWidgetHost.qml" in (ROOT / "components/qmldir").read_text()

# Git map never follows ordinary shell/control demand by itself.
assert 'readonly property bool controlMapDemand: controlPageDemand && controlMapFrameReady' in git
assert '&& controlMapLoader.viewportExposed' in git
assert 'readonly property bool requested: root.controlMapDemand' in git
assert 'operatorActive: controlMapLoader.requested' in git
assert 'controlMapFrameReady = false' in git
assert 'SHOW BRANCH MAP' not in git and 'HIDE BRANCH MAP' not in git
assert 'target.open();' in host.split("function completeColdHandoff()", 1)[1]
assert 'OPENING GIT…' in shell

# The windows are declared only inside their hosts' components.
for host_id, widget, window_id in (("appControlHost", "AppControlW", "appControlWindow"),
                                   ("gitHost", "GitW", "gitWindow")):
    pattern = (r"LazyWidgetHost \{\s*id: " + host_id + r"\s*widgetId: \"\w+\"\s*"
               r"(?:asynchronousFirstOpen: true\s*)?component: Component \{\s*" + widget + r" \{\s*id: " + window_id)
    assert re.search(pattern, shell), host_id
    assert shell.count(widget + " {") == 1, widget
# Outside the components the shell reaches the windows only through hosts.
assert "appControlWindow.menuOpen" not in shell.replace("appControlWindow.menuOpen = !", "")
assert "gitFullscreenReference: gitHost.window" in shell
assert "appControlAvailable: appControlHost !== null" in shell
assert "appControlWindow: appControlHost\n" in shell        # bar button
assert "appControlWindow: appControlHost.window" in shell   # CPU++

# IPC must answer before the first build: the handler lives in the shell.
assert 'target: "appControl"' in shell
assert 'target: "appControl"' not in appcontrol
# CPU++ borrows AppControl helpers, so opening CPU++ builds AppControl.
assert re.search(r"target: cpuPlusWindow\s*function onMenuOpenChanged\(\) \{\s*"
                 r"if \(cpuPlusWindow\.menuOpen\)\s*appControlHost\.build\(\);", shell)

quickshell = shutil.which("quickshell")
if quickshell:
    with tempfile.TemporaryDirectory() as tmp:
        shutil.copy(ROOT / "components/LazyWidgetHost.qml", tmp)
        shutil.copy(ROOT / "tests/components/fixtures/lazy_widget_host/shell.qml", tmp)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen",
                   POST_APOLLO_PREWARM_WIDGETS="other, warm")
        run = subprocess.run([quickshell, "-p", str(Path(tmp) / "shell.qml")],
                             capture_output=True, text=True, timeout=60, env=env)
        out = run.stdout + run.stderr
        passed = re.findall(r"PASS ([^\n\x1b]+)", out)
        failed = re.findall(r"FAIL ([^\n\x1b]+)", out)
        assert not failed, failed
        assert len(passed) == 14, (passed, out[-2000:])
        assert "TypeError" not in out, out[-2000:]
    print("LazyWidgetHost native fixture: PASS (14 checks)")
else:
    print("LazyWidgetHost native fixture: SKIP (no quickshell)")
print("LazyWidgetHost contract: PASS")
