#!/usr/bin/env python3
"""Emit numeric peaks for one immutable PipeWire node; never save audio."""
from array import array
import ctypes
import os
import re
import signal
import subprocess
import sys
import time

PW_CAT = "/usr/bin/pw-cat"
STRICT_TARGET = (
    '{ "node.name": "post-apollo-microphone-meter",'
    ' "node.dont-fallback": true, "node.dont-reconnect": true,'
    ' "node.dont-move": true, "stream.capture.sink": false }'
)

PLAYBACK_TARGET = (
    '{ "node.name": "post-apollo-playback-meter",'
    ' "node.dont-fallback": true, "node.dont-reconnect": true,'
    ' "node.dont-move": true, "node.passive": true,'
    ' "stream.capture.sink": false, "stream.monitor": true }'
)


SINK_TARGET = (
    '{ "node.name": "post-apollo-output-meter",'
    ' "node.dont-fallback": true, "node.dont-reconnect": true,'
    ' "node.dont-move": true, "node.passive": true,'
    ' "stream.capture.sink": true }'
)


def main(argv):
    playback = len(argv) == 2 and argv[0] == "--playback"
    sink = len(argv) == 2 and argv[0] == "--sink"
    if playback or sink:
        argv = argv[1:]
    if len(argv) != 1 or not re.fullmatch(r"[1-9][0-9]{0,19}", argv[0]):
        return 2
    if int(argv[0]) > (1 << 64) - 1 or not os.path.isfile(PW_CAT):
        return 2
    parent = os.getpid()
    libc = ctypes.CDLL(None, use_errno=True)

    def guard_parent():
        # The helper can be killed without running Python finally handlers.
        # A child that observes its parent gone aborts before opening audio.
        if libc.prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != parent:
            os._exit(126)

    def cancel(_signum, _frame):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, cancel)
    signal.signal(signal.SIGINT, cancel)
    command = [PW_CAT, "--record", "--target", argv[0], "--properties",
               SINK_TARGET if sink else PLAYBACK_TARGET if playback else STRICT_TARGET,
               "--raw", "--format", "s16", "--rate", "16000", "--channels", "2" if playback or sink else "1", "-"]
    try:
        with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, preexec_fn=guard_parent) as child:
            try:
                next_emit = time.monotonic()
                peak = 0
                extra = b""
                while chunk := os.read(child.stdout.fileno(), 4096):
                    chunk = extra + chunk
                    length = len(chunk) & ~1
                    extra = chunk[length:]
                    if not length:
                        continue
                    samples = array("h")
                    samples.frombytes(chunk[:length])
                    peak = max(peak, max(map(abs, samples)))
                    now = time.monotonic()
                    if now >= next_emit:
                        print(round(min(1, peak / 32768) * 1000), flush=True)
                        peak = 0
                        next_emit = now + 0.1
            finally:
                if child.poll() is None:
                    child.terminate()
                    try:
                        child.wait(timeout=0.15)
                    except subprocess.TimeoutExpired:
                        child.kill()
    except (OSError, subprocess.SubprocessError):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
