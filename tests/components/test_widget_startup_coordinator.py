#!/usr/bin/env python3
import os, re, shutil, subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
shell = (root / "shell.qml").read_text()
hospital = (root / "widgets/HospitalW.qml").read_text()
assert "function() { apolloSongLayouts.armStartupRestore(); }" in shell
assert "function() { appControlHost.prepare(); }" in shell
assert re.search(r"id: apolloSongLayouts[^}]*restoreMyDefaultAtStartup: true[^}]*startupAfterRails: true", shell)
assert shell.count('WidgetLifecycleTiming {') == 3
assert re.search(r'id: attentionCatalogGitService[^}]*discoverOnStartup: false', hospital)
assert 'attentionCatalogGitService.discoverRepos()' in hospital
with tempfile.TemporaryDirectory() as tmp:
    for name in ["WidgetStartupCoordinator.qml", "WidgetLifecycleTiming.qml", "AppControlColdHost.qml", "AppControlEarlyCatalog.js"]:
        shutil.copy(root / "components" / name, tmp)
    for p in (root / "tests/components/fixtures/widget_startup_coordinator").glob("*.qml"):
        shutil.copy(p, tmp)
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QSG_RHI_BACKEND="software",
               QT_QUICK_BACKEND="software", POST_APOLLO_PREWARM_WIDGETS="", POST_APOLLO_STARTUP_COLD_WIDGETS="")
    if shutil.which("quickshell"):
        proc = subprocess.run(["quickshell", "-p", str(Path(tmp)/"shell.qml")], env=env,
                              capture_output=True, text=True, timeout=25)
        out = proc.stdout + proc.stderr
        assert proc.returncode == 0, out
        assert "STARTUP_FAIL" not in out and out.count("STARTUP_PASS") == 7, out
        assert "TypeError" not in out and "ReferenceError" not in out, out
        print("Widget startup gate / compile-only / actual frame fixture: PASS (7 checks)")
    else:
        print("Startup native fixture: SKIP (quickshell unavailable)")
