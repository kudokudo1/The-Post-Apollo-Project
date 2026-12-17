# Test only: use the sibling sandbox wrapper. Never run on a user graph.
import array, json, math, os, pathlib, socket, struct, subprocess as sp, time
p=pathlib.Path.cwd()
assert p.parent==pathlib.Path("/dev/shm") and p.name.startswith("apollo-aux.")
assert socket.if_nameindex()==[(1,"lo")]
assert not any(os.path.exists("/dev/"+d) for d in ["snd","input","dri"])
assert os.environ["XDG_RUNTIME_DIR"] == str(p/"runtime")
assert os.environ.get("APOLLO_PRIVATE_AUDIO_FIXTURE") == "1"
assert not os.environ.get("PIPEWIRE_REMOTE") and not os.environ.get("PIPEWIRE_RUNTIME_DIR")
assert not os.environ.get("PULSE_SERVER")
C=[]
def launch(args, **kw):
    f=open(p/(args[0].split("/")[-1]+str(len(C))+".log"),"wb")
    child=sp.Popen(args,stderr=f,**({"stdout":f}|kw)); C.append(child);return child
def run(*args):
    return sp.check_output(args, text=True, stderr=sp.STDOUT,timeout=4)
def wait(f):
    for _ in range(45):
        try:
            v=f()
            if v:return v
        except (OSError,sp.SubprocessError,KeyError,StopIteration):pass
        time.sleep(.07)
    raise RuntimeError(f"timeout: {f}")
def snap(): return json.loads(run("pw-dump"))
def prop(o): return o.get("info",{}).get("props",o.get("props",{}))
def node(name,graph=None):
    return next(o for o in (snap() if graph is None else graph) if o["type"].endswith(":Node") and prop(o).get("node.name")==name)
def ports(n,d,kind=None):
    return {prop(o).get("audio.channel"):o["id"] for o in snap()
        if o["type"].endswith(":Port") and int(prop(o).get("node.id",-1))==n["id"]
        and prop(o).get("port.direction")==d and (kind is None or
            bool(prop(o).get("port.monitor",False))==kind)}
def link(n,m):
    a=wait(lambda: len(r:=ports(n,"out",False))>=2 and r)
    b=wait(lambda: len(r:=ports(m,"in"))>=2 and r)
    for ch in ["FL","FR"]: run("pw-link","-w",str(a[ch]),str(b[ch]))
def connections():
    return {(o["info"]["output-node-id"],o["info"]["input-node-id"]) for o in snap() if o["type"].endswith(":Link")}
def serial(n): return str(prop(n)["object.serial"])
def sink(name):
    run("pw-cli","create-node","adapter",f'{{ factory.name=support.null-audio-sink node.name={name} node.description={name} media.class=Audio/Sink object.linger=true node.virtual=true audio.position=[ FL FR ] }}')
    return wait(lambda: node(name))
strict={"node.autoconnect":False,"node.dont-reconnect":True,"node.dont-move":True,"node.dont-fallback":True}
def play(name,freq):
    data=array.array("h")
    for i in range(48000):
        s=int(10000*math.sin(i*math.tau*freq/48000));data.extend((s,s))
    path=p/(name+".raw");path.write_bytes(data.tobytes()*12)
    launch(["pw-cat","-p","--raw","--target","0","--properties",json.dumps(strict|{"node.name":name}),
           "--rate","48000","--format","s16","--channels","2",str(path)])
    return wait(lambda: node(name))
def capture(n,label):
    options={"node.name":"fixture-consumer-"+label,"stream.capture.sink":True,
             "node.dont-reconnect":True,"node.dont-move":True,"node.dont-fallback":True}
    rec=sp.run(["pw-cat","-r","--raw","--target",serial(n),"--properties",json.dumps(options),
        "--rate","48000","--format","s16","--channels","2","--sample-count","16000","-"],
        stdout=sp.PIPE,stderr=sp.PIPE,timeout=4,check=False)
    assert rec.returncode in (0,1) and len(rec.stdout)==64000 and not rec.stderr,(label,rec.returncode,len(rec.stdout),rec.stderr)
    vals=array.array("h",rec.stdout)[::2][-9600:]
    assert len(vals)>=9000,(label,len(vals),rec.stderr)
    return vals
