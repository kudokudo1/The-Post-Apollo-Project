"""Real failed Quickshell configuration, mapped GTK error and pointer Close.

Requires the isolated headless Sway session from startup-notification-native.
No user desktop, screenshot, or live startup configuration is accessed.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts"))
from startup_overlay_visual import SIZE,MARGINS,CLOSE
from startup_notification_receipts import scan


def main():
    socket=os.environ["SWAYSOCK"]
    assert Path(socket).parent==Path(os.environ["XDG_RUNTIME_DIR"])
    outputs=json.loads(subprocess.check_output(["swaymsg","-s",socket,"-t","get_outputs"],text=True))
    active=[o for o in outputs if o["active"] and o["name"].startswith("HEADLESS-")]
    assert len(active)==1
    rect=active[0]["rect"]
    with tempfile.TemporaryDirectory(prefix="startup-native-failure-") as temp:
        p=Path(temp);conf=p/"shell";conf.mkdir()
        (conf/"shell.qml").write_text("import Quickshell\nShellRoot { DeliberatelyMissingFixtureType {} }\n")
        state=p/"state";state.mkdir()
        env=dict(os.environ,XDG_STATE_HOME=str(state))
        log=p/"log"
        with log.open("w") as out:
            child=subprocess.Popen([sys.executable,"-B",str(ROOT/"scripts/startup_overlay.py"),"--path",str(conf)],
                env=env,stdout=out,stderr=subprocess.STDOUT)
        try:
            deadline=time.monotonic()+15
            while time.monotonic()<deadline:
                s=log.read_text()
                if "failed terminal frame retained; close to dismiss" in s:break
                assert child.poll() is None,s
                time.sleep(.05)
            else:raise AssertionError(log.read_text())
            assert "DeliberatelyMissingFixtureType is not a type" in s,s
            assert "POST APOLLO STARTUP FRAME // 10% // terminal=True" in s,s
            assert "measured terminal receipt handed to Apollo" not in s,s
            # Error receipt is already durable before the user closes. It is
            # truthful and will be retained in the next healthy shell's Hub.
            os.environ["XDG_STATE_HOME"]=str(state)
            receipts=scan();assert len(receipts)==1 and receipts[0]["outcome"]=="failed",receipts
            assert "load failed" in receipts[0]["status"] and receipts[0]["popupSuppressed"],receipts
            time.sleep(.3);assert child.poll() is None,"failed overlay disappeared before Close"
            x=rect["x"]+rect["width"]-MARGINS[1]-SIZE[0]+CLOSE[0]+CLOSE[2]//2
            y=rect["y"]+MARGINS[0]+CLOSE[1]+CLOSE[3]//2
            # A headless seat has no physical pointer capability. Use one
            # real transient Wayland virtual pointer in this private compositor.
            pointer=p/"pointer"
            flags=subprocess.check_output(["pkg-config","--cflags","--libs","wayland-client"],text=True).split()
            subprocess.run(["cc","-O2","-o",str(pointer),str(ROOT/"tests/startup/virtual_pointer.c"),*flags],check=True)
            subprocess.run([str(pointer),str(x-rect["x"]),str(y-rect["y"]),str(rect["width"]),str(rect["height"])],check=True)
            try:
                status=child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                raise AssertionError("actual pointer Close not received: "+str((x,y,rect))+"\n"+log.read_text())
            assert status==1,log.read_text()
            s=log.read_text()
            assert "measured failure receipt retained; user closed" in s,s
            assert scan()==receipts
            print("STARTUP_FAILED_NATIVE_PASS real missing type, visible terminal error, durable failed receipt, actual pointer close")
        finally:
            if child.poll() is None:
                child.terminate()
                child.wait(timeout=5)
if __name__=="__main__":main()
