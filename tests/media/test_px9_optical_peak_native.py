"""Dedicated PX9 stereo peak, actual private optical owner and mounted UI."""
from array import array
from contextlib import ExitStack
import json
import math
import os
from pathlib import Path
import select
import signal
import shutil
import subprocess
import sys
import time
import wave

import test_socket_defined_audio_patch as f
from test_optical_io_native import OWNER_START
from audio_io_owner import resolve_output
from hifi_owner_identity import birth_ticks
from media_controller_cli import send
from px9_optical_peak import PORT, PREFIX, StereoPeak
from hifi_record_take import take_identity

REPO = Path(__file__).resolve().parents[2]
RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"])
MEDIA = REPO / "scripts/media"
AUDIO = REPO / "scripts/audio"


def make_wave(path, left, right):
    one = array("h")
    for i in range(48000):
        one.extend((round(left*math.sin(i*.07)), round(right*math.sin(i*.11))))
    with wave.open(str(path), "wb") as w:
        w.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
        w.writeframes(one.tobytes()*24)


def meter_nodes():
    return [x for x in f.graph() if str(f.props(x).get("node.name", "")).startswith(PREFIX)]


def verify_frame_parser():
    pcm = array("h", [-32768, 6000, 100, -16384]).tobytes()
    p = StereoPeak()
    for chunk in (pcm[:1], pcm[1:5], pcm[5:7], pcm[7:]):
        p.feed(chunk)
    assert p.frames == 2 and p.take() == (1000, 500)
    assert p.frames == 0 and p.take() == (0, 0)


