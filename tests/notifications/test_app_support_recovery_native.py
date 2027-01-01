#!/usr/bin/env python3
"""Actual Quickshell Kill gate with a real disposable process and inert service helper.

No live service manager, portal, existing app, or generic process action.
The production Python manager helper is separately tested against exact
synthetic D-Bus/service witnesses in test_app_support_health.py.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT=Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_CPU_KILL_SMOKE")!="CI_DISPOSABLE_ONLY":
    raise SystemExit("This fixture requires CI_DISPOSABLE_ONLY")
with tempfile.TemporaryDirectory(prefix="g-") as work:
    base=Path(work)
    config=base/"config"
    (config/"services").mkdir(parents=True)
    (config/"services/kill").mkdir()
    for name in ("AppControlHubActionGate.qml","KillPriorityCustody.js","KillAffinityCustody.js",
                 "KillIoPriorityCustody.js","KillGroupReview.js","AppSupportRecoveryPolicy.js"):
        shutil.copy2(ROOT/"services/kill"/name,config/"services/kill"/name)
    (config/"services/system").mkdir()
    for name in ("TaskSafety.qml","ProcessControl.qml"):
        shutil.copy2(ROOT/"services/system"/name,config/"services/system"/name)
    (config/"scripts/system").mkdir(parents=True)
    shutil.copy2(ROOT/"tests/notifications/AppSupportRecoveryNative.qml",config/"shell.qml")
    # The actual ProcessControl command is executed against an inert fixture
    # helper. It proves one exact managed dispatch, never a live restart.
    (config/"scripts/system/app_support_service_recovery.py").write_text(
        "import json,os,sys,pathlib\n"
        "r=json.loads(sys.argv[1]); assert r['serviceId']=='gtk-file-picker' and r['comm']=='xdg-desktop-por'\n"
        "assert r['digest']=='a'*64 and r['pendingRequests']==1\n"
        "p=pathlib.Path(os.environ['PA_SUPPORT_MARKER']); assert not p.exists(); p.write_text(json.dumps(r))\n")
    env=dict(os.environ)
    for key in ("HOME","XDG_RUNTIME_DIR","XDG_STATE_HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_DATA_HOME"):
        path=base/("r" if key=="XDG_RUNTIME_DIR" else key);path.mkdir(mode=0o700);env[key]=str(path)
    for key in ("SWAYSOCK","DISPLAY","WAYLAND_DISPLAY","DBUS_SESSION_BUS_ADDRESS"):
        env.pop(key,None)
    marker=base/"managed-dispatch.json"
    child=subprocess.Popen([sys.executable,"-B","-c",
        "import ctypes,time; assert ctypes.CDLL(None).prctl(15,b'xdg-desktop-por',0,0,0)==0;time.sleep(60)"],
        env=env,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    try:
        for _ in range(40):
            raw=Path(f"/proc/{child.pid}/stat").read_text()
            head,_,tail=raw.rpartition(") ")
            comm=head.split("(",1)[1]
            if comm=="xdg-desktop-por":break
            time.sleep(.025)
        else:raise AssertionError("disposable process identity did not settle")
        identity=dict(_taskRecord=True,pid=child.pid,startTicks=int(tail.split()[19]),comm=comm,user="fixture")
        env.update(PA_SUPPORT_NATIVE="CI_DISPOSABLE_ONLY",PA_SUPPORT_TARGET=json.dumps(identity),
                   PA_SUPPORT_MARKER=str(marker),QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
                   LIBGL_ALWAYS_SOFTWARE="1",QS_DISABLE_FILE_WATCHER="1")
        run=subprocess.run(["qs","--no-color","-p",str(config/"shell.qml")],cwd=config,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=20,check=False)
        print(run.stdout)
        assert run.returncode==0 and "APP_SUPPORT_GATE_NATIVE_PASS" in run.stdout and "APP_SUPPORT_GATE_NATIVE_FAIL" not in run.stdout
        result=json.loads(marker.read_text())
        assert result["pid"]==child.pid and result["startTicks"]==identity["startTicks"]
        assert child.poll() is None,"inert managed helper must not terminate the test process"
    finally:
        if child.poll() is None:
            child.terminate();child.wait(timeout=5)
