#!/usr/bin/python3
"""Optional real pinned Brave native SessionEnding, private Sway only.

The supplied regular Sway may lack XX identity support: this test expressly
injects opaque receipt projection from the two private real PID-matched
windows. SwayPX #255 separately qualifies actual native receipt persistence
and restored identity. No profile content is read.
"""
import os,json,subprocess,tempfile,sys,time,socket,threading
from pathlib import Path
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/power"))
import brave_session_owner as owner
import session_pre_exit as power

assert len(sys.argv)==2,"supply exact installed Brave executable"
exe=Path(sys.argv[1]).resolve(strict=True)
owner.version_check(exe)

def wait(func,seconds=25):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        result=func()
        if result:return result
        time.sleep(.2)
    raise AssertionError("private fixture readiness timeout")

with tempfile.TemporaryDirectory(prefix="pa-brave-ending-native.") as temp:
    d=Path(temp)
    for name in ("home","runtime","cache","data","config","profile"):
        (d/name).mkdir(mode=0o700)
    env=dict(os.environ,HOME=str(d/"home"),XDG_RUNTIME_DIR=str(d/"runtime"),
             XDG_CONFIG_HOME=str(d/"config"),XDG_CACHE_HOME=str(d/"cache"),XDG_DATA_HOME=str(d/"data"),
             WLR_BACKENDS="headless",WLR_RENDERER="pixman",WLR_LIBINPUT_NO_DEVICES="1",
             LIBGL_ALWAYS_SOFTWARE="1",DBUS_SESSION_BUS_ADDRESS="unix:path="+str(d/"no-bus"))
    for k in ("SWAYSOCK","DISPLAY","WAYLAND_DISPLAY","I3SOCK"):env.pop(k,None)
    (d/"sway.conf").write_text("xwayland disable\noutput HEADLESS-1 mode --custom 1100x750\n")
    sway=subprocess.Popen(["sway","-c",str(d/"sway.conf")],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    child=None;end=None;srv=None
    try:
        display=wait(lambda:next(iter((d/"runtime").glob("wayland-[0-9]")),None))
        sock=wait(lambda:next(iter((d/"runtime").glob("sway-ipc.*.sock")),None))
        env["WAYLAND_DISPLAY"]=display.name;env["SWAYSOCK"]=str(sock)
        args=[str(exe),"--user-data-dir="+str(d/"profile"),"--ozone-platform=wayland",
              "--enable-features=WaylandSessionManagement","--no-first-run","--no-default-browser-check",
              "--disable-background-networking","--disable-sync","--disable-component-update",
              "--disable-default-apps","--disable-extensions","--disable-gpu","--disable-breakpad",
              "--host-resolver-rules=MAP * ~NOTFOUND"]
        child=subprocess.Popen(args+["--new-window","about:blank"],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        def rows():
            assert child.poll() is None,"private Brave exited before receipt"
            tree=json.loads(subprocess.check_output(["swaymsg","-t","get_tree","-r"],env=env,timeout=5))
            return owner.scoped_windows(tree)
        wait(lambda:len(rows())==1)
        second=subprocess.Popen(args+["--new-window","about:blank"],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        second.wait(timeout=10)
        assert second.returncode==0
        wait(lambda:len(rows())==2)
        assert all(pid==child.pid for pid,_ in rows())
        # The ordinary private Sway has no real XX receipt. We do not
        # reconstruct/fake one as production evidence; inject test projection
        # only after observing both real private native windows and exact PID.
        with patch.dict(os.environ,env),patch.dict(os.environ,{"SWAYPX_TIMEW_XX_IDENTITY":"1"}):
            actual=owner.native_scope()
            assert actual["app_count"]==2
            if actual["count"]:
                raise AssertionError("use pinned actual XX integration witness separately")
            session=actual["session"]
            def projection():
                observed=rows()
                assert len(observed)==2 and all(pid==child.pid for pid,_ in observed)
                return {"session":session,"digest":"d"*64,"pid":child.pid,"count":2,"app_count":2}
            runtime=Path(env["XDG_RUNTIME_DIR"])/owner.OWNER;runtime.mkdir(mode=0o700)
            endpoint=runtime/"owner.sock"
            end=owner.SessionEnd(child,exe,session=session,scope=projection)
            srv=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM);srv.bind(str(endpoint));os.chmod(endpoint,0o600)
            srv.listen(1);srv.settimeout(30)
            owner.publish_owner(runtime,endpoint,end)
            errors=[]
            def serve():
                try:
                    conn,_=srv.accept()
                    with conn:owner.send(conn,end.end(owner.message(conn),still_requested=lambda:owner.connected(conn)))
                except BaseException as err:errors.append(err)
            t=threading.Thread(target=serve);t.start()
            result=power.brave_end(scope=projection,trial_adapter=lambda:exe,runtime=lambda:runtime)
            t.join(timeout=30)
            assert not errors and not t.is_alive() and result==0 and child.returncode==0,(errors,result,child.returncode)
        # Compositor still has its live private IPC socket after clean browser
        # ending. No actual Power action is dispatched by this test.
        assert sway.poll() is None
        subprocess.check_output(["swaymsg","-t","get_outputs"],env=env,timeout=3)
        print("REAL BRAVE 1.94.121 // TWO NATIVE WINDOWS, EXACT OWNER/PEER/PIDFD, CLEAN CHILD RC0 BEFORE COMPOSITOR // SYNTHETIC RECEIPT PROJECTION")
    finally:
        if end:end.close()
        if srv:srv.close()
        if child is not None and child.poll() is None:
            child.terminate()
            try:child.wait(timeout=5)
            except subprocess.TimeoutExpired:child.kill();child.wait()
        sway.terminate()
        try:sway.wait(timeout=5)
        except subprocess.TimeoutExpired:sway.kill();sway.wait()