def main():
    f.assert_private_graph()
    verify_frame_parser()
    music=RUNTIME/"music";music.mkdir()
    takes=RUNTIME/"takes";takes.mkdir(mode=0o700)
    make_wave(music/"left.wav",18000,2500)
    make_wave(music/"right.wav",1800,16000)
    make_wave(music/"silence.wav",0,0)
    take=takes/"Hi-Fi Take 2026-12-21 010203 aabbccdd.wav"
    make_wave(take,1800,16000);take.chmod(0o600)
    with ExitStack() as stack:
        start_code=OWNER_START.replace("optical=True)","optical=True, recorder_root=Path(sys.argv[3]))")
        log=RUNTIME/"optical-owner.log"
        env=dict(os.environ,PYTHONPATH=os.pathsep.join([str(MEDIA),str(AUDIO)]))
        proc=subprocess.Popen([sys.executable,"-B","-c",start_code,str(music),"optical",str(takes)],
             stdout=stack.enter_context(log.open("wb")),stderr=subprocess.STDOUT,env=env)
        stack.callback(lambda:proc.poll() is None and proc.terminate())
        path=RUNTIME/"post-apollo-media"/"owned-optical.sock"
        f.wait_for(lambda:path.is_socket() or proc.poll() is not None)
        assert proc.poll() is None,log.read_text()
        peer=f"{proc.pid}:{birth_ticks(proc.pid)}"
        def query(op,args=None):
            reply=send(path,op,args,owner_peer=peer)
            assert reply["ok"],(op,reply)
            return reply["result"]
        export=path.with_suffix(".audio.json")
        epoch=json.loads(export.read_text())["audioOutputs"][PORT]["epoch"]
        exact=resolve_output(f.graph(),PORT,epoch)
        def load(name):
            ref={"source":"local-mpd","kind":"track","id":name}
            state=query("snapshot")
            args={"opticalSeat":True,"expectedController":{k:state[k] for k in ("ownerEpoch","generation")}}
            loaded=query("load",dict(args,ref=ref))["loaded"]
            state=query("snapshot")
            return {"opticalSeat":True,"expectedController":{k:state[k] for k in ("ownerEpoch","generation")},
                "expectedLoaded":{"queueId":loaded["queueId"],"ref":ref}}
        def command(action,args):
            if action!="play":
                state=query("snapshot")
                args=dict(args,expectedController={k:state[k] for k in ("ownerEpoch","generation")})
            return query(action,args)
        def start_meter(pinned):
            return f.start(stack,[sys.executable,"-B",str(AUDIO/"px9_optical_peak.py"),pinned],stdout=subprocess.PIPE)
        def sample(process, test, timeout=4):
            deadline=time.monotonic()+timeout
            while time.monotonic()<deadline:
                if select.select([process.stdout],[],[],.2)[0]:
                    line=process.stdout.readline()
                    if not line:break
                    values=tuple(map(int,line.split()))
                    assert len(values)==2 and all(0<=n<=1000 for n in values)
                    if test(values):return values
                if process.poll() is not None:break
            current=f.graph()
            nodes=[x for x in current if x["type"].endswith(":Node") and ("optical" in str(f.props(x).get("node.name")) or "meter" in str(f.props(x).get("node.name")))]
            raise AssertionError(("meter samples unavailable",process.poll(),[(x["id"],f.props(x).get("node.name"),f.props(x).get("application.process.id"),f.props(x).get("object.serial")) for x in nodes]))
        def retire(process):
            if process.poll() is None:process.terminate()
            process.wait(timeout=2)
            f.wait_for(lambda:not meter_nodes())
        if os.environ.get("PA_PX9_METER_MOUNTED")=="1":
            mounted(stack,peer,epoch,take,proc)
            f.wait_for(lambda:not meter_nodes())
            return
        wrong=start_meter("0"*32);assert wrong.wait(timeout=2)!=0 and not meter_nodes()
        args=load("left.wav");command("play",args)
        process=start_meter(epoch)
        left=sample(process,lambda x:x[0]>200 and x[0]>x[1]*4)
        command("pause",args)
        # Passive monitor may stop receiving PCM when MPD pauses; never
        # manufacture zero samples from that absence. Stop the helper just
        # as the mounted port does, then verify actual silent playback.
        retire(process)
        command("stop",args)
        args=load("silence.wav");command("play",args)
        process=start_meter(epoch)
        silent=sample(process,lambda x:x==(0,0))
        retire(process)
        command("stop",args)
        print("PX9_EXACT_LR_PEAK_PASS",left,silent,exact.serial,flush=True)
        args=load("right.wav");command("play",args)
        process=start_meter(epoch)
        right=sample(process,lambda x:x[1]>200 and x[1]>x[0]*4)
        proc.send_signal(signal.SIGINT);proc.wait(timeout=4)
        f.wait_for(lambda:not path.exists() and not export.exists())
        f.wait_for(lambda:process.poll() is not None,timeout=5)
        f.wait_for(lambda:not meter_nodes())
        # Original epoch never attaches to a replacement exact bus.
        proc2=subprocess.Popen([sys.executable,"-B","-c",start_code,str(music),"optical",str(takes)],
            stdout=stack.enter_context((RUNTIME/"optical-replacement.log").open("wb")),stderr=subprocess.STDOUT,env=env)
        stack.callback(lambda:proc2.poll() is None and proc2.terminate())
        f.wait_for(lambda:path.is_socket() and export.exists() or proc2.poll() is not None)
        assert proc2.poll() is None
        epoch2=json.loads(export.read_text())["audioOutputs"][PORT]["epoch"]
        assert epoch2!=epoch
        old=start_meter(epoch);assert old.wait(timeout=3)!=0 and not meter_nodes()
        print("PX9_METER_OWNER_REPLACEMENT_PASS",right,flush=True)
        assert not meter_nodes()
        print("PX9_OPTICAL_METER_PRIVATE_PASS",flush=True)


