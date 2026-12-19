"""Measure a genuine saved-take Qt player through the exact REC and speaker endpoints."""
from contextlib import ExitStack
import os
from pathlib import Path
import subprocess
import sys
import time

from test_receiver_replay_native import create_take, signal_levels, wait
from test_socket_defined_audio_patch import eventually_endpoint
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
from media_deck_patch import assert_private_graph, command, graph
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput


def main():
    assert_private_graph()
    run = Path(os.environ["XDG_RUNTIME_DIR"]).resolve()

    class FixtureSession:
        fixture = True
        prefix = PREFIX
        directory = run
        graph = staticmethod(graph)
        command = staticmethod(command)

    take = run / "Synthetic saved take.wav"
    create_take(take)
    os.environ["PA_REPLAY_FIXTURE_WAV"] = take.as_uri()
    dest = eventually_endpoint("pa_replay_probe_speaker")
    default = subprocess.check_output(["pactl", "get-default-sink"], text=True).strip()
    assert default == "pa_replay_probe_default"
    files = {name: run / (name + ".raw") for name in (dest.name, default)}
    output = run / "qs.log"
    with ExitStack() as stack, SpeakerMix(session=FixtureSession()) as mix, SpeakerOutput(mix, dest.serial):
        mix._publish(output=str(dest.serial))
        os.link(run / "mix.json", run / "px6-speaker-mix.json")
        def proc(args, sink):
            p = subprocess.Popen(args, stdout=stack.enter_context(sink.open("wb")), stderr=subprocess.STDOUT)
            stack.callback(SpeakerMix._stop, p)
            return p
        for name in files:
            proc(["parec", "--device=" + name + ".monitor", "--raw", "--rate=48000",
                  "--channels=2", "--format=s16le", "--latency-msec=45"], files[name])
        qs = proc(["qs", "--no-color", "-p", sys.argv[1]], output)
        for marker, wanted in (("PX7_REC_SPEAKER_PLAYING", dest.name), ("PX7_REC_SPEAKER_UNPLUGGED", None)):
            wait(lambda: marker in output.read_text() or qs.poll() is not None, fail="missing " + marker)
            assert marker in output.read_text(), output.read_text()
            time.sleep(.30)
            offsets = {k: p.stat().st_size for k, p in files.items()}
            wait(lambda: all(p.stat().st_size - offsets[k] >= 15000 for k, p in files.items()))
            levels = {}
            for k, p in files.items():
                with p.open("rb") as stream:
                    stream.seek(offsets[k] // 4 * 4)
                    levels[k] = signal_levels(stream.read(14400))
            assert all((min(v) > 4000 if k == wanted else max(v) < 170) for k, v in levels.items()), levels
            print(marker, levels, flush=True)
        assert qs.wait(timeout=4) == 0, output.read_text()
        assert "PX7_REC_SPEAKER_PASS" in output.read_text(), output.read_text()
        assert subprocess.check_output(["pactl", "get-default-sink"], text=True).strip() == default


if __name__ == "__main__":
    main()
