#!/usr/bin/env python3
"""Run actual QML in an isolated offscreen Quickshell CI fixture; no host writes."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
if os.environ.get("POST_APOLLO_MEMORY_UI_SMOKE") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")
with tempfile.TemporaryDirectory(prefix="cpu-memory-ui-") as tmp:
    base = Path(tmp)
    config = base / "scene"
    config.mkdir()
    shutil.copytree(ROOT / "components", config / "components")
    (config / "widgets/cpuplus").mkdir(parents=True)
    for name in ("CpuPlusMemoryActuatorPane.qml", "CpuPlusZramPolicyPane.qml", "CpuPlusZramPolicy.js", "CpuPlusAdvancedPolicyPane.qml", "CpuPlusAdvancedPolicy.js", "CpuPlusQueuePane.qml", "CpuPlusQueuePresentation.js", "CpuPlusQueueConsumer.js", "CpuPlusDiagnosticsPane.qml", "CpuPlusDiagnosticWorkshop.qml", "CpuPlusLifecycleDumpPopup.qml", "CpuPlusDiagnosticSlider.qml", "CpuPlusDiagnosticExecutionButton.qml", "CpuPlusMemoryCapacitySlider.qml", "CpuPlusMemoryAddControl.qml", "CpuPlusSwapComposition.qml", "CpuPlusMemorySnapshot.js", "CpuPlusMemoryReadout.qml", "CpuPlusMemoryReadout.js"):
        shutil.copy2(ROOT / "widgets/cpuplus" / name, config / "widgets/cpuplus" / name)
    for name in ("CpuPlusProcessPane.qml", "CpuPlusProcessPresentation.js", "CpuPlusProfilePane.qml", "CpuPlusProfilePreview.js", "CpuPlusProfileCatalog.js", "CpuPlusProfileCatalogStore.qml", "CpuPlusProfileComparison.js", "CpuPlusProfileComparison.qml", "CpuPlusAutoWorkspace.qml", "CpuPlusQueueHistoryPane.qml", "CpuPlusQueueHistory.js", "CpuPlusQueueRecoveryPane.qml", "CpuPlusQueueRecovery.js"):
        shutil.copy2(ROOT / "widgets/cpuplus" / name, config / "widgets/cpuplus" / name)
    reset_guard = os.environ.get("POST_APOLLO_MEMORY_RESET_GUARD") == "1"
    fixture_name = "CpuPlusMemoryResetGuardNative.qml" if reset_guard else "CpuPlusMemoryUiNative.qml"
    shutil.copy2(ROOT / "tests/fixtures" / fixture_name, config / "smoke.qml")
    shutil.copytree(ROOT / "services/diagnostics", config / "services/diagnostics")
    service = config / "services/memory"
    service.mkdir(parents=True)
    shutil.copy2(ROOT / "services/memory/MemoryQueueSessionHost.js", service / "MemoryQueueSessionHost.js")
    (service / "qmldir").write_text("module qs.services.memory\n\nsingleton MemoryOperation 1.0 MemoryOperation.qml\n")
    (service / "MemoryOperation.qml").write_text("""pragma Singleton
import QtQuick
import Quickshell
Scope {
    property bool busy: false
    property int revision: 0
    property string feedback: "TEST ONLY"
    property int requests: 0
    function request(action, value) { requests++; }
}
""")
    (config / "scripts").mkdir()
    shutil.copy2(ROOT / "scripts/cpuplus_profile_catalog.py", config / "scripts/cpuplus_profile_catalog.py")
    env = os.environ.copy()
    for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
        directory = base / key
        directory.mkdir(mode=0o700)
        env[key] = str(directory)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               LIBGL_ALWAYS_SOFTWARE="1", QS_DISABLE_FILE_WATCHER="1",
               WAYLAND_DISPLAY="", DISPLAY="")
    if reset_guard:
        env.update(DBUS_SESSION_BUS_ADDRESS="unix:path="+str(base/"no-session"),
                   DBUS_SYSTEM_BUS_ADDRESS="unix:path="+str(base/"no-system"))
    proc = subprocess.run(["qs", "-p", str(config / "smoke.qml"), "--no-color"],
                          cwd=config, env=env, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=25, check=False)
    print(proc.stdout)
    if reset_guard:
        if proc.returncode or "CPU_MEMORY_RESET_GUARD_PASS" not in proc.stdout or "CPU_MEMORY_RESET_GUARD_FAIL" in proc.stdout:
            raise SystemExit("Native memory reset guard fixture failed; exit="+str(proc.returncode))
        raise SystemExit(0)
    if proc.returncode or "CPU_MEMORY_UI_NATIVE_PASS" not in proc.stdout or "CPU_M11B_PINNED_PALETTE_PASS" not in proc.stdout or "CPU_M11C_COMPACT_CARDS_PASS" not in proc.stdout or "CPU_M11D_INSTRUMENT_PASS" not in proc.stdout or "CPU_PROFILE_NATIVE_PASS" not in proc.stdout or "CPU_MEMORY_UI_NATIVE_FAIL" in proc.stdout:
        raise SystemExit("Native UI fixture failed")

    # Separate fixture preserves the M4h memory navigation test's ownership.
    shutil.copy2(ROOT / "tests/fixtures/CpuPlusProfileApplicationNative.qml", config / "application.qml")
    preview = subprocess.run(["qs", "-p", str(config / "application.qml"), "--no-color"],
                             cwd=config, env=env, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=15, check=False)
    print(preview.stdout)
    if preview.returncode or "CPU_PROFILE_APPLICATION_NATIVE_PASS" not in preview.stdout or "CPU_PROFILE_APPLICATION_NATIVE_FAIL" in preview.stdout:
        raise SystemExit("Native application preview fixture failed")
