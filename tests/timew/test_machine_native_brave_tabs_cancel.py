#!/usr/bin/python3
"""Native XX Brave synthetic tab-observation extension, exact cancellation.
No production extension or user's profile; extension creates setup only once
and only reports actual browser tabs API metadata on cold restore.
"""
from pathlib import Path
import contextlib,hashlib,http.server,json,os,resource,socket,subprocess as sp,sys,tempfile,threading,time,uuid
from unittest.mock import patch
import argparse
parser=argparse.ArgumentParser(description="Explicit synthetic native Brave tab and cancel witness")
parser.add_argument("--private-native",action="store_true",required=True)
for name in ("sway","sway-sha256","sway-lib","brave","render-device"):
    parser.add_argument("--"+name,required=True)
opts=parser.parse_args()
ROOT=Path(__file__).resolve().parents[2]
SWAY=Path(opts.sway).resolve(strict=True)
SWAY_LIB=Path(opts.sway_lib).resolve(strict=True)
BRAVE=Path(opts.brave).resolve(strict=True)
assert hashlib.sha256(SWAY.read_bytes()).hexdigest()==opts.sway_sha256
resource.setrlimit(resource.RLIMIT_CORE,(0,0))
sys.path[:0]=[str(ROOT/"scripts/power"),str(ROOT/"services/time")]
import brave_session_owner as bo
bo.version_check(BRAVE)
def wait(fn,seconds=45):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        r=fn()
        if r:return r
        time.sleep(.15)
    raise AssertionError("private fixture timeout")
def note(*a):print(*a,flush=True)
lock=threading.Lock();state={"phase":"setup","claimed":0,"snapshots":[],"visits":set(),"errors":[]}
PAGES={"/a1","/a2","/b1","/b2"}
class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path=="/plan":
            with lock:
                setup=state["phase"]=="setup" and state["claimed"]==0
                if setup:state["claimed"]+=1
            return self.reply(json.dumps({"setup":setup}).encode(),"application/json")
        if self.path not in PAGES:self.send_error(404);return
        with lock:state["visits"].add(self.path)
        self.reply(("<!doctype html><title>Private "+self.path+"</title><p>Committed synthetic page</p>").encode(),"text/html")
    def do_POST(self):
        if self.path!="/snapshot":self.send_error(404);return
        n=int(self.headers.get("Content-Length","0"))
        if not 0<n<10000:self.send_error(400);return
        r=json.loads(self.rfile.read(n))
        with lock:
            if "error" in r:state["errors"].append(r["error"])
            else:state["snapshots"].append((state["phase"],r))
        self.reply(b"ok","text/plain")
    def reply(self,body,kind):
        self.send_response(200);self.send_header("Content-Type",kind);self.send_header("Content-Length",str(len(body)));self.end_headers();self.wfile.write(body)
    def log_message(self,*args):pass
http=http.server.ThreadingHTTPServer(("127.0.0.1",0),Handler);threading.Thread(target=http.serve_forever,daemon=True).start()
base_url=f"http://127.0.0.1:{http.server_address[1]}"
expected=sorted([((0,"/a1",False),(1,"/a2",True)),((0,"/b1",True),(1,"/b2",False))])
def signature(snapshot):
    if not isinstance(snapshot,list):return None
    try:return sorted(tuple((t["index"],t["path"],t["active"]) for t in w) for w in snapshot)
    except (KeyError,TypeError):return None
def correct_snapshot(phase):
    with lock:
        if state["errors"]:raise AssertionError(state["errors"])
        for p,s in reversed(state["snapshots"]):
            if p==phase and signature(s)==expected:return s
        return None

