#!/usr/bin/env python3
"""Run only in an isolated network/mount namespace with synthetic MP3 and null PW."""
import json
import os
from pathlib import Path
import socket
import struct
import subprocess as sp
import sys
import time

ROOT = Path.cwd()
RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"])
assert ROOT.parent == Path("/dev/shm") and ROOT.name.startswith("apollo-hifi-radio.")
assert RUNTIME == ROOT / "runtime" and RUNTIME.stat().st_mode & 0o777 == 0o700
assert socket.if_nameindex() == [(1, "lo")]
assert not any(Path("/dev", name).exists() for name in ("snd", "input", "dri"))
# Required separate namespace witness comes from the outer preflight, never live.
assert os.readlink("/proc/self/ns/net") != os.environ["HOST_NET_NS"]
MEDIA = Path(sys.argv[1]).resolve()
sys.path.insert(0, str(MEDIA))
from dedicated_hifi_owner import DECK_PRESET
from hifi_owner_identity import birth_ticks

children = []


def launch(name, args, env=None):
    with (ROOT / (name + ".log")).open("wb") as target:
        proc = sp.Popen(args, stdin=sp.DEVNULL, stdout=target, stderr=sp.STDOUT, env=env)
    children.append(proc)
    return proc


def wait(predicate):
    for _ in range(125):
        try:
            result = predicate()
            if result:
                return result
        except (OSError, KeyError):
            pass
        time.sleep(.045)
    raise AssertionError("private resource unavailable")


