"""Foreground, opt-in PX-9 RCA receiver worker; no default or route takeover."""
from contextlib import ExitStack
import argparse
import json
from pathlib import Path
import os
import secrets
import signal
import select
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "media"))
from dedicated_hifi_owner import pin_graph, exited
from hifi_deck_out import Graph, serial, stop, sink, props, process_client, LINK, PORT
from media_deck_patch import ports
from px6_source_assignment import plan_source_assignments
from px6_speaker_mix import signature
from px6_native_meter_bindings import owner_pid
from px6_speaker_session import SpeakerOutput, exact_sink
from tray_audio_route import main as tray_output_inventory

CHANNELS = {"left": "FL", "right": "FR"}
PX9 = "post-apollo-px9-rca-receiver"
SOURCE_PREFIX = {"empress": "app-control:empress-out:rca:", "weather": "weather:out:rca:"}
WEATHER_STREAM = "mpd.post-apollo-weather-radio-owned"


def inspect_source(snapshot, kind, serial, peer=""):
    if kind not in SOURCE_PREFIX or (kind == "weather") != bool(peer):
        raise ValueError("Require the exact source program")
    assignment, = plan_source_assignments(snapshot, [("wx" if kind == "weather" else "emp", serial)])
    if kind == "weather":
        pid = owner_pid(peer)
        item=next((obj for obj in snapshot if obj["type"]=="PipeWire:Interface:Node"
                   and obj["id"]==assignment.node_id),None)
        if (not pid or assignment.node_name != WEATHER_STREAM or item is None
                or not process_client(snapshot,item,pid)):
            raise ValueError("Weather Radio owner is unavailable or changed")
    return assignment


class RcAudio:
    def __init__(self, graph, receiver, receiver_owner, listen, source, source_node,
                 source_kind="empress", source_peer=""):
        self.graph, self.receiver, self.owner = graph, receiver, receiver_owner
        self.listen, self.source, self.node = listen, source, source_node
        self.source_kind, self.source_peer = source_kind, source_peer
        self.active = {}

    def inspect(self):
        snapshot = self.graph.snapshot()
        if not self.listen.ready():
            raise ValueError("Exact assigned listening output disappeared")
        rec = sink(snapshot, PX9)
        if signature(rec) != signature(self.receiver) or not process_client(snapshot, rec, self.owner.pid):
            raise ValueError("PX-9 receiver identity changed")
        source = inspect_source(snapshot, self.source_kind, self.source, self.source_peer)
        if source.node_id != self.node:
            raise ValueError("Selected RCA audio stream changed")
        input_ports = ports(snapshot, rec["id"], "in")
        outgoing = dict(zip(("left", "right"), source.ports))
        incoming = {ch:input_ports[key] for ch,key in CHANNELS.items()}
        allowed = {(a,b):token for _,token,(a,b),_,_ in self.active.values()}
        selected_speaker_ports = set(ports(snapshot, self.listen.dest[0], "in").values())
        observed = {}
        for edge in snapshot:
            if edge["type"] != LINK or not edge.get("info"):
                continue
            pair = edge["info"]["output-port-id"], edge["info"]["input-port-id"]
            if pair[0] in outgoing.values() and pair[1] in selected_speaker_ports:
                raise ValueError("Choose a different speaker; this app already plays through it")
            if pair[1] not in incoming.values():
                continue  # Existing app routes to other devices remain untouched.
            key = props(edge).get("post-apollo.px9-rca.link")
            if pair in observed or pair not in allowed or key != allowed[pair]:
                raise ValueError("PX-9 input is occupied; left unchanged")
            observed[pair] = key
        ids = set(outgoing.values()) | set(incoming.values())
        identity = {p["id"]:serial(p) for p in snapshot if p["type"] == PORT and p["id"] in ids}
        if identity.keys() != ids:
            raise ValueError("Exact stereo ports disappeared")
        for _,_,(src,dst),pins,_ in self.active.values():
            if (identity[src], identity[dst]) != pins:
                raise ValueError("Exact port identities changed")
        return outgoing,incoming,observed,identity

    def attach(self, channel, cable, source, target):
        if (channel not in CHANNELS or channel in self.active or not isinstance(cable,str) or not cable
                or any(existing == cable for existing, *_ in self.active.values())
                or source != SOURCE_PREFIX[self.source_kind] + channel
                or target != "optical:rca:" + channel):
            raise ValueError("Require one exact typed channel per cable and distinct seat")
        out, ins, _, identities = self.inspect()
        a,b = out[channel],ins[channel]
        tok = secrets.token_hex(16)
        handle = self.graph.cli([
            f"create-link {self.node} {a} {self.receiver['id']} {b} "
            "{ object.linger=false post-apollo.px9-rca.link=" + tok + " }"])
        self.active[channel] = (cable,tok,(a,b),(identities[a],identities[b]),handle)
        try:
            deadline = time.monotonic() + .65
            while time.monotonic() < deadline and handle.poll() is None:
                if self.inspect()[2].get((a,b)) == tok:
                    return
                time.sleep(.025)
            raise ValueError("Exact RCA channel did not verify")
        except BaseException:
            self.detach(channel,cable)
            raise

    def detach(self, channel, cable):
        owned = self.active.get(channel)
        if owned and owned[0] == cable:
            self.active.pop(channel)
            stop(owned[-1])

    def poll(self):
        if not self.active:
            return
        observed = self.inspect()[2]
        for _,token,pair,_,handle in self.active.values():
            if observed.get(pair) != token or handle.poll() is not None:
                raise ValueError("Exact RCA audio link was lost")


    def close(self):
        for channel,(cable,*_) in tuple(self.active.items()):
            self.detach(channel,cable)


