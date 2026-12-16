#!/usr/bin/env python3
"""Exercise exact production Repository loader and view with synthetic services."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_REPOSITORY_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
menu = (ROOT / "widgets/GitW.qml").read_text()
assert 'Quickshell.env("POST_APOLLO_GIT_REPOSITORY_PROGRESSIVE") === "1"' in menu
start = menu.index("                    Loader {\n                        id: gitRepositoryViewLoader")
end = menu.index("                    Loader {\n                        id: gitHistoryViewLoader", start)
fixture = (ROOT / "tests/git/fixtures/GitRepositoryRetirementNative.qml").read_text()
assert fixture.count("// EXACT_PRODUCTION_LOADER") == 1
with tempfile.TemporaryDirectory(prefix="git-repository-retirement-") as tmp:
    base=Path(tmp)
    scene=base/"scene"
    scene.mkdir()
    shutil.copytree(ROOT/"components",scene/"components")
    (scene/"widgets").mkdir()
    shutil.copy2(ROOT/"widgets/GitRepositoryView.qml",scene/"widgets/GitRepositoryView.qml")
    (scene/"smoke.qml").write_text(fixture.replace("// EXACT_PRODUCTION_LOADER",menu[start:end]))
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/key
        directory.mkdir(mode=0o700)
        env[key]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
               QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(scene/"smoke.qml"),"--no-color"],cwd=scene,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=30)
    print(result.stdout)
    assert result.returncode==0 and "GIT_REPOSITORY_RETIREMENT_PASS // cycles=3" in result.stdout
    assert not any(marker in result.stdout for marker in
                   ("GIT_REPOSITORY_RETIREMENT_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
