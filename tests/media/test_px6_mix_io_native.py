from contextlib import ExitStack
import os
import json
import sys
import subprocess
import wave
from pathlib import Path
import time

import test_socket_defined_audio_patch as f
from media_deck_patch import Socket, StereoPatchbay, read_sockets
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput

def main():
    f.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])

    class Session:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(f.graph)
        command = staticmethod(f.command)

    def wire(source, target):
        for ch in ("FL", "FR"):
            ids = [(source[0], source[1] + ch), (target[0], target[1] + ch)]
            mapping = f.wait_for(lambda: p if all(i in (p := f.key_to_ports()) for i in ids) else None)
            f.command("pw-link", str(mapping[ids[0]]), str(mapping[ids[1]]))

    frequencies = (440, 660)
    tone = runtime / "lib.raw"
    f.make_tone(tone, *frequencies)
    labels = ("px7:patch-1", "fixture:second-in", "fixture:other-in")
    names = dict(zip(labels, [PREFIX + x for x in ("record-in", "second-in", "other-in")]))
    with ExitStack() as stack, SpeakerMix(session=Session()) as mix:
        physical_name="fixture-master-physical"
        f.command("pw-cli","create-node","adapter","{ factory.name=support.null-audio-sink "
                  f"node.name={physical_name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        physical=f.eventually_endpoint(physical_name)
        spk=stack.enter_context(SpeakerOutput(mix,physical.serial))
        mix._publish(output=str(physical.serial))
        recordings = {}
        for label, name in names.items():
            f.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                      f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
            path = recordings[label] = runtime / (name + ".raw")
            client = name + "-read"
            f.start(stack, f.cat_args("-r", client), stdout=stack.enter_context(path.open("wb")))
            wire((name, "monitor_"), (client, "input_"))
        for label,name in (("physical",physical_name),("pre",mix.input_name("lib"))):
            path=recordings[label]=runtime/(label+".raw")
            client="master-witness-"+label
            f.start(stack,f.cat_args("-r",client),stdout=stack.enter_context(path.open("wb")))
            wire((name,"monitor_"),(client,"input_"))
        source = PREFIX + "original-take"
        f.start(stack, f.cat_args("-p", source), stdin=stack.enter_context(tone.open("rb")))
        wire((source, "output_"), (mix.input_name("lib"), "playback_"))
        sockets = read_sockets()
        for label in labels[1:]:
            sockets[label] = Socket(label, "in", "stereo", label)
        output = "px6:main-mix-out"
        patch = StereoPatchbay({output: mix.mix_endpoint(),
            **{label: f.eventually_endpoint(name) for label, name in names.items()},
            "px6:lib-in": f.eventually_endpoint(mix.input_name("lib"))}, sockets=sockets)
        patch.attach("recorder", output, labels[0])
        patch.attach("second-listener", labels[1], output)

        def measure(label):
            path = recordings[label]
            before = path.stat().st_size
            time.sleep(.18)
            f.wait_for(lambda: path.stat().st_size > before + 30000)
            with path.open("rb") as audio:
                audio.seek(-19200, 2)
                return f.measure(audio.read(), frequencies)

        assert min(measure(labels[0])) > 1500 and min(measure(labels[1])) > 1500
        assert max(measure(labels[2])) < 150
        # Application-facing owner write, measured at both typed MAIN
        # fanouts, the explicit speaker and the untouched raw pre-CUE tap.
        master=mix.speaker[0]
        physical_id=spk.dest[0]
        volume=lambda ident:f.command("wpctl","get-volume",str(ident)).strip()
        physical_before=volume(physical_id)
        strip_before=volume(mix.playback["lib"][0])
        pre_before=measure("pre")
        assert min(measure("physical"))>1500 and min(pre_before)>1500
        manifest=json.loads((runtime/"mix.json").read_text())
        assert manifest["master"]["kind"]=="main-monitor-volume" and manifest["master"]["id"]==master
        shell_root=runtime/"master-entry";shell_root.mkdir()
        repo=Path(__file__).resolve().parents[2]
        for folder in ("assets","components","doc","modules","scripts","services","widgets"):
            (shell_root/folder).symlink_to(repo/folder,target_is_directory=True)
        shell=shell_root/"shell.qml"
        shell.write_bytes(Path(__file__).with_name("Px6MasterOwnerNative.qml").read_bytes())
        published=runtime/"px6-speaker-mix.json"
        env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",POST_APOLLO_PX6_SPEAKER_MIX="1")
        def qml_master(target, absent=False):
            published.unlink(missing_ok=True)
            if absent:
                published.write_text(json.dumps({k:v for k,v in manifest.items() if k!="master"}))
            else:
                os.link(runtime/"mix.json",published)
            result=subprocess.run(["/usr/bin/qs","--no-color","-p",str(shell)],
                        env=dict(env,PA_MASTER_TARGET=str(target),PA_MASTER_ABSENT=str(int(absent))),
                        capture_output=True,text=True,timeout=12)
            output=result.stdout+result.stderr
            marker="PX6_MASTER_OWNER_UNAVAILABLE_PASS" if absent else "PX6_MASTER_OWNER_PASS"
            assert result.returncode==0 and marker in output,output[-7000:]
            print(next(line for line in output.splitlines() if marker in line),flush=True)
        qml_master(.5,absent=True)
        assert volume(master)=="Volume: 1.00"
        qml_master(.5)
        assert volume(master)=="Volume: 0.50"
        for label in (*labels[:2],"physical"):
            scores=measure(label)
            assert max(scores)<4500 and min(scores)>200,(label,scores)
        assert min(measure("pre"))>1500 and max(measure(labels[2]))<150
        assert volume(physical_id)==physical_before and volume(mix.playback["lib"][0])==strip_before
        qml_master(1)
        assert min(measure(labels[0]))>1500 and min(measure("physical"))>1500
        assert spk.ready()
        mix.set_strip("lib", muted=True)
        assert max(measure(labels[0])) < 150 and max(measure(labels[1])) < 150
        mix.set_strip("lib", muted=False)
        patch.detach("recorder")
        assert max(measure(labels[0])) < 150 and min(measure(labels[1])) > 1500
        try:
            patch.attach("feedback", output, "px6:lib-in")
        except ValueError as error:
            assert "own bus" in str(error), error
        else:
            raise AssertionError("PX-6 output fed its own strip")
        patch.detach("second-listener")
        assert max(measure(labels[1])) < 150
        script = Path(__file__).resolve().parents[2] / "scripts/audio/hifi_record_take.py"
        takes = runtime / "takes"
        args = [sys.executable, str(script), "--record-patch", output]
        stale = subprocess.run([*args, "0"*32, "--directory", str(takes)],
                               capture_output=True, text=True, timeout=5)
        assert stale.returncode and "OWNER CHANGED" in stale.stdout, stale.stdout
        recorder = subprocess.Popen([*args, mix.epoch, "--directory", str(takes)],
                                    stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        stack.callback(SpeakerMix._stop, recorder)
        time.sleep(1.5)
        log, _ = recorder.communicate("stop\n", timeout=4)
        saved = [o for line in log.splitlines() if (o := json.loads(line))["state"] == "saved"]
        assert recorder.returncode == 0 and len(saved) == 1, log
        with wave.open(str(next(takes.glob("*.wav"))), "rb") as take:
            assert min(f.measure(take.readframes(take.getnframes())[-19200:], frequencies)) > 1500
        if os.environ.get("PA_TEST_WIDGET_IO") == "1":
            (runtime / "px6-speaker-mix.json").unlink(missing_ok=True)
            os.link(runtime / "mix.json", runtime / "px6-speaker-mix.json")
            desktop = runtime / "sway.conf"
            desktop.write_text("xwayland disable\noutput HEADLESS-1 mode --custom 1800x1440\nseat seat0 fallback true\n")
            env = dict(os.environ, WLR_BACKENDS="headless", WLR_RENDERER="pixman",
                       WLR_LIBINPUT_NO_DEVICES="1", QT_QPA_PLATFORM="wayland", QT_QUICK_BACKEND="software",
                       POST_APOLLO_PX6_SPEAKER_MIX="1")
            for key in ("DISPLAY","WAYLAND_DISPLAY","WAYLAND_SOCKET","SWAYSOCK"):
                env.pop(key, None)
            log = runtime / "sway.log"
            compositor = subprocess.Popen(["/usr/bin/sway", "--unsupported-gpu", "-c", str(desktop)],
                                 stdout=stack.enter_context(log.open("wb")), stderr=subprocess.STDOUT, env=env)
            stack.callback(SpeakerMix._stop, compositor)
            display = f.wait_for(lambda: next((p.name for p in runtime.glob("wayland-*") if p.is_socket()), None))
            time.sleep(.6)
            assert compositor.poll() is None, log.read_text()
            env["WAYLAND_DISPLAY"] = display
            env["QT_WAYLAND_SHELL_INTEGRATION"] = "xdg-shell"
            repo = script.parents[2]
            shell_root = runtime / "widget-entry"
            shell_root.mkdir(mode=0o700)
            for folder in ("assets", "components", "doc", "modules", "scripts", "services", "widgets"):
                (shell_root / folder).symlink_to(repo / folder, target_is_directory=True)
            shell = shell_root / "shell.qml"
            shell.write_bytes(Path(__file__).with_name("Px6MixRecordInNative.qml").read_bytes())
            result = subprocess.run(["/usr/bin/qs", "--no-color", "-p", str(shell)],
                                    env=env, capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            assert result.returncode == 0 and "PATCH_RECORD_PASS" in output, output[-9000:]
            print(next(line for line in output.splitlines() if "PATCH_RECORD_PASS" in line), flush=True)
    print("PX6_MAIN_MIX_TYPED_AUDIO_FANOUT_PASS", flush=True)

if __name__ == "__main__":
    main()
