"""Measure the authorized EMP route through the actual disposable PX-6 mix."""
from contextlib import ExitStack
import sys
import math
import struct
import subprocess
import threading
import os
from pathlib import Path
import time

import test_socket_defined_audio_patch as witness
from receiver_emp_seated import EmpSeat, Graph, RECEIVER
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput


def main():
    witness.assert_private_graph()
    from patch_channel_mode import apply_mode
    assert apply_mode(struct.pack("<hhhh", 32767, 32767, -32768, -32768), "mono") == struct.pack("<hhhh", 32767, 32767, -32768, -32768)
    assert apply_mode(struct.pack("<hh", 32767, -32767), "mono") == b"\0" * 4
    graph = Graph(os.environ.copy())
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    control, selected = witness.CONTROL, "pa-patch-fixture-explicit-speaker"
    app = "pa-patch-fixture-unassigned-app"

    class PrivateMix:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(witness.graph)
        command = staticmethod(witness.command)

    with ExitStack() as stack:
        for name in (RECEIVER, control, selected):
            witness.command("pw-cli", "create-node", "adapter",
                "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        source = runtime / "app.raw"
        witness.make_tone(source, 440, 660)
        def play_app():
            return witness.start(stack, witness.cat_args("-p", app), stdin=stack.enter_context(source.open("rb")))
        source_process = play_app()
        recordings = {}

        def wire(source, target, channel):
            mapped = witness.wait_for(
                lambda: p if all(k in (p := witness.key_to_ports()) for k in (source, target)) else None)
            witness.command("pw-link", str(mapped[source]), str(mapped[target]))

        for name in (control, selected):
            output = runtime / (name + ".pcm")
            recordings[name] = output
            capture = name + "-recorder"
            witness.start(stack, witness.cat_args("-r", capture), stdout=stack.enter_context(output.open("wb")))
            for channel in ("FL", "FR"):
                wire((name, "monitor_" + channel), (capture, "input_" + channel), channel)

        identifier = witness.eventually_endpoint(app)
        node_id, = [x["id"] for x in graph.snapshot() if witness.props(x).get("object.serial") == identifier.serial]
        speaker = witness.eventually_endpoint(selected)

        def measure(name):
            time.sleep(.35)
            with recordings[name].open("rb") as audio:
                audio.seek(-19200, 2)
                return witness.measure(audio.read(), (440, 660))

        def quiet(name):
            value = measure(name)
            assert max(value) < 150, value

        def spectrum(data, channel, freq):
            frames = tuple(struct.iter_unpack("<hh", data))
            k = 2 * math.pi * freq / witness.RATE
            x = sum(row[channel] * math.cos(i*k) for i, row in enumerate(frames))
            y = sum(row[channel] * math.sin(i*k) for i, row in enumerate(frames))
            return 2 * math.hypot(x, y) / len(frames)

        def sample():
            time.sleep(.4)
            with recordings[selected].open("rb") as f:
                f.seek(-19200, 2)
                return f.read()

        script = Path(__file__).resolve().parents[2] / "scripts/audio/patch_channel_mode.py"
        class OwnedStage:
            def __init__(self, mix):
                self.mix = mix
                self.lease = None
                self.emitter = None

            def close(self):
                if self.lease is not None:
                    # Cut the unique owned output process first, never flush it.
                    SpeakerMix._stop(self.emitter)
                    self.lease.close()
                    self.emitter = self.lease = None

            def start(self, mode):
                self.close()
                capture = "pa-patch-fixture-dsp-in"
                playback = "pa-patch-fixture-dsp-out"
                lease = self.lease = ExitStack()
                reader = witness.start(lease, witness.cat_args("-r", capture), stdout=-1)
                dsp = witness.start(lease, [sys.executable, "-B", str(script), mode],
                                    stdin=reader.stdout, stdout=-1)
                reader.stdout.close()
                self.emitter = witness.start(lease, witness.cat_args("-p", playback), stdin=dsp.stdout)
                dsp.stdout.close()
                starts, ends = set(), set()
                for ch in ("FL", "FR"):
                    wire((RECEIVER, "monitor_" + ch), (capture, "input_" + ch), ch)
                    wire((playback, "output_" + ch), (self.mix.input_name("emp"), "playback_" + ch), ch)
                    mapped = witness.key_to_ports()
                    starts.add((mapped[(RECEIVER, "monitor_" + ch)], mapped[(capture, "input_" + ch)]))
                    ends.add((mapped[(playback, "output_" + ch)], mapped[(self.mix.input_name("emp"), "playback_" + ch)]))
                self.pairs = starts | ends

            def verified(self):
                if not self.emitter or self.emitter.poll() is not None:
                    return False
                from media_deck_patch import links
                pairs = set(links(graph.snapshot()).values())
                return {p for p in pairs if p[0] in {a for a, _ in self.pairs}
                        or p[1] in {b for _, b in self.pairs}} == self.pairs

        def upstream_path():
            ident = witness.eventually_endpoint(app)
            ids = [x["id"] for x in graph.snapshot() if witness.props(x).get("object.serial") == ident.serial]
            assert len(ids) == 1
            return EmpSeat(graph, ident.serial, ids[0])

        def with_unexpected_loss(stage, upstream, output, lose):
            done = threading.Event()
            abort = threading.Event()
            failures = []
            def supervise():
                while not abort.wait(.015):
                    try:
                        good = upstream.ready() and output.ready() and stage.verified()
                    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError):
                        good = False
                    if not good:
                        try:
                            stage.close()
                            upstream.__exit__()
                        except BaseException as exc:
                            failures.append(exc)
                        finally:
                            done.set()
                        return
            worker = threading.Thread(target=supervise, daemon=True)
            worker.start()
            try:
                assert stage.verified()
                since = time.monotonic()
                lose()
                assert done.wait(.55), "unexpected endpoint loss left the DSP route unretired"
                assert not failures, failures
                assert time.monotonic() - since < .55
                assert not stage.verified() and upstream.handle.poll() is not None
                quiet(control)
                return time.monotonic() - since - .35
            finally:
                abort.set()
                worker.join(timeout=1)

        with SpeakerMix(session=PrivateMix()) as mix, SpeakerOutput(mix, speaker.serial) as output:
            stage = OwnedStage(mix)
            stack.callback(stage.close)
            quiet(selected)
            with upstream_path() as upstream:
                original = upstream.handle
                for mode in ("stereo", "mono"):
                    # Break before make; keep the same permitted app lease.
                    stage.close()
                    quiet(selected)
                    assert upstream.handle is original and upstream.ready()
                    stage.start(mode)
                    assert stage.verified()
                    data = sample()
                    levels = [[round(spectrum(data, c, f)) for f in (440, 660)] for c in (0, 1)]
                    if mode == "stereo":
                        assert levels[0][0] > 4500 and levels[1][1] > 4500, levels
                        assert levels[0][1] < 180 and levels[1][0] < 180, levels
                        reference = levels
                    else:
                        assert all(0.40 < levels[c][f] / reference[f][f] < 0.60
                                   for c in (0, 1) for f in (0, 1)), (reference, levels)
                        assert all(abs(l - r) < 8 for l, r in struct.iter_unpack("<hh", data)), levels
                    quiet(control)
                    mix.set_strip("emp", muted=True)
                    quiet(selected)
                    mix.set_strip("emp", muted=False)
                    print("RECEIVER_EMP_CHANNEL_MODE_PASS", mode, levels, flush=True)
                latency = with_unexpected_loss(stage, upstream, output,
                                               lambda: SpeakerMix._stop(source_process))
                quiet(selected)
                print("RECEIVER_EMP_SOURCE_LOSS_PASS", round(latency*1000), flush=True)

            # A replacement source gets no route until separately armed.
            source_process = play_app()
            quiet(selected)
            with upstream_path() as upstream:
                stage.start("mono")
                assert min(measure(selected)) > 3000
                dest_id = output.dest[0]
                latency = with_unexpected_loss(stage, upstream, output,
                                               lambda: witness.command("pw-cli", "destroy", str(dest_id)))
                print("RECEIVER_EMP_SPEAKER_LOSS_PASS", round(latency*1000), flush=True)


if __name__ == "__main__":
    main()
