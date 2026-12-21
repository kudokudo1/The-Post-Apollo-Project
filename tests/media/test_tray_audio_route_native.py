"""Synthetic-only proof: typed PX-6 MAIN to Tray monitoring, and no implicit output."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import time

import test_socket_defined_audio_patch as f
from media_deck_patch import match, read_sockets
from px6_speaker_mix import PREFIX, SpeakerMix

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/audio/tray_audio_route.py"
SOURCE = "px6:main-mix-out"
FREQUENCIES = 377, 569


def receipt(process):
    assert select.select([process.stdout], [], [], 8)[0], "no Tray status"
    row = process.stdout.readline()
    assert row, process.poll()
    return json.loads(row)


def connect(source, target):
    for ch in ("FL", "FR"):
        wanted = [(source[0], source[1] + ch), (target[0], target[1] + ch)]
        mapping = f.wait_for(lambda: p if all(i in (p := f.key_to_ports()) for i in wanted) else None)
        f.command("pw-link", *(str(mapping[i]) for i in wanted))


def sample(path):
    old = path.stat().st_size
    time.sleep(.22)
    f.wait_for(lambda: path.stat().st_size > old + 30000)
    with path.open("rb") as audio:
        audio.seek(-19200, 2)
        return f.measure(audio.read(), FREQUENCIES)


def main():
    f.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    assert match(read_sockets(), SOURCE, "tray:audio-in").input.id == "tray:audio-in"

    class Session:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(f.graph)
        command = staticmethod(f.command)

    with ExitStack() as stack, SpeakerMix(session=Session()) as mix:
        names = [f"private-tray-proof-{name}" for name in ("main","chosen","unrelated")]
        outputs, recordings = [], []
        for name in names:
            f.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                      f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
            outputs.append(f.eventually_endpoint(name).serial)
            path = runtime / (name + ".raw")
            recordings.append(path)
            reader = name + "-read"
            f.start(stack, f.cat_args("-r", reader), stdout=stack.enter_context(path.open("wb")))
            connect((name,"monitor_"),(reader,"input_"))
        tone = runtime / "tray.raw"
        f.make_tone(tone,*FREQUENCIES)
        f.start(stack,f.cat_args("-p","tray-synthetic-stereo"),stdin=stack.enter_context(tone.open("rb")))
        connect(("tray-synthetic-stereo","output_"),(mix.input_name("lib"),"playback_"))
        mix._publish(output=str(outputs[0]))
        args = [sys.executable,"-B",str(HELPER), SOURCE, mix.epoch]
        inventory = json.loads(subprocess.check_output([*args[:3],"--outputs"],text=True,timeout=4))
        assert str(outputs[1]) in {o["serial"] for o in inventory["devices"]}
        assert str(outputs[0]) not in {o["serial"] for o in inventory["devices"]}
        rejected = subprocess.run([*args,str(outputs[0]),"100"],capture_output=True,text=True,timeout=5)
        assert rejected.returncode and "DIFFER" in rejected.stdout, rejected.stdout
        stale = subprocess.run([*args[:-1],"0"*32,str(outputs[1]),"100"],capture_output=True,text=True,timeout=5)
        assert stale.returncode and "CHANGED" in stale.stdout, stale.stdout
        assert max(sample(recordings[1])) < 150
        before_default = f.command("wpctl","inspect","@DEFAULT_AUDIO_SINK@")
        route = subprocess.Popen([*args,str(outputs[1]),"0"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
        stack.callback(SpeakerMix._stop,route)
        assert receipt(route)["state"] == "ready"
        assert max(sample(recordings[1])) < 150, "initial gain must stay silent"
        route.stdin.write("100\n"); route.stdin.flush()
        assert receipt(route) == {"state":"level","level":100}
        first = sample(recordings[1])
        assert min(first) > 1500 and max(sample(recordings[2])) < 150
        route.stdin.write("35\n"); route.stdin.flush()
        assert receipt(route)["level"] == 35
        attenuated = sample(recordings[1])
        assert min(attenuated) > 40 and all(b < a*.8 for a,b in zip(first,attenuated)), (first,attenuated)
        assert max(sample(recordings[0])) < 150 and max(sample(recordings[2])) < 150
        route.stdin.write('{"mute":true}\n'); route.stdin.flush()
        assert receipt(route) == {"state":"mute","muted":True}
        assert max(sample(recordings[1])) < 150, "mute must silence only the verified Tray stream"
        assert max(sample(recordings[0])) < 150 and max(sample(recordings[2])) < 150
        route.stdin.write('{"mute":false}\n'); route.stdin.flush()
        assert receipt(route) == {"state":"mute","muted":False}
        restored = sample(recordings[1])
        assert all(.75*a < b < 1.25*a for a,b in zip(attenuated,restored)), (attenuated,restored)
        route.stdin.write("0\n"); route.stdin.flush()
        assert receipt(route)["level"] == 0 and max(sample(recordings[1])) < 150
        assert f.command("wpctl","inspect","@DEFAULT_AUDIO_SINK@") == before_default
        # Revoking the source owner immediately disarms this worker; no device
        # or monitor is selected in its place.
        (runtime/"mix.json").unlink()
        assert receipt(route)["state"] == "failed"
        assert route.wait(4) != 0
        assert max(sample(recordings[1])) < 150
        mix._publish(output=str(outputs[0]))
        route = subprocess.Popen([*args,str(outputs[1]),"40"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True)
        stack.callback(SpeakerMix._stop,route)
        assert receipt(route)["state"] == "ready"
        assert min(sample(recordings[1])) > 40
        graph = f.graph()
        target = next(row["id"] for row in graph
            if row["type"] == "PipeWire:Interface:Node" and row.get("info",{}).get("props",{}).get("object.serial") == outputs[1])
        f.command("pw-cli","destroy",str(target))
        assert receipt(route)["state"] == "failed" and route.wait(4) != 0
        assert max(sample(recordings[2])) < 150
        print("TRAY_AUDIO_NATIVE_PASS",first,attenuated,flush=True)


if __name__ == "__main__":
    main()