def band(v,f):
    a=b=0
    for i,x in enumerate(v):
        theta=math.tau*f*i/48000;a+=x*math.cos(theta);b+=x*math.sin(theta)
    return round(2*math.hypot(a,b)/len(v),1)
def measure(n,label):
    v=capture(n,label);return [band(v,500),band(v,1000)]
try:
    d=launch(["pipewire"])
    sock=p/"runtime/pipewire-0"
    wait(sock.is_socket)
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(str(sock))
        assert struct.unpack("iii",s.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))[:2]==(d.pid,os.getuid())
    launch(["wireplumber"])
    time.sleep(.6)
    listen=sink("fixture-apollo-listening")
    run("wpctl","set-default",str(listen["id"])) # only the disposable daemon
    wait(lambda: "fixture-apollo-listening" in run("wpctl","inspect","@DEFAULT_AUDIO_SINK@"))
    recording=sink("fixture-apollo-recording")
    pulse=launch(["pipewire-pulse"])
    pulse_socket=p/"runtime/pulse/native"
    wait(pulse_socket.is_socket)
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(str(pulse_socket))
        assert struct.unpack("iii",s.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))[:2]==(pulse.pid,os.getuid())
    os.environ["PULSE_SERVER"]="unix:"+str(pulse_socket)
    def available():
        return {line.split("\t")[1] for line in run("pactl","list","short","sources").splitlines()}
    wait(lambda: "fixture-apollo-recording.monitor" in available())
    print("AVAILABLE CAPTURE fixture-apollo-recording.monitor",flush=True)
    print("SINKS",serial(listen),serial(recording),flush=True)
    src=play("fixture-selected",500); other=play("fixture-unselected",1000)
    link(src,listen); link(other,listen)
    kw=lambda name:json.dumps(strict|{"node.name":name})
    aux=launch(["pw-loopback","--name","fixture-send","--capture","0","--playback","0",
                "--capture-props",kw("fixture-send-recv"),"--playback-props",kw("fixture-send-post")])
    rx=wait(lambda:node("fixture-send-recv")); tx=wait(lambda:node("fixture-send-post"))
    link(src,rx); link(tx,recording)
    present=connections()
    assert {(src["id"],listen["id"]),(other["id"],listen["id"]),(src["id"],rx["id"]),(tx["id"],recording["id"])} <= present,present
    print("ROUTE",present,flush=True)
    a=measure(listen,"listen-before"); b=measure(recording,"record-before")
    print("BASE",a,b,flush=True)
    assert all(x>7000 for x in a) and b[0]>7000 and b[1]<300,(a,b)
    fresh=wait(lambda:node("fixture-send-post"))
    assert (fresh["id"],serial(fresh))==(tx["id"],serial(tx))
    run("wpctl","set-volume",str(tx["id"]),"0.5")
    c=measure(listen,"listen-after"); d=measure(recording,"record-after")
    print("GAIN",c,d,flush=True)
    assert all(abs(after-before)<500 for before,after in zip(a,c)),(a,c)
    assert b[0]*.115<d[0]<b[0]*.135 and d[1]<300,(b,d)
    fresh=wait(lambda:node("fixture-apollo-recording"))
    assert (fresh["id"],serial(fresh))==(recording["id"],serial(recording))
    run("pw-cli","destroy",str(recording["id"]))
    wait(lambda: "fixture-apollo-recording.monitor" not in available())
    time.sleep(.4)
    remaining=connections()
    assert not any(tx["id"] in pair and listen["id"] in pair for pair in remaining),remaining
    f=measure(listen,"listen-removed")
    assert all(abs(after-before)<500 for before,after in zip(a,f)),(a,f)
    aux.terminate();aux.wait(timeout=4)
    assert not any(rx["id"] in pair or tx["id"] in pair for pair in connections())
    assert all(abs(after-before)<500 for before,after in zip(a,measure(listen,"listen-last")))
    assert "fixture-apollo-listening" in run("wpctl","inspect","@DEFAULT_AUDIO_SINK@")
    print("PASS mix/capture separation, gain, default preserved and teardown",flush=True)
finally:
    for c in reversed(C):
        if c.poll() is None: c.terminate()
    for c in reversed(C):
        try:c.wait(timeout=2)
        except sp.TimeoutExpired:c.kill();c.wait()
