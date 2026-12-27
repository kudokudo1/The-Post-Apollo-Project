"""Private real stereo graph: arbitrary attested producer -> PX-6 Patch In."""
from contextlib import ExitStack
import fcntl
import json
import os
from pathlib import Path
import subprocess
import select
import sys
import time

import test_socket_defined_audio_patch as f

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "scripts/audio"), str(ROOT / "scripts/media")]
from audio_io_owner import OUTPUT_PROVIDERS
from hifi_deck_out import publish_owned_audio_output
from px6_patch_input import connect, plan
from px6_patch_split import SplitMatrix, TAG, props
from px6_speaker_mix import PREFIX, STRIPS, SpeakerMix, node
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
    def sink(name):
        f.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                  f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        return f.eventually_endpoint(name)
    def wire(source, target):
        for ch in ("FL", "FR"):
            ids = [(source[0], source[1] + ch), (target[0], target[1] + ch)]
            mapping = f.wait_for(lambda: p if all(i in (p := f.key_to_ports()) for i in ids) else None)
            f.command("pw-link", str(mapping[ids[0]]), str(mapping[ids[1]]))
    def feed(stack, label, target, pair):
        raw = runtime / (label + ".raw")
        f.make_tone(raw, *pair)
        f.start(stack, f.cat_args("-p", label), stdin=stack.enter_context(raw.open("rb")))
        wire((label, "output_"), (target, "playback_"))
    source = "optical:line-out"
    alternative = "fixture:second-verified"
    physical = sink("fixture-physical-output")
    optical = sink("fixture-optical-source")
    second = sink("fixture-second-source")
    lib, cd, alt = (220, 330), (440, 660), (550, 770)

    with ExitStack() as stack, SpeakerMix(session=Session(),insert_targets=STRIPS+("main",) if os.environ.get("PA_TEST_INSERT_ALL")=="1" else ()) as mix, SpeakerOutput(mix, physical.serial) as spk:
        mix._publish(output=str(physical.serial))
        for port, endpoint in ((source, optical), (alternative, second)):
            if port == alternative:
                OUTPUT_PROVIDERS[port] = ("second-profile", "owner", "export.json")
            directory, lock, export = OUTPUT_PROVIDERS[port]
            folder = runtime / directory
            folder.mkdir(mode=0o700, exist_ok=True)
            fd = os.open(folder / lock, os.O_CREAT | os.O_RDWR, 0o600)
            stack.callback(os.close,fd)
            fcntl.flock(fd, fcntl.LOCK_EX)
            epoch = stack.enter_context(publish_owned_audio_output(folder / export, port,
                        node(f.graph(), endpoint.name, "Audio/Sink")))
            if port == source:
                first_epoch, first_lock = epoch, fd
            else:
                second_epoch = epoch

        before = runtime / "speaker.raw"
        f.start(stack, f.cat_args("-r", "speaker-witness"), stdout=stack.enter_context(before.open("wb")))
        wire((physical.name, "monitor_"), ("speaker-witness", "input_"))
        feed(stack, "library-test", mix.input_name("lib"), lib)
        feed(stack, "optical-test", optical.name, cd)
        feed(stack, "other-test", second.name, alt)
        def measure(pair):
            size = before.stat().st_size
            f.wait_for(lambda: before.stat().st_size > size + 48000)
            with before.open("rb") as audio:
                audio.seek(-19200, 2)
                return f.measure(audio.read(), pair)
        assert min(measure(lib)) > 1500 and max(measure(cd)) < 250
        try:
            plan(f.graph(), "px6:main-mix-out", mix.epoch)
        except ValueError:
            pass
        else:
            raise AssertionError("accepted its own mix")
        with connect(f.graph, source, first_epoch) as valid:
            assert valid() and spk.ready()
            assert min(measure(lib)) > 1500 and min(measure(cd)) > 1500
            assert max(measure(alt)) < 250
            mix.set_strip("patch", muted=True)
            assert max(measure(cd)) < 250 and min(measure(lib)) > 1500
            mix.set_strip("patch", muted=False)
            mix.set_strip("patch", gain=.65)
            audible = min(measure(cd))
            assert 250 < audible < 5000 and min(measure(lib)) > 1500, audible
        # Different frequencies are diagnostic signals, not music. The
        # physical tip's waveform must appear on both patch speaker lanes;
        # the ring's waveform must not leak into either one.
        mix.set_strip("patch", gain=1)
        with SplitMatrix(f.graph,source,first_epoch) as matrix:
            assert matrix.validate() and spk.ready()
            both_tip=measure((cd[0],cd[0]));both_ring=measure((cd[1],cd[1]))
            assert min(both_tip)>1500 and min(both_ring)>1500 and min(measure(lib))>1500,(both_tip,both_ring)
            assert abs(matrix.set_balance(-1)+1)<1e-5
            assert min(measure((cd[0],cd[0])))>min(both_tip)*1.8 and max(measure((cd[1],cd[1])))<250
            assert abs(matrix.set_balance(1)-1)<1e-5
            assert min(measure((cd[1],cd[1])))>min(both_ring)*1.8 and max(measure((cd[0],cd[0])))<250
            assert abs(matrix.set_balance(0))<1e-5 and min(measure(lib))>1500
            mix.set_strip("patch",muted=True)
            assert max(measure((cd[0],cd[0])))<250 and max(measure((cd[1],cd[1])))<250 and min(measure(lib))>1500
            mix.set_strip("patch",muted=False)
            cap,_=matrix.readback()
            f.command("pw-cli","set-param",str(cap["id"]),"Props",'{ params: [ "sumL:Gain 1" 0.25 ] }')
            try:matrix.validate()
            except ValueError:pass
            else:raise AssertionError("foreign split control accepted")
        f.wait_for(lambda:not any(props(x).get(TAG)==matrix.token for x in f.graph()))
        assert max(measure((cd[0],cd[0])))<250 and max(measure((cd[1],cd[1])))<250
        process=subprocess.Popen([sys.executable,"-B",str(ROOT/"scripts/audio/px6_patch_input.py"),source,first_epoch,
                                  json.dumps([mix.playback["patch"][0],str(mix.playback["patch"][1]),str(physical.serial)]),"split"],
                                 stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            def line():
                assert select.select([process.stdout],[],[],4)[0],"split worker no receipt"
                return process.stdout.readline().strip()
            assert line()=="PATCH IN READY"
            # Text buffering may have the second line already in Python.
            assert process.stdout.readline().strip()=="PATCH IN BALANCE 0"
            process.stdin.write('{"balance":0.8}\n');process.stdin.flush()
            assert abs(float(line().removeprefix("PATCH IN BALANCE "))-.8)<1e-5
        finally:
            SpeakerMix._stop(process)
        print("PX6_PATCH_IN_SPLIT_PCM_PASS",flush=True)
        with connect(f.graph, source, first_epoch, mode="mono") as valid:
            assert valid() and spk.ready()
            assert min(measure((cd[0],cd[0]))) > 1500, measure((cd[0],cd[0]))
            assert max(measure((cd[1],cd[1]))) < 250 and min(measure(lib)) > 1500
            assert max(measure(alt)) < 250
            mix.set_strip("patch", muted=True)
            assert max(measure((cd[0],cd[0]))) < 250 and min(measure(lib)) > 1500
            mix.set_strip("patch", muted=False)
            fcntl.flock(first_lock, fcntl.LOCK_UN)
            try:
                valid()
            except ValueError:
                pass
            else:
                raise AssertionError("lost owner accepted")
        assert max(measure((cd[0],cd[0]))) < 250 and min(measure(lib)) > 1500
        mix.set_strip("patch", gain=1)
        with connect(f.graph, alternative, second_epoch):
            assert min(measure(alt)) > 1500 and min(measure(lib)) > 1500
            assert max(measure(cd)) < 250
        assert max(measure(alt)) < 250 and min(measure(lib)) > 1500
        if os.environ.get("PA_TEST_WIDGET_IO") == "1":
            fcntl.flock(first_lock, fcntl.LOCK_EX)
            os.link(runtime / "mix.json", runtime / "px6-speaker-mix.json")
            sizes=[(1366,980),(1800,1440)]
            only=os.environ.get("PA_TEST_WIDGET_WIDTH")
            for width,height in sizes:
                if not only or str(width)==only:
                    run_widget(runtime,width,height,first_epoch)
    print("PX6_PATCH_IN_STEREO_MONO_PASS")
def run_widget(runtime, width, height, epoch):
    config = runtime / "sway-test.conf"
    config.write_text(f"xwayland disable\noutput HEADLESS-1 mode --custom {width}x{height}\nseat seat0 fallback true\n")
    env = dict(os.environ, WLR_BACKENDS="headless", WLR_RENDERER="pixman",
               WLR_LIBINPUT_NO_DEVICES="1", QT_QPA_PLATFORM="wayland", QT_QUICK_BACKEND="software",
               POST_APOLLO_PX6_SPEAKER_MIX="1", PA_TEST_OPTICAL_EPOCH=epoch)
    for key in ("DISPLAY","WAYLAND_DISPLAY","WAYLAND_SOCKET","SWAYSOCK"):
        env.pop(key, None)
    with ExitStack() as stack:
        log = runtime / "sway.log"
        comp = subprocess.Popen(["/usr/bin/sway", "--unsupported-gpu", "-c", str(config)],
                                stdout=stack.enter_context(log.open("wb")), stderr=subprocess.STDOUT, env=env)
        stack.callback(SpeakerMix._stop, comp)
        env["WAYLAND_DISPLAY"] = f.wait_for(lambda: next((p.name for p in runtime.glob("wayland-*") if p.is_socket()), None))
        env["QT_WAYLAND_SHELL_INTEGRATION"] = "xdg-shell"
        env["SWAYSOCK"] = str(f.wait_for(lambda: next(iter(runtime.glob("sway-ipc.*.sock")), None)))
        shell_root = runtime / f"widget-{width}"
        shell_root.mkdir(mode=0o700)
        for folder in ("assets","components","doc","modules","scripts","services","widgets"):
            (shell_root / folder).symlink_to(ROOT / folder, target_is_directory=True)
        shell = shell_root / "shell.qml"
        shell.write_bytes(Path(__file__).with_name("Px6PatchInNative.qml").read_bytes())
        try:
            qs = subprocess.run(["/usr/bin/qs","--no-color","-p",str(shell)],env=env,capture_output=True,text=True,timeout=37)
        except subprocess.TimeoutExpired as exc:
            print((exc.stdout or b"").decode(errors="replace")[-8000:],file=sys.stderr)
            print((exc.stderr or b"").decode(errors="replace")[-12000:],file=sys.stderr)
            raise
        output = qs.stdout + qs.stderr
        assert qs.returncode == 0 and f"PX6_PATCH_IN_UI_PASS {width}" in output, output[-10000:]
        print(next(line for line in output.splitlines() if "PX6_PATCH_IN_UI_PASS " in line), flush=True)

if __name__ == "__main__":
    main()
