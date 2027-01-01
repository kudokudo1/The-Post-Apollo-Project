#!/usr/bin/python3
"""Private exact Company SwayPX + actual Brave, Kitty, TimeW and Power witness."""
from pathlib import Path
import contextlib,hashlib,http.server,json,os,resource,shutil,socket,subprocess as sp,sys,tempfile,threading,time
from unittest.mock import patch

import argparse
parser=argparse.ArgumentParser(description="Explicit synthetic native Time Machine integration")
parser.add_argument("--private-native",action="store_true",required=True)
for name in ("sway","sway-sha256","sway-lib","brave","kitty","kitty-owner","zellij","render-device"):
    parser.add_argument("--"+name,required=True)
parser.add_argument("--float-kitty",action="store_true")
opts=parser.parse_args()
ROOT=Path(__file__).resolve().parents[2]
SWAY=Path(opts.sway).resolve(strict=True)
SWAY_LIB=Path(opts.sway_lib).resolve(strict=True)
BRAVE=Path(opts.brave).resolve(strict=True)
KITTY=Path(opts.kitty).resolve(strict=True)
KITTY_PKG=Path(opts.kitty_owner).resolve(strict=True)
ZELLIJ=Path(opts.zellij).resolve(strict=True)
assert hashlib.sha256(SWAY.read_bytes()).hexdigest()==opts.sway_sha256
for name,expected in {
 "kitty-checkpoint-authorize.py":"3fc7a9c5ca41707f6326fa54538eba78732fa8ccd7d169d5226ecc3cd277ec7c",
 "kitty-checkpoint-shell":"1acfcedf534a3a9c313077c23e40454e1d606d005641072ff7c067250b4d74fc",
 "pretty-kitty-checkpoint":"515a22eb997e09c1f054477b21d4c1f567516dddb4c344e89b3b82cdecd5f120",
}.items():assert hashlib.sha256((KITTY_PKG/"bin"/name).read_bytes()).hexdigest()==expected
resource.setrlimit(resource.RLIMIT_CORE,(0,0))
sys.path[:0]=[str(ROOT/"scripts/power"),str(ROOT/"services/time")]
import brave_session_owner as bo
from MachineCaptureSaveV2 import capture_and_save
from MachineSaveBridgeV2 import _verified_receipt
from MachineKittyCheckpointBridge import attach_mark,select_checkpoint
from MachineRestoreCheckpoint import restore_checkpoint
from MachineDurableWindowIdentity import FIELD
bo.version_check(BRAVE)

def wait(pred,limit=35):
    end=time.monotonic()+limit
    while time.monotonic()<end:
        result=pred()
        if result:return result
        time.sleep(.2)
    raise AssertionError("private readiness timeout")

def note(*a):print(*a,flush=True)

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ("/a","/b"):self.send_error(404);return
        content=b"<!doctype html><title>Private TimeW fixture</title><p>Committed test entry</p>"
        self.send_response(200);self.send_header("Content-Type","text/html");self.send_header("Content-Length",str(len(content)));self.end_headers();self.wfile.write(content);visits.add(self.path)
    def log_message(self,*args):pass

visits=set()
http=http.server.ThreadingHTTPServer(("127.0.0.1",0),Handler)
threading.Thread(target=http.serve_forever,daemon=True).start()
urls=["http://127.0.0.1:"+str(http.server_address[1])+suffix for suffix in ("/a","/b")]

