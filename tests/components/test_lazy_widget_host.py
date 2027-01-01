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
assert 'Quickshell.env("POST_APOLLO_STARTUP_COLD_WIDGETS")' in host
assert 'readonly property bool prewarmed: !host.startupCold && host.listed' in host
assert 'value.trim() === id' in host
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

# Git keeps its inline LazyLoader. AppControl is a URL-only dependency
# resolved by a single asynchronous mount owner after demand.
assert re.search(r'LazyWidgetHost \{\s*id: gitHost\s*widgetId: "git"\s*'
                 r'asynchronousFirstOpen: true\s*component: Component \{\s*GitW \{', shell)
assert shell.count("GitW {") == 1
assert "AppControlW {" not in shell
assert 'sourceUrl: Qt.resolvedUrl("widgets/AppControlShellMount.qml")' in shell
assert 'visible: appControlHost.showPlaceholder || waitingForFrame' in shell
panel = (ROOT / "components/AppControlPanel.qml").read_text()
appcontrol = (ROOT / "widgets/AppControlW.qml").read_text()
assert "AppControlPanel {" in appcontrol and "AppControlPanel {" in shell
assert "anchors.margins: appControlWindow.chassisInset" in appcontrol
assert "anchors.margins: appControlPreview.chassisInset" in shell
assert "screen: appControlMountBindings.output" in shell
assert "readonly property var output: shellRoot.screen" in shell
assert "standardWidth: 834" in panel and "margins { top:chassisPlacement?chassisPlacement.top:-3; left:chassisPlacement?chassisPlacement.left:2 }" in panel
assert "chassisSizeTick: appControlHost.window?.placementOwner?.ready ? appControlHost.window.chassisSizeTick : savedAppTick" in shell
assert "previewPlacement(savedAppGeometry?.position)" in shell
external = (ROOT / "components/AppControlColdHost.qml").read_text()
mount = (ROOT / "widgets/AppControlShellMount.qml").read_text()
assert 'Qt.createComponent(sourceUrl, Component.Asynchronous, host)' in external
assert 'incubateObject(host, { shellBindings: shellBindings }, Qt.Asynchronous)' in external
assert "screen: shellBindings.output" in mount and "function onFrameSwapped()" in mount
assert 'initialOpenMode: shellBindings.earlyMode' in mount
# Cold controls live in the real reusable early page, not an inline shell mock.
early_page = (ROOT / "components/AppControlEarlyPage.qml").read_text()
assert "sourceComponent: AppControlEarlyPage {" in shell
assert "host:appControlHost" in shell
assert "host.requestEarlyMode(next)" in early_page
assert "onTriggered:page.chooseMode(modelData.mode)" in early_page
assert "page.host.requestEarlyQuery(text)" in early_page
assert "host.requestEarlyApplication(rows[i].id,false)" in early_page
assert "host.requestEarlyApplication(selectedRow.id,true)" in early_page
assert "acceptEarlyApplicationIntent(intent)" in external and "function acceptEarlyApplicationIntent(intent)" in appcontrol
assert "firstUsefulContentReady" in mount
assert 'explicitEarlyMode === "FAVORITES" ? favoritesModeIndex' in appcontrol
assert 'if (!menuOpen || mountedWindow || loadFailed || queuedRoutes.length > 0' in external
assert "AppControlW {" in mount and 'registry: appControlWindow.shellBindings.registry' in mount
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
                   POST_APOLLO_PREWARM_WIDGETS="other, warm, shelved",
                   POST_APOLLO_STARTUP_COLD_WIDGETS="warming, shelved")
        run = subprocess.run([quickshell, "-p", str(Path(tmp) / "shell.qml")],
                             capture_output=True, text=True, timeout=60, env=env)
        out = run.stdout + run.stderr
        passed = re.findall(r"PASS ([^\n\x1b]+)", out)
        failed = re.findall(r"FAIL ([^\n\x1b]+)", out)
        assert not failed, failed
        assert len(passed) == 18, (passed, out[-2000:])
        assert "TypeError" not in out, out[-2000:]
    print("LazyWidgetHost native fixture: PASS (18 checks)")
    with tempfile.TemporaryDirectory() as tmp:
        fixture = ROOT / "tests/components/fixtures/appcontrol_cold_host"
        for source in fixture.glob("*.qml"):
            shutil.copy(source, tmp)
        shutil.copy(ROOT / "components/AppControlColdHost.qml", tmp)
        shutil.copy(ROOT / "components/AppControlEarlyCatalog.js", tmp)
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", POST_APOLLO_PREWARM_WIDGETS="")
        run = subprocess.run([quickshell, "-p", str(Path(tmp) / "shell.qml")],
                             capture_output=True, text=True, timeout=60, env=env)
        out = run.stdout + run.stderr
        assert not re.findall(r"APP_COLD_FAIL ([^\n]+)", out), out
        assert len(re.findall(r"APP_COLD_PASS ([^\n]+)", out)) == 14, out
        assert "TypeError" not in out and "ReferenceError" not in out, out
    print("AppControl cold host native fixture: PASS (14 checks)")

else:
    print("LazyWidgetHost native fixture: SKIP (no quickshell)")
print("LazyWidgetHost contract: PASS")
