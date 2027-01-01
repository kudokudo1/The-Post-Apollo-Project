#!/usr/bin/env python3
"""CI only: real production SwayPX + Quickshell + helper + native XDG guest."""
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT=Path(__file__).resolve().parents[2]
PIN="ccfb713770336ca71e9f7d4ea8932b5e9abc2ba5"
SWAY_SRC=ROOT/"swaypx-source"
sys.path.insert(0,str(SWAY_SRC/"tests/stage_director"))
import ci_social_production_fixture as b


def main():
    sway,swaymsg,foot,grim,mesa=b.guard()
    qs=Path(os.environ["SOCIAL_CI_QUICKSHELL"])
    pointer=Path(os.environ["SOCIAL_CI_VIRTUAL_INPUT"])
    for binary in (qs,pointer):
        if not str(binary).startswith("/nix/store/") or not binary.is_file() or not os.access(binary,os.X_OK):
            raise RuntimeError("unverified native client")
    if b.run("git","-C",str(SWAY_SRC),"rev-parse","HEAD")!=PIN:
        raise RuntimeError("SwayPX pin mismatch")
    runtime=Path(tempfile.mkdtemp(prefix="social-wayland-",dir=os.environ["RUNNER_TEMP"]))
    runtime.chmod(0o700)
    evidence=Path(os.environ["RUNNER_TEMP"])/"social-wayland-evidence"
    evidence.mkdir(mode=0o700,exist_ok=True)
    actors=[]
    env=dict(os.environ)
    for k in ("WAYLAND_DISPLAY","WAYLAND_SOCKET","DISPLAY","SWAYSOCK","I3SOCK",
              "DBUS_SESSION_BUS_ADDRESS","WLR_RENDERER","WLR_RENDER_DRM_DEVICE",
              "QT_QUICK_BACKEND","QT_QPA_PLATFORM"):
        env.pop(k,None)
    for key,name in (("HOME","home"),("XDG_DATA_HOME","data"),("XDG_CACHE_HOME","cache"),
                     ("XDG_CONFIG_HOME","config")):
        (runtime/name).mkdir(mode=0o700)
        env[key]=str(runtime/name)
    env.update(XDG_RUNTIME_DIR=str(runtime),XDG_SESSION_TYPE="wayland",
        WLR_BACKENDS="headless",WLR_HEADLESS_OUTPUTS="1",WLR_LIBINPUT_NO_DEVICES="1",
        WLR_RENDERER_FORCE_SOFTWARE="1",WLR_RENDERER_ALLOW_SOFTWARE="1",
        LIBGL_ALWAYS_SOFTWARE="1",SD_SOCIAL_HEADER_TEST_MODE="v2",
        __EGL_VENDOR_LIBRARY_FILENAMES=str(mesa/"share/glvnd/egl_vendor.d/50_mesa.json"),
        LIBGL_DRIVERS_PATH=str(mesa/"lib/dri"))
    compositor_env=dict(env,EGL_PLATFORM="surfaceless",LD_LIBRARY_PATH=str(mesa/"lib"))
    config=runtime/"sway.conf"
    config.write_text('font pango:monospace 10\noutput * bg #000000 solid_color\n'
        'output * resolution 1920x1080\nfocus_follows_mouse no\n'
        + "\n".join(line for line in
            (ROOT/"config/sway/post-apollo-widget-hotkeys.conf").read_text().splitlines()
            if line.startswith('for_window [title="^QS_SOCIAL_MENU$"]')) + "\n"
        'for_window [app_id="dev.vencord.Vesktop"] floating enable, border none\n')
    scene=runtime/"scene"
    scene.mkdir()
    for folder in ("widgets","components","services","assets"):
        shutil.copytree(ROOT/folder,scene/folder)
    shutil.copyfile(ROOT/"tests/fixtures/SocialExternalHeaderWayland.qml",scene/"shell.qml")
    start,leave=runtime/"start.json",runtime/"leave"
    qlog=runtime/"quickshell.log"
    slog=runtime/"sway.log"
    compositor=host=guest=None

    def wait(fn,description,seconds=12):
        deadline=time.monotonic()+seconds
        while time.monotonic()<deadline:
            if compositor is not None and compositor.poll() is not None:
                raise RuntimeError("compositor exited: "+description)
            if host is not None and host.poll() is not None:
                raise RuntimeError("host exited: "+description)
            value=fn()
            if value: return value
            time.sleep(.05)
        raise RuntimeError("timeout: "+description)

    def command(text):
        b.sway_command(swaymsg,ipc,env,text)

    def nodes():
        return list(b.walk(b.read_tree(swaymsg,ipc,env)))

    def exact(cid):
        found=[n for n in nodes() if n.get("id")==cid]
        return found[0] if len(found)==1 else {}

    def rect(cid):
        return tuple(exact(cid).get("rect",{}).get(k) for k in ("x","y","width","height"))

    def read_log():
        text=qlog.read_text(errors="replace")
        if any(m in text for m in ("SOCIAL_WAYLAND_FAIL","ReferenceError:","TypeError:",
                                   "SyntaxError:","Failed to load configuration")):
            raise RuntimeError("QML failure: "+text[-4000:])
        return text

    def click(x,y):
        # Cursor IPC alone does not attach a pointer to the headless seat.
        # Use the pinned compositor's real Wayland virtual pointer client:
        # attaches a device, sends motion and framed press/release while
        # that same device is alive, then destroys it. No handler bypass.
        assert env["WAYLAND_DISPLAY"] == display.name
        assert display.parent == runtime and display.is_socket()
        result=b.run(str(pointer),"button",str(x),str(y),
                     env=dict(env,STAGE_DIRECTOR_CI_CHROME_REAL_INPUT="1"),timeout=8)
        print(result,flush=True)
        # BUTTON mode reports the same native pointer and both button
        # transitions; actual_wayland_protocol=1 belongs to motion-only
        # POINTER mode. Assert the exact pinned emitter's BUTTON receipt.
        fields=dict(part.split("=",1) for part in result.split() if "=" in part)
        expected={"kind":"BUTTON","x":str(x),"y":str(y),
                  "dest_x":str(x),"dest_y":str(y),"button":"BTN_LEFT",
                  "press":"1","release":"1","same_native_pointer":"1","authority":"NONE"}
        assert result.startswith("SD_CI_VIRTUAL_INPUT_SENT ") and fields==expected, result

    try:
        with slog.open("wb") as log:
            compositor=subprocess.Popen([str(sway),"-d","-c",str(config)],
                env=compositor_env,stdout=log,stderr=subprocess.STDOUT)
        def readiness():
            sockets=[p for p in runtime.glob("sway-ipc.*.sock") if p.is_socket()]
            displays=[p for p in runtime.glob("wayland-*") if p.is_socket()]
            if len(sockets)!=1 or len(displays)!=1: return None
            try:
                tree=b.read_tree(swaymsg,sockets[0],env)
            except (RuntimeError,subprocess.TimeoutExpired):
                return None
            if any(n.get("name")=="HEADLESS-1" and n.get("rect",{}).get("width")==1920
                   for n in b.walk(tree)):
                return sockets[0],displays[0]
            return None
        ipc,display=wait(readiness,"private compositor ready")
        env.update(SWAYSOCK=str(ipc),WAYLAND_DISPLAY=display.name)
        qenv=dict(env,QT_QPA_PLATFORM="wayland",QT_WAYLAND_DISABLE_WINDOWDECORATION="1",
                  QSG_RHI_BACKEND="opengl",QSG_RENDER_LOOP="basic",
                  SOCIAL_WAYLAND_START=str(start),SOCIAL_WAYLAND_LEAVE=str(leave))
        # Qt's own Nix wrapper owns Qt/GL dependency setup; no compositor
        # LD_LIBRARY_PATH is injected into this process.
        with qlog.open("wb") as log:
            host=subprocess.Popen([str(qs),"--no-color","-p",str(scene/"shell.qml")],
                env=qenv,stdout=log,stderr=subprocess.STDOUT)
        guest=b.foot_process(foot,"dev.vencord.Vesktop","VESKTOP MAIN",b.GUEST_COLOR,runtime,env)
        def host_node():
            read_log()
            found=[n for n in nodes() if n.get("name")=="QS_SOCIAL_MENU" and n.get("shell")=="xdg_shell"]
            return found[0] if len(found)==1 else None
        hn=wait(host_node,"QML host mapped")
        # No geometry helper command has run yet. The actual initial-map
        # config rule must have put the backing under a floating container.
        assert hn.get("type") == "floating_con" or any(
            n.get("type") == "floating_con"
            and any(child.get("id")==hn["id"] for child in b.walk(n))
            for n in nodes()), hn
        print("SOCIAL_WAYLAND_FIRST_MAP_FLOATING PASS", flush=True)
        gn=b.wait_for(swaymsg,ipc,env,"dev.vencord.Vesktop",guest.pid)
        hc,gc=hn["id"],gn["id"]
        outer=(120,110,1000,700)
        legacy=(231,111,888,698)
        v2=(231,167,888,642)
        b.locate(swaymsg,ipc,env,hc,outer)
        b.locate(swaymsg,ipc,env,gc,legacy)
        wait(lambda:rect(hc)==outer and rect(gc)==legacy,"initial V1 geometry")
        # Recreate the user-observed scratchpad split wrapper. Native pair
        # commands require the actual mapped XDG leaf, not the floating
        # parent. Exercise the real production helper command queue against
        # this disposable compositor; no manual resize after normalization.
        command(f'[con_id="{gc}"] move scratchpad')
        wait(lambda:exact(gc).get("visible") is False,"guest scratchpad hidden")
        command(f'[con_id="{gc}"] scratchpad show')
        wait(lambda:exact(gc).get("visible") is True,"guest scratchpad revealed")
        command(f'[con_id="{gc}"] split v')
        wait(lambda:exact(gc).get("type")=="con","guest actual nested leaf")
        helper = ROOT/"widgets/messanger"
        code = """import sys
sys.path.insert(0,sys.argv[1])
from DiscordGeometry import Bridge,IPC_GET_TREE,exact_social_guest_wrap
cid=int(sys.argv[2])
b=Bridge(.008,prefer_owned_legacy=True)
b.discord_selected=b.discord_ready=b.discord_visible=True
b.discord_kind="main"; b.discord_con_id=cid
state=exact_social_guest_wrap(b.command_ipc.request(IPC_GET_TREE),cid)
assert state and state[0]=="WRAPPED",state
b.queue_sync(dict(op="sync",target="discord",x=999,y=777,width=500,height=500,setup=True,focus=False))
assert b.execute_next_geometry_command()
state=exact_social_guest_wrap(b.command_ipc.request(IPC_GET_TREE),cid)
assert state and state[0]=="DIRECT",state
b.command_ipc.close()
print("SOCIAL_WAYLAND_WRAPPED_GUEST_REDOCK PASS")
"""
        receipt=b.run(sys.executable,"-B","-c",code,str(helper),str(gc),env=env,timeout=8)
        assert "SOCIAL_WAYLAND_WRAPPED_GUEST_REDOCK PASS" in receipt,receipt
        wait(lambda:rect(hc)==outer and rect(gc)==legacy,"actual normalized V1 geometry")
        sample=dict(open=True,external=True,epoch=1,requestId=2,hostId=hc,guestId=gc,
                    hostVisible=True,guestVisible=True,hostShell="xdg_shell",guestShell="xdg_shell",
                    rail=110,inset=1,host=dict(zip(("x","y","width","height"),outer)),
                    guest=dict(zip(("x","y","width","height"),legacy)))
        pending=runtime/"start.tmp"
        pending.write_text(json.dumps(sample))
        pending.replace(start)
        wait(lambda:"SOCIAL_WAYLAND_ACTIVE" in read_log(),"owner active and renewed",20)
        wait(lambda:rect(hc)==outer and rect(gc)==v2,"actual V2 geometry")
        command("stage_director_social status")
        # Capture before attempting input so failure retains actual pixels.
        b.capture(grim,runtime/"active.ppm",env,[])
        print("SOCIAL_WAYLAND_ACTIVE_GEOMETRY PASS renewal=PASS",flush=True)
        # Real virtual pointer protocol, not a direct call to a QML handler.
        click(410,137)
        wait(lambda:"SOCIAL_WAYLAND_HEADER_CLICK 1" in read_log(),"header click delivered")
        click(520,380)
        wait(lambda:exact(gc).get("focused") is True,"guest receives click focus")
        assert read_log().count("SOCIAL_WAYLAND_HEADER_CLICK ")==1
        b.capture(grim,runtime/"after-clicks.ppm",env,[])
        # Actual native title press starts a compositor XDG seat move. No
        # IPC geometry command or direct QML handler invocation in this test.
        m=re.search(r"SOCIAL_WAYLAND_TITLE_POINT (\d+) (\d+)",read_log())
        assert m is not None
        start_x,start_y=outer[0]+int(m[1]),outer[1]+int(m[2])
        dx,dy=60,30
        receipt=b.run(str(pointer),"grab",str(start_x),str(start_y),str(start_x+dx),str(start_y+dy),
                      env=dict(env,STAGE_DIRECTOR_CI_CHROME_REAL_INPUT="1"),timeout=8)
        assert "kind=GRAB " in receipt and "same_native_pointer=1" in receipt, receipt
        wait(lambda:"SOCIAL_WAYLAND_NATIVE_MOVE true" in read_log(),"native title seat grab")
        moved_outer=(outer[0]+dx,outer[1]+dy,outer[2],outer[3])
        moved_v2=(v2[0]+dx,v2[1]+dy,v2[2],v2[3])
        moved_legacy=(legacy[0]+dx,legacy[1]+dy,legacy[2],legacy[3])
        wait(lambda:rect(hc)==moved_outer and rect(gc)==moved_v2,"paired native title motion")
        # Give receipt heartbeats time to re-observe the final actual slot.
        time.sleep(.4)
        read_log()
        command("stage_director_social status")
        b.capture(grim,runtime/"after-native-move.ppm",env,[])
        print("SOCIAL_WAYLAND_NATIVE_TITLE_PAIRED_MOVE PASS",flush=True)
        leave.touch()
        wait(lambda:"SOCIAL_WAYLAND_RESTORED" in read_log(),"verified restoration and helper exit",20)
        wait(lambda:rect(hc)==moved_outer and rect(gc)==moved_legacy,"actual restored V1 geometry")
        p=subprocess.run([str(swaymsg),"-s",str(ipc),"-r","stage_director_social status"],
                         env=env,capture_output=True,text=True,timeout=5)
        reply=json.loads(p.stdout)
        assert len(reply)==1 and reply[0].get("success") is False
        assert reply[0].get("error")=="Stage Director Social has no current native pair"
        print("SOCIAL_WAYLAND_COMBINED_PASS real_swaypx=1 actual_qml=1 actual_python=1 "
              "v1_v2_v1=PASS header_click=PASS guest_click_focus=PASS native_title_pair_move=PASS physical_mouse=NOT_TESTED",flush=True)
    finally:
        for proc in (guest,host,compositor):
            b.quiet_stop(proc)
        for p in (qlog,slog,runtime/"active.ppm",runtime/"after-clicks.ppm",runtime/"after-native-move.ppm"):
            if p.is_file(): shutil.copyfile(p,evidence/p.name)
        shutil.rmtree(runtime)


if __name__=="__main__":
    main()
