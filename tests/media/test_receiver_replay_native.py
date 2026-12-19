"""Record a genuine PX-7 Qt playback stream from two Receiver monitor ports."""
from array import array
from contextlib import ExitStack
import math
import os
from pathlib import Path
import subprocess
import sys
import time
import wave

SOURCE = ("post_apollo_receiver_in_1", "post_apollo_receiver_in_2", "pa_replay_probe_default")
RATE = 48000


def create_take(path):
    block = array("h")
    for i in range(RATE):
        block.extend((round(8000 * math.sin(2 * math.pi * 440 * i / RATE)),
                      round(7000 * math.sin(2 * math.pi * 660 * i / RATE))))
    with wave.open(str(path), "wb") as output:
        output.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
        for _ in range(20):
            output.writeframes(block.tobytes())


def signal_levels(raw):
    samples = array("h", raw)
    response = []
    for n, freq in enumerate((440, 660)):
        wave_ = samples[n::2]
        w = 2 * math.pi * freq / RATE
        u = sum(a * math.cos(w * i) for i, a in enumerate(wave_))
        v = sum(a * math.sin(w * i) for i, a in enumerate(wave_))
        response.append(round(2 * math.hypot(u, v) / len(wave_)))
    return response


def wait(predicate, seconds=8, fail="wait failed"):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if predicate():
            return
        time.sleep(.04)
    raise AssertionError(fail)


def main():
    run = Path(os.environ["XDG_RUNTIME_DIR"]).resolve()
    assert str(run).startswith("/var/tmp/pa-replay.") and not Path("/dev/snd").exists()
    take = run / "Synthetic saved take.wav"
    create_take(take)
    os.environ["PA_REPLAY_FIXTURE_WAV"] = take.as_uri()
    fixture = Path(sys.argv[1])
    out = run / "qs.log"
    files = {name: run / (name + ".raw") for name in SOURCE}
    with ExitStack() as stack:
        def proc(args, sink):
            p = subprocess.Popen(args, stdout=stack.enter_context(sink.open("wb")),
                                 stderr=subprocess.STDOUT)
            def terminate():
                if p.poll() is None:
                    p.terminate()
                    try:
                        p.wait(timeout=1)
                    except subprocess.TimeoutExpired:
                        p.kill()
                        p.wait(timeout=1)
            stack.callback(terminate)
            return p
        for name in SOURCE:
            proc(["parec", "--device=" + name + ".monitor", "--raw", "--rate=48000",
                  "--channels=2", "--format=s16le", "--latency-msec=45"], files[name])
        qs = proc(["qs", "--no-color", "-p", str(fixture)], out)
        for marker, wanted in (("RECEIVER_WAV_FIRST", SOURCE[0]),
                               ("RECEIVER_WAV_SECOND", SOURCE[1]),
                               ("RECEIVER_WAV_UNPLUGGED", None)):
            wait(lambda: marker in out.read_text() or qs.poll() is not None,
                 fail="no player witness " + marker)
            assert marker in out.read_text(), out.read_text()
            time.sleep(.30)
            offsets = {k: p.stat().st_size for k, p in files.items()}
            wait(lambda: all(p.stat().st_size - offsets[k] >= 14400 for k, p in files.items()),
                 seconds=1.05, fail="no monitor data")
            data = {}
            for k, p in files.items():
                with p.open("rb") as stream:
                    stream.seek(offsets[k] // 4 * 4)
                    data[k] = signal_levels(stream.read(14400))
            assert all((min(level)>4000 if key == wanted else max(level)<170)
                       for key, level in data.items()), (marker, data, out.read_text())
            print("ACTUAL_PX7_REPLAY", marker, data, flush=True)
        assert qs.wait(timeout=4) == 0, out.read_text()
        assert "RECEIVER_WAV_PASS" in out.read_text(), out.read_text()
        assert subprocess.check_output(["pactl", "get-default-sink"], text=True).strip() == SOURCE[2]
        print("ACTUAL_PX7_REPLAY_RECEIVER_PASS", flush=True)


if __name__ == "__main__":
    main()
