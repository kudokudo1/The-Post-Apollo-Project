"""Explicit private foreground-owner witness; invoked by the sibling shell wrapper."""
import json, os, pathlib, socket, struct, subprocess as sp, time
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
try:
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
