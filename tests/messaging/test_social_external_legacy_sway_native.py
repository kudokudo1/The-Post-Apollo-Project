#!/usr/bin/env python3
"""Private stock Sway/XWayland only: actual external geometry IPC, no providers or credentials."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT=Path(__file__).resolve().parents[2]
def module(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    value=importlib.util.module_from_spec(spec);spec.loader.exec_module(value)
    return value

def main():
    assert os.environ.get("PA_SOCIAL_EXACT_NATIVE")=="HEADLESS_TEST_ONLY" and os.geteuid()!=0
    assert not any(os.environ.get(k) for k in ("SWAYSOCK","I3SOCK","DISPLAY","WAYLAND_DISPLAY","WAYLAND_SOCKET"))
    g=module("native_legacy_geometry",ROOT/"widgets/messanger/DiscordGeometry.py")
    d=module("native_desktop_owner",ROOT/"services/messaging/DesktopWindowBridge.py")
    with tempfile.TemporaryDirectory(prefix="pa-social-native-") as raw:
        work=Path(raw);work.chmod(0o700)
        runtime=work/"runtime";runtime.mkdir(mode=0o700)
        env=dict(os.environ,XDG_RUNTIME_DIR=str(runtime),WLR_BACKENDS="headless",
                 WLR_HEADLESS_OUTPUTS="1",WLR_LIBINPUT_NO_DEVICES="1",WLR_RENDERER="pixman",
                 LIBGL_ALWAYS_SOFTWARE="1")
        for key,name in (("HOME","home"),("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache")):
            folder=work/name;folder.mkdir(mode=0o700);env[key]=str(folder)
        source=work/"peer.c"
        source.write_text(r'''
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/Xatom.h>
#include <unistd.h>
int main(int argc,char **argv) {
 if(argc!=3)return 2;
 Display *d=XOpenDisplay(0);if(!d)return 3;
 Window w=XCreateSimpleWindow(d,DefaultRootWindow(d),0,0,600,400,0,0,0);
 XClassHint hint={argv[1],argv[1]};XSetClassHint(d,w,&hint);XStoreName(d,w,argv[2]);
 unsigned long pid=getpid();XChangeProperty(d,w,XInternAtom(d,"_NET_WM_PID",False),XA_CARDINAL,32,PropModeReplace,(unsigned char*)&pid,1);
 XSelectInput(d,w,StructureNotifyMask);XMapWindow(d,w);XFlush(d);
 XEvent ev;while(1)XNextEvent(d,&ev);
}
''')
        peer=work/"native-peer"
        subprocess.run(["gcc",str(source),"-o",str(peer),"-lX11"],check=True)
        desktop=work/"signal-desktop";shutil.copyfile(peer,desktop);desktop.chmod(0o700)
        cfg=work/"sway.conf"
        cfg.write_text('xwayland enable\noutput HEADLESS-1 mode --custom 1920x1080\nfocus_follows_mouse no\n'
            + '\n'.join(line for line in (ROOT/'config/sway/post-apollo-widget-hotkeys.conf').read_text().splitlines()
                if line.startswith('for_window [title="^QS_SOCIAL_MENU$"]') or line.startswith('for_window [class="^post-apollo-(')) + '\n'
            + 'for_window [class="^pa-fixture-signal$"] floating enable, border none\n')
        with (work/"sway.log").open("wb") as log:
            sway=subprocess.Popen(["sway","-c",str(cfg)],env=env,stdout=log,stderr=subprocess.STDOUT)
            try:
                def wait(fn,description,seconds=12):
                    deadline=time.monotonic()+seconds
                    while time.monotonic()<deadline:
                        assert sway.poll() is None,"private compositor exited"
                        value=fn()
                        if value:return value
                        time.sleep(.04)
                    raise AssertionError("timeout: "+description)
                socket=wait(lambda:next((p for p in runtime.glob("sway-ipc.*.sock") if p.is_socket()),None),"private socket")
                os.environ["SWAYSOCK"]=str(socket)
                def command(text):
                    result=subprocess.run(["swaymsg","-s",str(socket),"-r",text],check=True,text=True,capture_output=True,timeout=8)
                    assert all(row["success"] for row in __import__("json").loads(result.stdout)),result.stdout
                bridge=g.Bridge(.05)
                def tree():return bridge.poll_ipc.request(g.IPC_GET_TREE)
                def nodes():return list(g.walk_tree(tree()))
                def named(title):return next((n for n in nodes() if n.get("name")==title and n.get("visible")),None)
                def rect(cid):
                    return next((n["rect"] for n in nodes() if n.get("id")==cid and n.get("visible")),None)
                command('exec foot --title=QS_SOCIAL_MENU --app-id=pa-social-native-fixture sleep 120')
                host=wait(lambda:named("QS_SOCIAL_MENU"),"native backing");hid=host["id"]
                assert host["shell"]=="xdg_shell"
                command(f'[con_id={hid}] resize set width 900 px height 700 px; [con_id={hid}] move absolute position 100 px 100 px')
                h=wait(lambda:rect(hid) if rect(hid)==dict(x=100,y=100,width=900,height=700) else None,"backing size")
                command(f'exec {peer} post-apollo-reddit PA_BROWSER_FIXTURE')
                guest=wait(lambda:named("PA_BROWSER_FIXTURE"),"XWayland synthetic browser");gid=guest["id"]
                assert guest["shell"]=="xwayland" and guest["window_properties"]["class"]=="post-apollo-reddit"
                assert guest.get("type")=="floating_con" or any(n.get("type")=="floating_con" and any(child.get("id")==gid for child in g.walk_tree(n)) for n in nodes()),guest
                slot=bridge.discord_from_shared(h,56)
                command(f'[con_id={gid}] resize set width {slot["width"]} px height {slot["height"]} px; [con_id={gid}] move absolute position {slot["x"]} px {slot["y"]} px')
                wait(lambda:rect(gid)==slot,"initial exact browser slot")
                bridge.browser_site="reddit";bridge.browser_exact_enabled=True;bridge.browser_header_reserve=56
                bridge.x_selected=bridge.x_ready=bridge.x_docked=True
                bridge.exact_browser_con_id=gid;bridge.exact_browser_host_id=hid
                def follow(profile=None):
                    snap=g.snapshot_from_tree(tree(),desktop_profile=profile)
                    bridge.fast_follow(snap)
                    while bridge.pending_sync: bridge.execute_next_geometry_command()
                    return snap
                def move(cid,x,y):
                    command(f'[con_id={cid}] focus; [con_id={cid}] move absolute position {x} px {y} px')
                    wait(lambda:rect(cid) and (rect(cid)["x"],rect(cid)["y"])==(x,y),"leader move")
                move(hid,140,130)
                expected=bridge.discord_from_shared(rect(hid),56)
                wait(lambda:follow() and rect(gid)==expected,"host leads browser")
                move(gid,301,247)
                expected=bridge.shared_from_discord(rect(gid),56)
                wait(lambda:follow() and rect(hid)==expected,"browser leads host")
                bridge.queue_sync({"target":"reddit","hideOnly":True},internal=True)
                assert bridge.execute_next_geometry_command()
                wait(lambda:gid not in g.snapshot_from_tree(tree())["visibleExternalIds"],"browser hidden while backing remains")
                assert rect(hid)
                bridge.x_selected=bridge.x_ready=bridge.x_docked=False
                command(f'exec {desktop} pa-fixture-signal PA_DESKTOP_FIXTURE')
                actor=wait(lambda:named("PA_DESKTOP_FIXTURE"),"synthetic marked desktop")
                result=d.operation("dock","signal",header_reserve=56)
                receipt=result.get("receipt");assert result["docked"] and receipt and receipt["conId"]==actor["id"],result
                pid=receipt["pid"]; did=receipt["conId"]
                bridge.desktop_profile=("signal",did,pid,56);bridge.desktop_seen=did;bridge.desktop_host_id=hid
                bridge.desktop_ready=bridge.desktop_docked=True
                move(hid,100,100);expected=bridge.discord_from_shared(rect(hid),56)
                wait(lambda:follow(bridge.desktop_profile) and rect(did)==expected,"host leads desktop")
                move(did,301,247);expected=bridge.shared_from_discord(rect(did),56)
                wait(lambda:follow(bridge.desktop_profile) and rect(hid)==expected,"desktop leads host")
                bridge.queue_sync({"target":"desktop","hideOnly":True},internal=True)
                assert bridge.execute_next_geometry_command()
                wait(lambda:did not in g.snapshot_from_tree(tree(),desktop_profile=bridge.desktop_profile)["visibleExternalIds"],"desktop hidden")
                assert rect(hid)
                print("SOCIAL_EXACT_LEGACY_NATIVE_PASS browser_and_marked_desktop_actual_compositor")
            finally:
                os.environ.pop("SWAYSOCK",None)
                sway.terminate()
                try:sway.wait(timeout=5)
                except subprocess.TimeoutExpired:sway.kill();sway.wait()
                if sway.returncode not in (0,-15):print((work/"sway.log").read_text(errors="replace")[-4000:])
if __name__=="__main__":main()