def mounted(stack,peer,epoch,take,proc):
    # The private owner is a real process with verified private socket and
    # export, but does not run as an installed systemd user service. Substitute
    # just the discovery probe in the test shell, not transport or telemetry.
    env=dict(os.environ,WLR_BACKENDS="headless",WLR_RENDERER="pixman",
        WLR_LIBINPUT_NO_DEVICES="1",WLR_HEADLESS_OUTPUTS="1",QT_QPA_PLATFORM="wayland",
        QT_QUICK_BACKEND="software",PA_PX9_METER_PEER=peer,PA_PX9_METER_EPOCH=epoch,
        PA_PX9_METER_WIDTH=os.environ.get("PA_PX9_METER_WIDTH","520"),
        PA_PX9_METER_TAKE=json.dumps({"uri":take.as_uri(),"identity":take_identity(take.stat())}))
    for key in ("DISPLAY","WAYLAND_DISPLAY","WAYLAND_SOCKET","SWAYSOCK"):env.pop(key,None)
    cfg=RUNTIME/"sway.conf";cfg.write_text("xwayland disable\noutput HEADLESS-1 mode --custom 1800x1440\nseat seat0 fallback true\n")
    compositor=RUNTIME/"sway-private";shutil.copyfile("/usr/bin/sway",compositor);compositor.chmod(0o755)
    comp=subprocess.Popen([str(compositor),"--unsupported-gpu","-c",str(cfg)],
        stdout=stack.enter_context((RUNTIME/"sway.log").open("wb")),stderr=subprocess.STDOUT,env=env)
    stack.callback(lambda:comp.poll() is None and comp.terminate())
    env["WAYLAND_DISPLAY"]=f.wait_for(lambda:next((p.name for p in RUNTIME.glob("wayland-*") if p.is_socket()),None))
    shell=RUNTIME/"mounted";shell.mkdir()
    for folder in ("assets","components","doc","modules","services","widgets"):
        (shell/folder).symlink_to(REPO/folder,target_is_directory=True)
    (shell/"scripts").mkdir()
    for item in (REPO/"scripts").iterdir():
        if item.name!="media":(shell/"scripts"/item.name).symlink_to(item)
    (shell/"scripts/media").mkdir()
    for item in MEDIA.iterdir():
        if item.name!="hifi_persistent_player.py":(shell/"scripts/media"/item.name).symlink_to(item)
    (shell/"scripts/media/hifi_persistent_player.py").write_text("""
import json,os,sys
from pathlib import Path
sys.path[:0]=[str(Path(__file__).resolve().parent),str(Path(__file__).resolve().parent.parent/"audio")]
from media_controller_cli import send
from audio_io_owner import resolve_output
from media_deck_patch import graph
if sys.argv[1:]==["probe","optical"]:
 peer=os.environ["PA_PX9_METER_PEER"];epoch=os.environ["PA_PX9_METER_EPOCH"]
 endpoint=Path(os.environ["XDG_RUNTIME_DIR"])/"post-apollo-media"/"owned-optical.sock"
 row=send(endpoint,"sources",owner_peer=peer)
 assert row["ok"]
 resolve_output(graph(),"optical:line-out",epoch)
 print(json.dumps({"state":"ready","peer":peer,"audioEpoch":epoch}))
else:print(json.dumps({"state":"idle"}))
""")
    (shell/"shell.qml").write_text((REPO/"tests/fixtures/Px9OpticalMeterNative.qml").read_text())
    log=RUNTIME/"mounted.log"
    with log.open("w") as out:
        try:
            result=subprocess.run(["/usr/bin/qs","--no-color","-p",str(shell/"shell.qml")],
                env=env,stdout=out,stderr=subprocess.STDOUT,timeout=42)
        except subprocess.TimeoutExpired:
            raise AssertionError(log.read_text()[-10000:]) from None
    text=log.read_text()
    assert result.returncode==0 and "PX9_OPTICAL_METER_MOUNTED_PASS" in text,text[-10000:]
    print("\n".join(s for s in text.splitlines() if "PX9_MOUNTED_" in s or "PX9_OPTICAL_METER_MOUNTED_PASS" in s),flush=True)


if __name__=="__main__":
    main()