def peer(path, proc):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(.5)
        conn.connect(str(path))
        assert struct.unpack("3i", conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[:2] == (proc.pid, os.getuid())
        return True


def competing_command(text):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(.5)
        conn.connect(str(RUNTIME / "other.sock"))
        assert struct.unpack("3i", conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[:2] == (other.pid, os.getuid())
        reply = conn.makefile("rb")
        assert reply.readline().startswith(b"OK MPD")
        conn.sendall(text.encode() + b"\n")
        result = []
        while (line := reply.readline()) != b"OK\n":
            assert line and not line.startswith(b"ACK"), line
            result.append(line)
        return result


try:
    pw = launch("pw", ["pipewire"])
    wait(lambda: peer(RUNTIME / "pipewire-0", pw))
    wp = launch("wp", ["wireplumber"])
    sp.run(["pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
            "node.name=apollo-radio-fixture node.description=Fixture media.class=Audio/Sink "
            "device.serial=TEST-4381 node.virtual=true object.linger=true audio.position=[ FL FR ] }"],
           check=True, timeout=5)
    def serial():
        for node in json.loads(sp.check_output(["pw-dump"], timeout=4)):
            props=node.get("info",{}).get("props",{})
            if props.get("node.name") == "apollo-radio-fixture":
                return props["object.serial"]
    sink_serial = wait(serial)
    sp.run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo",
            "-t", "2", "-f", "mp3", str(ROOT/"synthetic.mp3")], check=True, timeout=5)
    conf = ROOT / "other.conf"
    conf.write_text(f'''music_directory "{ROOT}/music"
playlist_directory "{ROOT}/home"
db_file "{ROOT}/other.db"
state_file "{ROOT}/other.state"
bind_to_address "{RUNTIME}/other.sock"
audio_output {{
 type "null"
 name "Competing silent player"
 mixer_type "software"
}}
''')
    other = launch("other", ["mpd", "--no-daemon", str(conf)])
    wait(lambda: peer(RUNTIME / "other.sock", other))
    competing_command("setvol 63")
    assert b"volume: 63\n" in competing_command("status")
    injection = '''import sys,time
from pathlib import Path
sys.path.insert(0,sys.argv.pop(1))
import dedicated_hifi_owner as owner
from radio_stream_relay import RadioStreamRelay
from radio_browser_catalog import RadioBrowserCatalogSource
CATALOG="https://example.org/station.mp3"
CATALOG_B="https://example.org/other.mp3"
BUFFER=Path("synthetic.mp3").read_bytes()
class Synth:
    def read(self,size):
        time.sleep(.075)
        return (BUFFER*4)[:size]
    def close(self): pass
def opener(uri):
    assert uri in (owner.DECK_PRESET,CATALOG,CATALOG_B)
    return Synth(),Synth()
owner.RadioStreamRelay=lambda:RadioStreamRelay(opener=opener)
original=RadioBrowserCatalogSource._request
RadioBrowserCatalogSource._request=lambda self,params: [{
"stationuuid":"c3082509-4676-4a65-8113-09a0444935e0","name":"Synthetic Station","lastcheckok":1,
"codec":"MP3","hls":0,"url_resolved":CATALOG},
{"stationuuid":"5735d481-16fa-44ff-b995-777dfc8a0a64","name":"Synthetic Other","lastcheckok":1,
"codec":"MP3","hls":0,"url_resolved":CATALOG_B}]
raise SystemExit(owner.main())
'''
    owner = launch("owner", ["/usr/bin/python3","-IB","-c",injection,str(MEDIA),
             "--run","--guarded-deck-radio","--music-directory",str(ROOT/"music"),
             "--sink-node","apollo-radio-fixture","--sink-serial",str(sink_serial)])
    owner_socket = RUNTIME / "post-apollo-media" / "owned-hifi.sock"
    wait(lambda: peer(owner_socket,owner))
    receipt = f"{owner.pid}:{birth_ticks(owner.pid)}"
    def cli(*args, expected=receipt, ok=True):
        p=sp.run(["/usr/bin/python3","-B",str(MEDIA/"media_controller_cli.py"),"--owned-hifi",
                  "--owned-hifi-peer",expected,*args],capture_output=True,text=True,timeout=5)
        if not ok:
            assert p.returncode != 0, p.stdout
            return
        assert p.returncode == 0, (p.stderr,p.stdout)
        result=json.loads(p.stdout)
        assert result["ok"],result
        return result["result"]
    epoch=cli("hifi-gain-read")["epoch"]
    cli("load","--source","direct-stream","--uri","https://example.org/denied.mp3",ok=False)
    assert cli("snapshot")["loaded"] is None
    assert cli("load","--source","direct-stream","--uri",DECK_PRESET)["autoplay"] is False
    assert cli("snapshot")["session"]["state"]=="stop"
    cli("play")
    def streaming():
        snapshot=cli("snapshot")
        return snapshot["radioHealth"]["state"]=="streaming" and snapshot["session"]["state"]=="play" and snapshot["session"]["ownedByController"]
    wait(streaming)
    assert cli("hifi-gain-set",epoch,"44")["percent"]==44
    cli("hifi-gain-set",epoch,"17",expected=f"{owner.pid}:1",ok=False)
    assert cli("hifi-gain-read")["percent"]==44
    original=cli("snapshot")["session"]["current"]["queueId"]
    queued_before=len(cli("queue")["items"])
    found=cli("search","Synthetic","--source","radio-browser")["browse"]["items"]
    assert len(found)==2
    for station in found*5:
        staged=cli("load","--source","radio-browser","--uri",station["ref"]["id"])
        assert staged["autoplay"] is False and staged["loaded"]["queueId"] is None
        assert len(staged["loaded"]["stageId"])==32
        assert len(cli("queue")["items"])==queued_before
        snapshot=cli("snapshot")
        assert snapshot["session"]["current"]["queueId"]==original
        assert snapshot["playing"]["queueId"]==original
        assert snapshot["playingRadioHealth"]["state"]=="streaming"
    cli("play")
    wait(streaming)
    assert len(cli("queue")["items"])==queued_before+1
    assert cli("snapshot")["session"]["current"]["queueId"]!=original
    print("PRIVATE RADIO STAGE PASS: ten alternating LOADs fixed queue length and preserved active Preset; explicit PLAY added one")
    assert cli("hifi-gain-set",epoch,"51")["percent"]==51
    cli("stop")
    assert b"volume: 63\n" in competing_command("status")
    owner.terminate()
    owner.wait(timeout=5)
    assert not owner_socket.exists()
    print("PRIVATE RADIO PASS: Preset & Radio streamed synthetic MP3, gain 44/51, stale peer refused, competing gain 63")
finally:
    for proc in reversed(children):
        if proc.poll() is None:
            proc.terminate()
    for proc in reversed(children):
        try: proc.wait(timeout=3)
        except sp.TimeoutExpired: proc.kill(); proc.wait()
