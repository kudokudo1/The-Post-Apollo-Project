"""Actual Notifications/attached gear layer and pointer regression; isolated Wayland only."""
import json,os,pathlib,socket,struct,subprocess as sp,sys,time
assert os.environ.get("PA_NOTIFICATION_LAYER_PRIVATE") == "YES_SYNTHETIC_ONLY"
assert os.environ.get("WLR_BACKENDS") == "headless"
assert pathlib.Path(os.environ["XDG_RUNTIME_DIR"]).is_absolute()
r=pathlib.Path(os.environ["XDG_RUNTIME_DIR"]).parent
q=sp.Popen(["qs","--no-color","-p",sys.argv[1]],stdout=(r/"qml.log").open("wb"),stderr=sp.STDOUT)
def rpc(f,*a):return sp.check_output(["qs","ipc","--pid",str(q.pid),"call","notificationLayerFixture",f,*a],stderr=sp.DEVNULL,timeout=3,text=True).strip()
def state():return json.loads(rpc("state"))
def wait(pred):
    for _ in range(50):
        if q.poll() is not None: raise RuntimeError((r/"qml.log").read_text()[-4000:])
        try:
            s=state()
            if pred(s):return s
        except (sp.SubprocessError,ValueError):pass
        time.sleep(.15)
    raise AssertionError(state())
try:
    s=wait(lambda x:x["gearShown"] and x["hubWidth"]>300)
    assert s["hubMapped"] and not s["hubOpen"] and s["hubLayer"]==s["top"] and s["bayLayer"]==s["overlay"],s
    assert s["hubX"]+12<s["x"]<s["hubX"]+s["hubWidth"]-12,s
    x,y=s["x"],s["y"]
    sp.run(["grim",str(r/"closed.png")],check=True)
    # Actual native compositor pointer press; never connect to live sockets.
    c=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM);c.settimeout(3);c.connect(str(pathlib.Path(os.environ["XDG_RUNTIME_DIR"])/os.environ["WAYLAND_DISPLAY"]))
    def u(*v):return struct.pack("="+"I"*len(v),*v)
    def st(v):
        b=v.encode()+b"\0";return u(len(b))+b+b"\0"*((-len(b))%4)
    def send(obj,op,p=b""):c.sendall(u(obj,((8+len(p))<<16)|op)+p)
    def recv(n):
        b=b""
        while len(b)<n:
            chunk=c.recv(n-len(b));assert chunk;b+=chunk
        return b
    send(1,1,u(2));send(1,0,u(3));mgr=None
    while True:
        obj,header=struct.unpack("=II",recv(8));p=recv((header>>16)-8)
        if obj==2 and header&65535==0:
            name,n=struct.unpack_from("=II",p)
            if p[8:8+n-1].decode()=="zwlr_virtual_pointer_manager_v1":mgr=name
        if obj==3:break
    assert mgr;send(2,0,u(mgr)+st("zwlr_virtual_pointer_manager_v1")+u(1,4));send(4,0,u(0,5))
    def millis():return int(time.monotonic()*1000)&0xffffffff
    def press(down):
        send(5,1,u(millis(),x,y,1920,1080));send(5,4);time.sleep(.15);send(5,2,u(millis(),272,int(down)));send(5,4);time.sleep(.2)
    press(True);assert wait(lambda a:a["captured"])["captured"];press(False);wait(lambda a:not a["captured"])
    print("CLOSED_GEAR_POINTER_PASS",s)
    rpc("open","true")
    opened=wait(lambda a:a["hubOpen"] and a["hubLayer"]==a["overlay"] and a["bayLayer"]==a["top"] and a["onOutput"])
    assert opened["hubMapped"] and opened["gearShown"] and (opened["x"],opened["y"])==(x,y)
    time.sleep(.4);sp.run(["grim",str(r/"open.png")],check=True)
    press(True);assert not state()["captured"];press(False)
    rpc("late","false");wait(lambda a:not a["gearShown"])
    rpc("late","true");wait(lambda a:a["gearShown"] and a["bayLayer"]==a["top"])
    press(True);assert not state()["captured"];press(False)
    print("OPEN_AND_LATE_GEAR_OWNERSHIP_PASS",opened)
    rpc("open","false");wait(lambda a:not a["hubOpen"] and a["hubLayer"]==a["top"] and a["bayLayer"]==a["overlay"]);time.sleep(.3)
    press(True);assert wait(lambda a:a["captured"])["captured"];press(False);wait(lambda a:not a["captured"])
    sp.run(["grim",str(r/"reclosed.png")],check=True)
    from PIL import Image
    pics=[Image.open(r/f).convert("RGB") for f in ["closed.png","open.png","reclosed.png"]]
    crop=(x-8,y-8,x+8,y+8)
    a,b,c=[i.crop(crop) for i in pics]
    diff=lambda l,r:sum(sum(abs(x-y) for x,y in zip(p,q)) for p,q in zip(l.getdata(),r.getdata()))
    assert diff(a,b)>1000 and diff(a,c)<diff(a,b)/2,(diff(a,b),diff(a,c))
    print("NATIVE_PIXEL_AND_POINTER_RESTORE_PASS",diff(a,b),diff(a,c))
finally:
    q.terminate();q.wait(timeout=8)