class PinnedListen(SpeakerOutput):
    def __init__(self, mix, serial, env):
        super().__init__(mix, serial)
        self.env=env

    def __enter__(self):
        self.dest=signature(exact_sink(self.mix.graph(),self.serial))
        self.process=subprocess.Popen([
            "/usr/bin/pw-loopback","-n",self.send_name,"-m","[ FL FR ]","-l","20",
            "-C",str(self.mix.speaker[1]),"-P",str(self.dest[1]),
            "-i","{ node.name="+self.recv_name+" stream.capture.sink=true "
            "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
            "-o","{ node.name="+self.send_name+" node.dont-reconnect=true node.dont-fallback=true }"],
            env=self.env,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        try:
            until=time.monotonic()+3
            while time.monotonic()<until and self.process.poll() is None:
                if self.ready():
                    return self
                time.sleep(.04)
            raise ValueError("Exact listening links did not verify")
        except BaseException:
            self.__exit__()
            raise

    def ready(self):
        if not super().ready():
            return False
        entries=self.mix.graph()
        owned=[node for node in entries if props(node).get("node.name") in (self.recv_name,self.send_name)]
        return len(owned)==2 and all(process_client(entries,node,self.process.pid) for node in owned)


def provision(graph, stack):
    if any(props(item).get("node.name") == PX9 for item in graph.snapshot()):
        raise ValueError("An existing PX-9 receiver is left untouched")
    owner = graph.cli([
        f"create-node adapter {{ factory.name=support.null-audio-sink node.name={PX9} "
        "media.class=Audio/Sink audio.position=[FL,FR] object.linger=false "
        "node.virtual=true priority.session=0 }"
    ])
    stack.callback(stop,owner)
    until=time.monotonic()+2
    while time.monotonic()<until and owner.poll() is None:
        snapshot=graph.snapshot()
        try:
            found=sink(snapshot,PX9)
        except ValueError:
            time.sleep(.035)
            continue
        if process_client(snapshot,found,owner.pid):
            return found,owner
    raise ValueError("Owned PX-9 receiver did not appear")


def main():
    import fcntl
    import stat

    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--enable",action="store_true")
    parser.add_argument("--source-kind",choices=SOURCE_PREFIX,default="empress")
    parser.add_argument("--source-peer",default="")
    parser.add_argument("--source-serial",type=int,required=True)
    parser.add_argument("--output-serial",type=int,required=True)
    args=parser.parse_args()
    if (not args.enable or min(args.source_serial,args.output_serial)<=0
            or (args.source_kind == "weather") != bool(args.source_peer)
            or not stat.S_ISFIFO(os.fstat(sys.stdin.fileno()).st_mode)):
        parser.error("Require explicit activation, exact source/output, and the session lifetime pipe")
    def shutdown(*_):
        # Qt can tear down the process when the final cable is removed.
        # Always unwind the owned CLI links, receiver and loopback.
        raise SystemExit(0)
    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)
    runtime=Path(os.environ.get("XDG_RUNTIME_DIR", ""))
    info=runtime.lstat()
    if (runtime!=Path("/run/user")/str(os.getuid()) or not os.getuid()
            or not stat.S_ISDIR(info.st_mode) or info.st_uid!=os.getuid() or stat.S_IMODE(info.st_mode)!=0o700):
        raise ValueError("Require the private current PipeWire runtime")
    with ExitStack() as stack:
        lock=os.open(runtime/"post-apollo-px9-rca.lock",os.O_CREAT|os.O_RDWR|os.O_NOFOLLOW,0o600)
        stack.callback(os.close,lock)
        fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        root=Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="px9-rca-",dir=runtime)))
        live=stack.enter_context(pin_graph(runtime,root))
        env={"PATH":"/usr/bin","HOME":str(root),"XDG_CONFIG_HOME":str(root),
             "XDG_RUNTIME_DIR":str(runtime),"PIPEWIRE_RUNTIME_DIR":str(root),
             "PIPEWIRE_REMOTE":"pipewire-0","LC_ALL":"C.UTF-8"}
        graph=Graph(env)
        snapshot=graph.snapshot()
        exact_sink(snapshot,args.output_serial)
        source=inspect_source(snapshot,args.source_kind,args.source_serial,args.source_peer)
        receiver,receiving_owner=provision(graph,stack)

        # Existing exact monitor authorizer is reused, not default or Line Out.
        mix=SimpleNamespace(graph=graph.snapshot,prefix="post-apollo-px9-rca-",
            speaker=signature(receiver),speaker_name=PX9,
            session=SimpleNamespace(fixture=False))
        listen=stack.enter_context(PinnedListen(mix,args.output_serial,env))
        route=RcAudio(graph,receiver,receiving_owner,listen,args.source_serial,source.node_id,
                      args.source_kind,args.source_peer)
        stack.callback(route.close)
        route.inspect()
        print(json.dumps({"state":"ready"}),flush=True)
        pending=b""
        while not exited(live):
            route.poll()
            if not listen.ready():
                raise ValueError("Chosen listening output was lost")
            if not select.select([0],[],[],.15)[0]:
                continue
            data=os.read(0,1024)
            if not data:
                return
            pending += data
            if len(pending)>4096:
                raise ValueError("Oversized RCA seat message")
            while b"\n" in pending:
                line,pending=pending.split(b"\n",1)
                packet=json.loads(line)
                if packet.get("action")=="attach" and set(packet)=={"action","channel","cable","source","target"}:
                    route.attach(packet["channel"],packet["cable"],packet["source"],packet["target"])
                elif packet.get("action")=="detach" and set(packet)=={"action","channel","cable"}:
                    route.detach(packet["channel"],packet["cable"])
                else:
                    raise ValueError("Invalid RCA seat message")
                print(json.dumps({"state":"connected" if route.active else "ready",
                                  "channels":sorted(route.active)}),flush=True)


if __name__=="__main__":
    try:
        if sys.argv[1:] == ["--outputs"]:
            tray_output_inventory(["--outputs"])
        else:
            main()
    except (OSError,ValueError,KeyError,RuntimeError,subprocess.SubprocessError) as exc:
        print(json.dumps({"state":"failed","reason":str(exc)[:160]}),flush=True)
        raise SystemExit(1)
