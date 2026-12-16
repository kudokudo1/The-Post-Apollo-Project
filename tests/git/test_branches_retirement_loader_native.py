#!/usr/bin/env python3
"""Exact Branches loader and state functions in disposable Qt with stub UI.
Does not qualify real graph subprocess teardown.
"""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_BRANCHES_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
menu = (ROOT / "widgets/GitW.qml").read_text()
source = (ROOT / "widgets/GitBranchesView.qml").read_text()
assert 'Quickshell.env("POST_APOLLO_GIT_BRANCHES_RETIREMENT") !== "0"' in menu
assert 'Quickshell.env("POST_APOLLO_GIT_BRANCHES_PROGRESSIVE") !== "0"' in menu
start = menu.index("                    Loader {\n                        id: gitBranchesViewLoader")
end = menu.index("                    Row {\n                        id: gitModeButtonRow", start)
a = source.index("    function retirementServicesIdle()")
b = source.index("    function focusContext(", a)
fixture = (ROOT / "tests/git/fixtures/GitBranchesRetirementLoaderNative.qml").read_text()
assert fixture.count("// EXACT_LOADER")==1 and fixture.count("// EXACT_STATE_FUNCTIONS")==1
scene = fixture.replace("// EXACT_LOADER",menu[start:end]).replace("// EXACT_STATE_FUNCTIONS",source[a:b])
with tempfile.TemporaryDirectory(prefix="git-branches-retirement-") as tmp:
    base=Path(tmp)
    path=base/"smoke.qml"
    path.write_text(scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/key
        directory.mkdir(mode=0o700)
        env[key]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
               QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(path),"--no-color"],cwd=base,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=25)
    print(result.stdout)
    assert result.returncode==0 and "BRANCHES_RETIREMENT_PASS" in result.stdout
    assert not any(marker in result.stdout for marker in
        ("BRANCHES_RETIREMENT_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