with tempfile.TemporaryDirectory(prefix="pa-timew-tabs-native-",dir="/dev/shm") as temp:
    t=Path(temp);note("PRIVATE TAB FIXTURE",t)
    for n in ("home","config","data","cache","state","profile","xx-state","extension"):(t/n).mkdir(mode=0o700)
    ext=t/"extension"
    (ext/"manifest.json").write_text(json.dumps({"manifest_version":3,"name":"Private synthetic tab witness","version":"1.0",
        "permissions":["tabs"],"host_permissions":["http://127.0.0.1/*"],"background":{"service_worker":"worker.js"}}))
    (ext/"worker.js").write_text("""
const base=BASE;
let running=false;
async function send(value){await fetch(base+"/snapshot",{method:"POST",body:JSON.stringify(value)});}
async function snapshot(){
  const windows=await chrome.windows.getAll({windowTypes:["normal"],populate:true});
  const result=windows.map(w=>w.tabs.slice().sort((a,b)=>a.index-b.index).map(t=>{
    let path="uncommitted";try{const u=new URL(t.url);if(u.origin===base)path=u.pathname;}catch(_){}
    return {index:t.index,path,active:t.active};
  }));
  await send(result);
}
async function start(){
  if(running)return;running=true;
  try{
    const plan=await (await fetch(base+"/plan")).json();
    if(plan.setup){
      let ws=[];
      for(let i=0;i<100;i++){ws=await chrome.windows.getAll({windowTypes:["normal"],populate:true});if(ws.length===1&&ws[0].tabs.length===1)break;await new Promise(r=>setTimeout(r,100));}
      if(ws.length!==1||ws[0].tabs.length!==1)throw Error("initial private window not unique");
      const first=ws[0];
      await chrome.tabs.update(first.tabs[0].id,{url:base+"/a1"});
      await chrome.tabs.create({windowId:first.id,index:1,url:base+"/a2",active:true});
      const second=await chrome.windows.create({url:[base+"/b1",base+"/b2"],focused:true});
      const tabs=await chrome.tabs.query({windowId:second.id});
      await chrome.tabs.update(tabs.find(t=>t.index===0).id,{active:true});
    }
    await snapshot();
    setInterval(()=>snapshot().catch(()=>{}),500);
  }catch(e){await send({error:String(e)});}
}
chrome.runtime.onStartup.addListener(start);
chrome.runtime.onInstalled.addListener(start);
chrome.tabs.onUpdated.addListener(()=>{if(!running)start();});
start();
""".replace("BASE",json.dumps(base_url),1))
    base={"HOME":str(t/"home"),"USER":os.environ.get("USER","mapple"),"LOGNAME":os.environ.get("USER","mapple"),
          "PATH":"/usr/bin:/bin","LANG":"C.UTF-8","XDG_CONFIG_HOME":str(t/"config"),"XDG_DATA_HOME":str(t/"data"),
          "XDG_CACHE_HOME":str(t/"cache"),"XDG_STATE_HOME":str(t/"state"),"WLR_BACKENDS":"headless",
          "WLR_HEADLESS_OUTPUTS":"1","WLR_LIBINPUT_NO_DEVICES":"1","WLR_RENDER_DRM_DEVICE":opts.render_device,
          "WLR_RENDERER_ALLOW_SOFTWARE":"1","XDG_CURRENT_DESKTOP":"sway","PYTHONDONTWRITEBYTECODE":"1",
          "DBUS_SESSION_BUS_ADDRESS":"unix:path="+str(t/"no-session-bus"),"DBUS_SYSTEM_BUS_ADDRESS":"unix:path="+str(t/"no-system-bus"),
          "PIPEWIRE_REMOTE":"no-pipewire","PULSE_SERVER":"unix:"+str(t/"no-pulse"),"SWAYPX_TIMEW_XX_IDENTITY":"1",
          "SWAYPX_TIMEW_XX_STATE_DIR":str(t/"xx-state"),"SWAYPX_TIMEW_XX_CLIENT_EXE":str(BRAVE),
          "SWAYPX_TIMEW_XX_APP_ID":"brave-browser","TMPDIR":"/dev/shm"}
    args=[str(BRAVE),"--user-data-dir="+str(t/"profile"),"--ozone-platform=wayland",
          "--enable-features=WaylandSessionManagement","--no-first-run","--no-default-browser-check",
          "--disable-background-networking","--disable-sync","--disable-component-update","--disable-default-apps",
          "--disable-gpu","--disable-breakpad","--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost",
          "--no-proxy-server","--disable-extensions-except="+str(ext),"--load-extension="+str(ext)]
    def compositor(phase):
        rt=t/("runtime-"+phase);rt.mkdir(mode=0o700)
        env=dict(base,XDG_RUNTIME_DIR=str(rt),PIPEWIRE_RUNTIME_DIR=str(rt),LD_LIBRARY_PATH=str(SWAY_LIB))
        cfg=t/("sway-"+phase+".conf");cfg.write_text("xwayland disable\noutput * mode 1920x1080\n")
        child=sp.Popen([str(SWAY),"-c",str(cfg)],env=env,cwd=t/"home",stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        sock=wait(lambda:next(iter(rt.glob("sway-ipc.*.sock")),None));display=wait(lambda:next((q for q in rt.glob("wayland-*") if q.is_socket()),None))
        assert str(child.pid) in sock.name
        env.update(SWAYSOCK=str(sock),WAYLAND_DISPLAY=display.name);env.pop("LD_LIBRARY_PATH")
        return child,env
    def receipts(env):
        tree=json.loads(sp.check_output(["/usr/bin/swaymsg","-s",env["SWAYSOCK"],"-r","-t","get_tree"],env=env,timeout=5))
        return sorted(i for _,i in bo.scoped_windows(tree) if i is not None)
    sway1,env1=compositor("save");p=None;sway2=None;p2=None;end=None;srv=None
    try:
        p=sp.Popen(args+["--new-window","about:blank"],env=env1,stdout=sp.DEVNULL,stderr=(t/"private-brave-save.log").open("wb"))
        wait(lambda:correct_snapshot("setup"),60)
        wait(lambda:len(receipts(env1))==2)
        wait(lambda:state["visits"]==PAGES)
        saved_receipts=receipts(env1)
        assert len(set(saved_receipts))==2
        time.sleep(5)
        note("ACTUAL_BRAVE_NATIVE_TWO_WINDOWS_FOUR_TABS_ORDER_AND_ACTIVE_SAVE_PASS")
        with patch.dict(os.environ,env1,clear=True):
            scope=bo.native_scope();assert scope["pid"]==p.pid and scope["count"]==2
            end=bo.SessionEnd(p,BRAVE,session=scope["session"])
            req={"version":1,"action":"session-ending","nonce":str(uuid.uuid4()),**{k:scope[k] for k in ("session","digest","count")}}
            canceled=end.end(req,still_requested=lambda:False)
            assert canceled["status"]=="canceled" and not end.attempted and p.poll() is None and receipts(env1)==saved_receipts
            note("PRE_DISPATCH_CANCEL_PASS_BROWSER_REMAINS_NO_SIGNAL_NO_POWER")
            runtime=bo.runtime_path();runtime.mkdir(mode=0o700);endpoint=runtime/"owner.sock"
            srv=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM);srv.bind(str(endpoint));os.chmod(endpoint,0o600);srv.listen(1);srv.settimeout(20)
            bo.publish_owner(runtime,endpoint,end)
            done=threading.Event();release=threading.Event();results=[]
            def server():
                conn,_=srv.accept()
                with conn:
                    r=end.end(bo.message(conn),still_requested=lambda:bo.connected(conn))
                    results.append(r);done.set()
                    # Deliberated fixture-only reply delay makes cancellation
                    # after irreversible actual dispatch deterministic.
                    release.wait(10)
                    try:bo.send(conn,r)
                    except OSError:pass
            th=threading.Thread(target=server);th.start()
            power=sp.Popen(["/usr/bin/python3","-B",str(ROOT/"scripts/power/session_pre_exit.py")],env=env1)
            assert done.wait(30) and end.attempted and p.returncode==0 and power.poll() is None
            power.terminate();assert power.wait(timeout=5)==23
            release.set();th.join(timeout=5)
            assert not th.is_alive() and results[0]["status"]=="clean-child-exit" and sway1.poll() is None
            assert end.end(req)["status"]=="refused"
            note("POST_DISPATCH_CANCEL_PASS_REAL_BROWSER_RC0_PRIVATE_COMPOSITOR_ALIVE_NO_POWER_NO_RETRY")
        end.close();end=None;srv.close();srv=None
        sway1.terminate();sway1.wait(timeout=10)
        with lock:state["phase"]="restore"
        sway2,env2=compositor("restore")
        p2=sp.Popen(args+["--restore-last-session"],env=env2,stdout=sp.DEVNULL,stderr=(t/"private-brave-restore.log").open("wb"))
        wait(lambda:len(receipts(env2))==2,60)
        assert receipts(env2)==saved_receipts
        wait(lambda:correct_snapshot("restore"),60)
        with lock:assert state["claimed"]==1
        note("EXPLICIT_COLD_RELAUNCH_PASS_SAME_TWO_ACTUAL_OPAQUE_RECEIPTS_FOUR_TABS_MEMBERSHIP_ORDER_ACTIVE_MATCH")
    except Exception:
        with lock:note("PRIVATE_FIXTURE_STATUS",state["claimed"],len(state["snapshots"]),len(state["visits"]),state["errors"])
        raise
    finally:
        if end:end.close()
        if srv:srv.close()
        for child in (p2,p):
            if child is not None and child.poll() is None:
                child.terminate()
                try:child.wait(timeout=6)
                except sp.TimeoutExpired:child.kill();child.wait()
        for s in (sway2,sway1):
            if s is not None and s.poll() is None:
                s.terminate()
                try:s.wait(timeout=8)
                except sp.TimeoutExpired:s.kill();s.wait()
http.shutdown();http.server_close()
