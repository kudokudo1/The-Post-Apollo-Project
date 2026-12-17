#!/usr/bin/env python3
"""Real Operations view, shared effects and journal owner; synthetic records, disposable Qt.
This is not full GitW, Wayland/native mapping qualification, GPU evidence, or
permission to enable production unloading.
"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
with tempfile.TemporaryDirectory(prefix="git-inner-retirement-") as tmp:
    base = Path(tmp)
    scene = base / "scene"
    scene.mkdir()
    shutil.copytree(ROOT / "components", scene / "components")
    (scene / "services/git").mkdir(parents=True)
    for name in ("GitOperationJournalService.qml", "GitJournalDelta.js", "GitJournalSerialization.js"):
        shutil.copy2(ROOT / "services/git" / name, scene / "services/git" / name)
    (scene / "widgets").mkdir()
    shutil.copy2(ROOT / "widgets/GitOperationsView.qml", scene / "widgets/GitOperationsView.qml")
    shutil.copy2(ROOT / "tests/git/fixtures/GitInnerRetirementNative.qml", scene / "smoke.qml")
    env = os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory = base / key
        directory.mkdir(mode=0o700)
        env[key] = str(directory)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               LIBGL_ALWAYS_SOFTWARE="1", QS_DISABLE_FILE_WATCHER="1",
               WAYLAND_DISPLAY="", DISPLAY="")
    result = subprocess.run(["qs","-p",str(scene/"smoke.qml"),"--no-color"],
                            cwd=scene, env=env, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=30)
    print(result.stdout)
    assert result.returncode == 0
    assert "GIT_INNER_RETIREMENT_PASS // cycles=30 created=30 destroyed=30" in result.stdout
    assert not any(marker in result.stdout for marker in
        ("GIT_INNER_RETIREMENT_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
    menu = (ROOT / "widgets/GitW.qml").read_text()
    assert 'Quickshell.env("POST_APOLLO_GIT_OPERATIONS_RETIREMENT") !== "0"' in menu
    assert 'Quickshell.env("POST_APOLLO_GIT_OPERATIONS_PROGRESSIVE") !== "0"' in menu
    start = menu.index("                    Loader {\n                        id: gitOperationsViewLoader")
    end = menu.index("                    Loader {\n                        id: gitBranchesViewLoader", start)
    integration = (ROOT / "tests/git/fixtures/GitOperationsRetirementIntegration.qml").read_text()
    assert integration.count("// EXACT_PRODUCTION_LOADER") == 1
    (scene / "smoke.qml").write_text(integration.replace("// EXACT_PRODUCTION_LOADER", menu[start:end]))
    result = subprocess.run(["qs","-p",str(scene/"smoke.qml"),"--no-color"],
                            cwd=scene, env=env, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=25)
    print(result.stdout)
    assert result.returncode == 0 and "GIT_RETIREMENT_INTEGRATION_PASS" in result.stdout
    assert not any(marker in result.stdout for marker in
        ("GIT_RETIREMENT_INTEGRATION_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))

