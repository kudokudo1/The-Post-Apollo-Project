import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_HARDWARE_NAMEPLATES") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")

with tempfile.TemporaryDirectory(prefix="pa-hardware-identity-") as tmp:
    base = Path(tmp)
    config = base / "scene"
    for directory in ("widgets/appcontrol","services/system"):
        (config/directory).mkdir(parents=True, exist_ok=True)
    shutil.copytree(ROOT/"components",config/"components")
    for file in ("widgets/appcontrol/SystemHardwareNameplate.qml",
                 "services/system/SystemHardwareNameplates.qml", "services/system/SystemHardwareSerial.qml"):
        shutil.copy2(ROOT/file,config/file)
    shutil.copy2(ROOT/"tests/cpuplus/fixtures/SystemHardwareNameplateNative.qml",config/"smoke.qml")
    (config/"services/system/system_hardware_identity.py").write_text("""
import json,sys,time
action,key=sys.argv[1:3]
if action=="catalog":
    records = {k:{"handle":k.rsplit(":",1)[-1],"model":"Fixture",
        "fingerprint":("a" if k.endswith("sda") else "b")*64,"serialCapable":True}
        for k in json.loads(key)}
    if "system:memory" in records:
        records["system:memory"] = {"handle":"RAM","serialCapable":False,
            "memoryModules":[{"handle":"mc0/dimm0","capacityMiB":32768,
                              "location":"channel 0 slot 0","memoryType":"DDR5"},
                             {"handle":"mc0/dimm1","capacityMiB":1536},
                             {"handle":"mc0/rank0","capacityMiB":32768},
                             {"handle":"mc0/dimm3","capacityMiB":-1}]}
    print(json.dumps(records))
elif action=="serial":
    time.sleep(0.25)
    print(json.dumps({"status":"reported","value":
        "FIXTURE-SDA" if key.endswith("sda") else "FIXTURE-SDB"}))
""")
    env=os.environ.copy()
    for name in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/name
        directory.mkdir(mode=0o700)
        env[name]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", LIBGL_ALWAYS_SOFTWARE="1",
        QS_DISABLE_FILE_WATCHER="1", WAYLAND_DISPLAY="", DISPLAY="")
    run=subprocess.run(["qs","-p",str(config/"smoke.qml"),"--no-color"],cwd=config,env=env,
        text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=20)
    print(run.stdout)
    if run.returncode or "HARDWARE_NAMEPLATES_NATIVE_PASS" not in run.stdout or "HARDWARE_NAMEPLATES_NATIVE_FAIL" in run.stdout:
        raise SystemExit("Native hardware privacy fixture failed")
