#!/usr/bin/env python3
"""Mount the real QML desktop owner with a synthetic writer and no outputs."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_DESKTOP_OWNER_PROOF")!="CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")
with tempfile.TemporaryDirectory(prefix="desktop-owner-autopark-") as temp:
    scratch=Path(temp)
    for name in ("components","widgets","services","assets"):
        (scratch/name).symlink_to(ROOT/name,target_is_directory=True)
    shutil.copyfile(ROOT/"tests/media/DesktopMediaAutoParkNative.qml",scratch/"shell.qml")
    home=scratch/"home";home.mkdir(mode=0o700)
    env={"PATH":os.environ["PATH"],"HOME":str(home),"XDG_RUNTIME_DIR":str(home),
         "XDG_CACHE_HOME":str(home),"XDG_CONFIG_HOME":str(home),"XDG_DATA_HOME":str(home),
         "XDG_STATE_HOME":str(home),"QT_QPA_PLATFORM":"offscreen","QT_QUICK_BACKEND":"software",
         "LANG":"C.UTF-8"}
    p=subprocess.run(["quickshell","-p",temp,"--no-color"],cwd=scratch,env=env,
                     capture_output=True,text=True,timeout=10)
    log=p.stdout+p.stderr
    print(log)
    assert p.returncode==0 and "DESKTOP_MEDIA_AUTO_PARK_NATIVE_PASS" in log
    assert "DESKTOP_MEDIA_AUTO_PARK_NATIVE_FAIL" not in log
