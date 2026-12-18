"""Explicit private foreground-owner witness; invoked by the sibling shell wrapper."""
import json, os, pathlib, socket, struct, subprocess as sp, sys, time
from unittest.mock import patch
p=pathlib.Path.cwd()
assert p.parent==pathlib.Path("/dev/shm") and p.name.startswith("apollo-hifi-owner.")
assert socket.if_nameindex()==[(1,"lo")] and not os.path.exists("/dev/snd")
rt=p/"runtime"
os.environ["XDG_RUNTIME_DIR"]=str(rt)
polled=[]
def launch(label,args):
    with open(p/(label+".log"),"wb") as f:
        c=sp.Popen(args,stdout=f,stderr=f);polled.append(c);return c
def run(*args):
    return sp.run(args,timeout=4,capture_output=True,text=True)
def wait(f):
    for i in range(70):
        try:
            x=f()
            if x:return x
        except (StopIteration,FileNotFoundError):pass
        time.sleep(.06)
    raise RuntimeError("Fixture timeout")
def vals():
    r=run("pw-dump"); assert r.returncode==0,r.stderr
    return [e.get("info",{}).get("props",{}) for e in json.loads(r.stdout)]
def query(*args,owned=True):
    form=["python3","-B","media/media_controller_cli.py"]
    if owned:form+=["--owned-hifi"]
    return run(*form,*args)
def verify_activated_listener():
    # Real Unix listener, real PipeWire and real kernel checks. The only
    # substituted evidence is the service property response; there is no
    # user systemd manager in the sandbox.
    sys.path.insert(0, str(p/"media"))
    import dedicated_hifi_owner as owner
    act = p/"activated"
    act.mkdir(mode=0o700)
    (act/"systemd").mkdir()
    pin = act/"pin"
    pin.mkdir()
    path = act/"pipewire-0"
    with socket.socket(socket.AF_UNIX) as listener, socket.socket(socket.AF_UNIX) as manager:
        listener.bind(str(path))
        listener.listen(16)
        manager.bind(str(act/"systemd/private"))
        manager.listen(16)
        with open(p/"activated-pw.log","wb") as log:
            child = sp.Popen([sys.executable,"-c", """
import os, sys
fd=int(sys.argv[1])
os.dup2(fd,3,inheritable=True) if fd != 3 else os.set_inheritable(3,True)
if fd != 3: os.close(fd)
os.environ.update(LISTEN_FDS="1", LISTEN_PID=str(os.getpid()), LISTEN_FDNAMES="pipewire-0",
                  XDG_RUNTIME_DIR=sys.argv[2], PIPEWIRE_RUNTIME_DIR=sys.argv[2])
os.execv("/usr/bin/pipewire", ["pipewire"])
""",str(listener.fileno()),str(act)], pass_fds=(listener.fileno(),), stdout=log,stderr=log)
        polled.append(child)
        wait(lambda: owner.pipewire_executable(child.pid))
        cgroup = pathlib.Path(f"/proc/{child.pid}/cgroup").read_text().strip().removeprefix("0::")
        sock = {"ActiveState":"active","SubState":"running","Accept":"no","Triggers":"pipewire.service",
                "Listen":str(path)+" (Stream)\n"+str(path)+"-manager (Stream)"}
        svc = {"ActiveState":"active","SubState":"running","TriggeredBy":"pipewire.socket",
               "MainPID":str(child.pid),"ControlGroup":cgroup}
        def fake_properties(runtime, unit, *_fields):
            assert runtime == act
            return sock if unit == "pipewire.socket" else svc
        with patch.object(owner,"service_properties",side_effect=fake_properties):
            assert owner.peer(path) == (os.getpid(),os.getuid())
            svc["ControlGroup"] = "/wrong"
            try:
                owner.activated_pipewire(act, owner.peer(path))
            except RuntimeError as error:
                assert "control group changed" in str(error)
            else:
                raise AssertionError("wrong service cgroup was accepted")
            svc["ControlGroup"] = cgroup
            with owner.pin_graph(act, pin) as pidfd:
                assert not owner.exited(pidfd)
                child.terminate()
                child.wait(timeout=4)
                assert owner.exited(pidfd)
    print("NATIVE_SYSTEMD_ACTIVATED_GRAPH_PASS",flush=True)

try:
    verify_activated_listener()
    pw=launch("pw",["pipewire"])
    g=rt/"pipewire-0";wait(g.is_socket)
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(str(g)); assert struct.unpack("iii",s.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))[:2]==(pw.pid,os.getuid())
    wp=launch("wp",["wireplumber"])
    time.sleep(.6)
    for n in ("apollo-native-picked","apollo-native-other"):
        r=run("pw-cli","create-node","adapter",f"{{ factory.name=support.null-audio-sink node.name={n} media.class=Audio/Sink node.virtual=true object.linger=true audio.position=[ FL FR ] }}")
        assert r.returncode==0,r.stdout+r.stderr
    serial=wait(lambda: next(x["object.serial"] for x in vals() if x.get("node.name")=="apollo-native-picked"))
    base=["python3","-B","media/dedicated_hifi_owner.py","--run","--music-directory",str(p/"music"),"--sink-node","apollo-native-picked","--sink-serial"]
    ap=rt/"post-apollo-media"/"owned-hifi.sock";ap.parent.mkdir(mode=0o700)
    shared=ap.with_name("controller.sock")
    with socket.socket(socket.AF_UNIX) as sentinel:
        sentinel.bind(str(shared));sentinel.listen();sentinel.setblocking(False)
        no=run(*base,str(serial+1))
        assert no.returncode==1 and "changed" in no.stdout and not ap.exists(), (no.stdout,no.stderr)
        deck=launch("owner",base+[str(serial)])
        wait(ap.is_socket)
        gain=query("hifi-gain-read"); print("GAIN_PROBE",gain.returncode,gain.stdout,gain.stderr,flush=True); assert gain.returncode==0
        row=json.loads(gain.stdout)["result"]
        nxt=row["percent"]-1 if row["percent"]>0 else 1
        changed=query("hifi-gain-set",row["epoch"],str(nxt))
        assert changed.returncode==0 and json.loads(changed.stdout)["result"]["percent"]==nxt,changed.stdout
        stale=query("hifi-gain-set","0"*32,"53"); assert stale.returncode!=0,stale.stdout
        radio=query("search","fixture","--source","radio-browser"); assert radio.returncode!=0 and "UNSUPPORTED" in radio.stdout+radio.stderr
        try: sentinel.accept(); raise AssertionError("Shared controller was touched")
        except BlockingIOError: pass
        pw.terminate();pw.wait(timeout=4)
        wait(lambda:deck.poll() is not None)
        assert not ap.exists() and shared.is_socket()
        print("NATIVE_OWNED_GAIN_PASS",row["percent"],nxt,"stale epoch/radio denied; shared socket untouched; graph loss closed owner",flush=True)
finally:
    for proc in reversed(polled):
        if proc.poll() is None:proc.terminate()
    for proc in reversed(polled):
        try:proc.wait(timeout=2)
        except sp.TimeoutExpired:proc.kill();proc.wait()
