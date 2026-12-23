#!/usr/bin/env python3
"""Mount the real QML desktop owner against a disposable headless compositor."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT=Path(__file__).resolve().parents[2]


def main():
    if os.environ.get("POST_APOLLO_DESKTOP_OWNER_PROOF")!="CI_DISPOSABLE_ONLY":
        raise SystemExit("Disposable CI only")
    with tempfile.TemporaryDirectory(prefix="desktop-owner-autopark-") as temp:
        scratch=Path(temp)
        scratch.chmod(0o755)
        for name in ("components","widgets","services","assets"):
            (scratch/name).symlink_to(ROOT/name,target_is_directory=True)
        shutil.copyfile(ROOT/"tests/media/DesktopMediaAutoParkNative.qml",scratch/"shell.qml")
        home=scratch/"home";home.mkdir(mode=0o700)
        runtime=scratch/"runtime";runtime.mkdir(mode=0o700)
        sway=scratch/"sway-headless";shutil.copyfile(shutil.which("sway"),sway);sway.chmod(0o755)
        config=scratch/"sway.conf";config.write_text("xwayland disable\n")
        if os.geteuid()==0:
            shutil.chown(runtime,user="nobody")
            command=["runuser","-u","nobody","--"]
        else:
            command=[]
        env={"PATH":os.environ["PATH"],"HOME":str(home),"XDG_RUNTIME_DIR":str(runtime),
             "XDG_CACHE_HOME":str(home),"XDG_CONFIG_HOME":str(home),"XDG_DATA_HOME":str(home),
             "XDG_STATE_HOME":str(home),"QT_QPA_PLATFORM":"wayland","QT_QUICK_BACKEND":"software",
             "LANG":"C.UTF-8","WLR_BACKENDS":"headless","WLR_HEADLESS_OUTPUTS":"1","WLR_RENDERER":"pixman",
             "WLR_LIBINPUT_NO_DEVICES":"1"}
        sway_log=scratch/"sway.log"
        with sway_log.open("w") as log:
            compositor=subprocess.Popen(command+[str(sway),"--config",str(config)],env=env,
                                        stdout=log,stderr=subprocess.STDOUT)
            try:
                for _ in range(100):
                    sockets=[p for p in runtime.glob("wayland-*") if p.is_socket()]
                    if sockets:
                        break
                    if compositor.poll() is not None:
                        break
                    time.sleep(0.1)
                if not sockets:
                    raise RuntimeError(sway_log.read_text())
                env["WAYLAND_DISPLAY"]=str(sockets[0])
                p=subprocess.run(["quickshell","-p",temp,"--no-color"],cwd=scratch,env=env,
                                 capture_output=True,text=True,timeout=15)
                log_text=p.stdout+p.stderr
                print(log_text)
                assert p.returncode==0 and "DESKTOP_MEDIA_AUTO_PARK_NATIVE_PASS" in log_text
                assert "DESKTOP_MEDIA_AUTO_PARK_NATIVE_FAIL" not in log_text
            finally:
                compositor.terminate()
                try:
                    compositor.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    compositor.kill()
                    compositor.wait()


if __name__=="__main__":
    main()