with tempfile.TemporaryDirectory(prefix="pa-timew-full-native-",dir="/dev/shm") as temp:
    t=Path(temp);note("PRIVATE FIXTURE",t)
    for name in ("home","config","data","cache","state","brave-profile","xx-state","kitty-config","cwd1","cwd2"):
        (t/name).mkdir(mode=0o700)
    home=t/"home"; bindir=home/".local/bin";bindir.mkdir(parents=True)
    for name in ("pretty-kitty-checkpoint","kitty-checkpoint-shell","kitty-checkpoint-authorize.py"):
        shutil.copy2(KITTY_PKG/"bin"/name,bindir/name);(bindir/name).chmod(0o700)
    (bindir/"kitty-zellij").write_text("#!/bin/sh\nexec "+str(ZELLIJ)+" attach --create main\n")
    (bindir/"kitty-zellij").chmod(0o700)
    fixture=t/"kitty-start.kitty-session"
    fixture.write_text("new_tab Alpha\ncd "+str(t/"cwd1")+"\nlaunch\nnew_tab Beta\ncd "+str(t/"cwd2")+"\nlaunch\n")
    kittyconf=t/"kitty-config/kitty.conf"
    kittyconf.write_text("startup_session "+str(fixture)+"\nshell_integration disabled\nconfirm_os_window_close 0\n")
    launcher=bindir/"post-apollo-kitty-managed-launch"
    launcher.write_text("#!/bin/sh\nexec "+str(bindir/"pretty-kitty-checkpoint")+" launch --kitty "+str(KITTY)+" --config "+str(kittyconf)+" --shell "+str(bindir/"kitty-zellij")+"\n");launcher.chmod(0o700)
    desktop=t/"data/applications";desktop.mkdir()
    (desktop/"post-apollo-pretty-kitty-checkpoint.desktop").write_text("[Desktop Entry]\nName=Private managed Kitty test\nType=Application\nTerminal=false\nStartupNotify=false\nExec="+str(launcher)+"\n")
    base={"HOME":str(home),"USER":os.environ.get("USER","mapple"),"LOGNAME":os.environ.get("USER","mapple"),
          "PATH":"/usr/bin:/bin:"+str(ZELLIJ.parent),"LANG":"C.UTF-8","XDG_CONFIG_HOME":str(t/"config"),
          "XDG_DATA_HOME":str(t/"data"),"XDG_CACHE_HOME":str(t/"cache"),"XDG_STATE_HOME":str(t/"state"),
          "KITTY_CONFIG_DIRECTORY":str(t/"kitty-config"),"KITTY_CACHE_DIRECTORY":str(t/"cache/kitty"),
          "ZELLIJ_SOCKET_DIR":str(t/"zellij"),"SHELL":"/usr/bin/bash","WLR_BACKENDS":"headless",
          "WLR_HEADLESS_OUTPUTS":"1","WLR_LIBINPUT_NO_DEVICES":"1","WLR_RENDER_DRM_DEVICE":opts.render_device,
          "WLR_RENDERER_ALLOW_SOFTWARE":"1","XDG_CURRENT_DESKTOP":"sway","PYTHONDONTWRITEBYTECODE":"1",
          "DBUS_SESSION_BUS_ADDRESS":"unix:path="+str(t/"no-session-bus"),
          "DBUS_SYSTEM_BUS_ADDRESS":"unix:path="+str(t/"no-system-bus"),"PIPEWIRE_REMOTE":"no-pipewire",
          "PULSE_SERVER":"unix:"+str(t/"no-pulse"),"SWAYPX_TIMEW_XX_IDENTITY":"1",
          "SWAYPX_TIMEW_XX_STATE_DIR":str(t/"xx-state"),"SWAYPX_TIMEW_XX_CLIENT_EXE":str(BRAVE),
          "SWAYPX_TIMEW_XX_APP_ID":"brave-browser","TMPDIR":"/dev/shm"}
    args=[str(BRAVE),"--user-data-dir="+str(t/"brave-profile"),"--ozone-platform=wayland",
          "--enable-features=WaylandSessionManagement","--no-first-run","--no-default-browser-check",
          "--disable-background-networking","--disable-sync","--disable-component-update",
          "--disable-default-apps","--disable-extensions","--disable-gpu","--disable-breakpad",
          "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost","--no-proxy-server"]
    def compositor(phase):
        rt=t/("runtime-"+phase);rt.mkdir(mode=0o700)
        env=dict(base,XDG_RUNTIME_DIR=str(rt),PIPEWIRE_RUNTIME_DIR=str(rt),
                 LD_LIBRARY_PATH=str(SWAY_LIB))
        cfg=t/("sway-"+phase+".conf")
        cfg.write_text("xwayland disable\noutput * mode 1920x1080\nfocus_follows_mouse no\ndefault_border pixel 2px\ndefault_floating_border pixel 4px\n")
        proc=sp.Popen([str(SWAY),"-c",str(cfg)],env=env,cwd=home,
                      stdout=(t/("sway-"+phase+".log")).open("wb"),stderr=sp.STDOUT)
        sock=wait(lambda:next(iter(rt.glob("sway-ipc.*.sock")),None))
        display=wait(lambda:next((q for q in rt.glob("wayland-*") if q.is_socket()),None))
        env.update(SWAYSOCK=str(sock),WAYLAND_DISPLAY=display.name)
        # Candidate library path is only for Sway, not unrelated apps.
        env.pop("LD_LIBRARY_PATH")
        assert str(proc.pid) in sock.name
        return proc,env
    def query(env,kind,payload=None):
        return json.loads(sp.check_output(["/usr/bin/swaymsg","-s",env["SWAYSOCK"],"-r","-t",kind]+([payload] if payload else []),env=env,timeout=5))
    def rows(env,app):
        def walk(n):
            if n.get("app_id")==app and n.get("shell")=="xdg_shell":yield n
            for k in ("nodes","floating_nodes"):
                for child in n.get(k,[]):yield from walk(child)
        return list(walk(query(env,"get_tree")))
    def browser_rows(env):
        r=rows(env,"brave-browser")
        return {x[FIELD]:x for x in r if FIELD in x}
    def place(env,phase):
        r=browser_rows(env);assert len(r)==2
        for i,key in enumerate(sorted(r)):
            cid=r[key]["id"]
            def apply(cmd):
                out=query(env,"command",f"[con_id={cid}] {cmd}")
                assert out and all(x.get("success") for x in out),out
                time.sleep(.3)
            apply("floating enable")
            x,y,w,h=((80+i*850,100,780,650) if phase=="save" else (120+i*840,200,720,580))
            apply(f"resize set {w} px {h} px");apply(f"move absolute position {x} px {y} px")
        time.sleep(.7)
        return {key:r["rect"] for key,r in browser_rows(env).items()}
    def actual_kitty_state(env,mark=None):
        path=t/"state/post-apollo-pretty-kitty-checkpoint"
        artifact=(path/"marks"/(mark+".kitty-session")) if mark else path/"saved.kitty-session"
        # Synthetic fixture tabs only. No user's terminal state is opened.
        return artifact.read_text()
    def run_kitty(env,command):
        result=sp.run([str(bindir/"pretty-kitty-checkpoint"),*command],env=env,check=True,capture_output=True,text=True,timeout=20)
        note(result.stdout.strip());return result
    phase1,env1=compositor("save")
    b=None;k=None;end=None;srv=None;phase2=None;b2=None
    try:
        b=sp.Popen(args+["--new-window",urls[0]],env=env1,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        wait(lambda:len(browser_rows(env1))==1)
        second=sp.run(args+["--new-window",urls[1]],env=env1,stdout=sp.DEVNULL,stderr=sp.DEVNULL,timeout=20)
        assert second.returncode==0
        wait(lambda:len(browser_rows(env1))==2)
        wait(lambda:len(visits)==2);time.sleep(3)
        observed=place(env1,"save")
        k=sp.Popen([str(launcher)],env=env1,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        kr=Path(env1["XDG_RUNTIME_DIR"])/"post-apollo-pretty-kitty-checkpoint"
        wait(lambda:(kr/"owner.json").is_file())
        wait(lambda:len(rows(env1,"post-apollo-pretty-kitty-checkpoint"))==1)
        note("ACTUAL_NATIVE_BOTH_MANAGED_BROWSERS_AND_KITTY_READY")
        kitty_rect=None
        if opts.float_kitty:
            cid=rows(env1,"post-apollo-pretty-kitty-checkpoint")[0]["id"]
            for cmd in ("floating enable","resize set 640 px 400 px","move absolute position 620 px 610 px"):
                result=query(env1,"command",f"[con_id={cid}] {cmd}")
                assert result and all(x.get("success") for x in result)
                time.sleep(.4)
            kitty_rect=rows(env1,"post-apollo-pretty-kitty-checkpoint")[0]["rect"]
            note("PRIVATE_UNIQUE_FLOATING_KITTY_CAPTURE_READY")
        with patch.dict(os.environ,env1,clear=True):
            receipt=_verified_receipt(capture_and_save(label="PRIVATE INTEGRATED TIMEW"))
            assert receipt["verification"]["durable_windows"]==2,receipt
            mark=receipt["checkpoint"]["id"]
            receipt=attach_mark({"review":None,"selection":None},receipt)
            assert receipt["kitty_checkpoint"]["status"]=="saved",receipt
            mark_file=t/"state/post-apollo-pretty-kitty-checkpoint/marks"/(mark+".kitty-session")
            mark_hash=hashlib.sha256(mark_file.read_bytes()).hexdigest()
            assert "new_tab Alpha" in actual_kitty_state(env1,mark) and "new_tab Beta" in actual_kitty_state(env1,mark)
            note("TIMEW_FULL_SAVE_VERIFIED_NATIVE_BRAVE_TWO_AND_EXACT_KITTY_MARK")
            # Change latest ordinary Kitty layout after the immutable Mark.
            sp.run([str(launcher)],env=env1,check=True,timeout=20)
            wait(lambda:len(rows(env1,"post-apollo-pretty-kitty-checkpoint"))==2)
            exact=bo.native_scope()
            assert exact["pid"]==b.pid and exact["count"]==2
            end=bo.SessionEnd(b,BRAVE,session=exact["session"])
            ownerdir=bo.runtime_path();ownerdir.mkdir(mode=0o700)
            endpoint=ownerdir/"owner.sock";srv=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
            srv.bind(str(endpoint));os.chmod(endpoint,0o600);srv.listen(1);srv.settimeout(30)
            bo.publish_owner(ownerdir,endpoint,end)
            errors=[]
            def serve():
                try:
                    conn,_=srv.accept()
                    with conn:bo.send(conn,end.end(bo.message(conn),still_requested=lambda:bo.connected(conn)))
                except BaseException as exc:errors.append(exc)
            thread=threading.Thread(target=serve);thread.start()
            # Actual script invoked by the Power QML gate; no Power command.
            result=sp.run(["/usr/bin/python3","-B",str(ROOT/"scripts/power/session_pre_exit.py")],env=env1,timeout=45)
            thread.join(timeout=30)
            assert result.returncode==0 and b.returncode==0 and not errors and not thread.is_alive()
            assert phase1.poll() is None and k.poll() is None
            assert hashlib.sha256(mark_file.read_bytes()).hexdigest()==mark_hash
            assert len([line for line in actual_kitty_state(env1).splitlines() if line.startswith("launch ")])==3
            note("POWER_ACTUAL_ORDERED_COORDINATOR_PASS KITTY_3_WINDOWS_BRAVE_CLEAN_RC0_COMPOSITOR_STILL_ALIVE")
        end.close();end=None;srv.close();srv=None
        # Only this private compositor; normal Power has already returned success.
        phase1.terminate();phase1.wait(timeout=10);k.wait(timeout=15)
        phase2,env2=compositor("restore")
        b2=sp.Popen(args+["--restore-last-session"],env=env2,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        wait(lambda:len(browser_rows(env2))==2,60)
        assert set(browser_rows(env2))==set(observed)
        shifted=place(env2,"restore");assert shifted!=observed
        note("ACTUAL_COLD_BRAVE_TWO_OPAQUE_RECEIPTS_IDENTICAL")
        with patch.dict(os.environ,env2,clear=True):
            restored=restore_checkpoint(mark,kitty_select_adapter=select_checkpoint)
            assert restored["kitty_checkpoint"]["status"]=="selected_next_launch",restored
            wait(lambda:{key:r["rect"] for key,r in browser_rows(env2).items()}==observed)
            note("TIMEW_ACTUAL_COLD_BRAVE_PLACEMENT_PASS")
            # Existing ordinary launch adapter can open the single saved
            # managed Kitty app via the fixture's exact desktop entry.
            native_kitty=wait(lambda:rows(env2,"post-apollo-pretty-kitty-checkpoint"),20)
            assert len(native_kitty)==1
            if opts.float_kitty:
                wait(lambda:rows(env2,"post-apollo-pretty-kitty-checkpoint")[0]["rect"]==kitty_rect)
                assert restored["geometry_counts"]["verified"]==3,restored
                note("TIMEW_ACTUAL_COLD_UNIQUE_KITTY_FLOATING_RECTANGLE_PASS")
            kr2=Path(env2["XDG_RUNTIME_DIR"])/"post-apollo-pretty-kitty-checkpoint"
            wait(lambda:(kr2/"owner.json").is_file())
            run_kitty(env2,["save"])
            saved=actual_kitty_state(env2)
            assert len([line for line in saved.splitlines() if line.startswith("launch ")])==2
            assert "new_tab Alpha" in saved and "new_tab Beta" in saved
            assert hashlib.sha256(mark_file.read_bytes()).hexdigest()==mark_hash
            assert not (t/"state/post-apollo-pretty-kitty-checkpoint/next-mark").exists()
            note("TIMEW_ACTUAL_KITTY_DESKTOP_LAUNCH_EXACT_MARK_TWO_TABS_PASS")
            note("TIMEW_RESTORE_STATUS",restored["status"],restored["counts"],restored["geometry_counts"],restored.get("tiled_geometry_counts"))
        note("FULL_NATIVE_TIMEW_PASS")
    finally:
        if end:end.close()
        if srv:srv.close()
        for child in (b2,b):
            if child is not None and child.poll() is None:
                child.terminate()
                try:child.wait(timeout=6)
                except sp.TimeoutExpired:child.kill();child.wait()
        for comp in (phase2,phase1):
            if comp is not None and comp.poll() is None:
                comp.terminate()
                try:comp.wait(timeout=10)
                except sp.TimeoutExpired:comp.kill();comp.wait()
        if k is not None and k.poll() is None:
            k.terminate()
            try:k.wait(timeout=6)
            except sp.TimeoutExpired:k.kill();k.wait()
        # Only the synthetic named Zellij server's explicitly private socket.
        if (t/"zellij/contract_version_1/main").is_socket():
            try:sp.run([str(ZELLIJ),"kill-session","main"],env=env1,timeout=5,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
            except (OSError,sp.SubprocessError):pass
http.shutdown();http.server_close()
