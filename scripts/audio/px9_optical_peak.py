#!/usr/bin/env python3
"""PX-9 only: numeric stereo peaks from the exact owned Optical Line Out.

No retained PCM, route changes, microphone, playback commands or fallback.
The caller owns exact disc playback admission; this process owns only its
passive, uniquely named observation of the pinned stereo export.
"""
from array import array
import ctypes
import json
import os
import re
import select
import signal
import subprocess
import sys
import time
from uuid import uuid4

from audio_io_owner import record_link, resolve_output
from media_deck_patch import graph as fixture_graph, props
from px6_speaker_session import UserGraph

PORT = "optical:line-out"
NAME = "post-apollo-hifi-optical-line-out"
PREFIX = "post-apollo-px9-meter-"
RATE = 16000


class StereoPeak:
    """Keep frame alignment across arbitrary pipe read boundaries."""
    def __init__(self):
        self.tail = b""
        self.left = self.right = 0
        self.frames = 0

    def feed(self, chunk):
        data = self.tail + chunk
        end = len(data) & ~3
        self.tail = data[end:]
        if end:
            self.frames += end // 4
            samples = array("h")
            samples.frombytes(data[:end])
            self.left = max(self.left, max(map(abs, samples[0::2])))
            self.right = max(self.right, max(map(abs, samples[1::2])))

    def take(self):
        result = tuple(round(min(1, p / 32768) * 1000) for p in (self.left, self.right))
        self.left = self.right = 0
        self.frames = 0
        return result


def exact_link(entries, output, capture, pid):
    nodes = [x for x in entries if x.get("type") == "PipeWire:Interface:Node"
             and props(x).get("node.name") == capture]
    if len(nodes)!=1:
        return False
    client_id=props(nodes[0]).get("client.id")
    clients=[x for x in entries if x.get("type")=="PipeWire:Interface:Client"
             and x.get("id")==client_id and props(x).get("pipewire.sec.pid")==pid
             and props(x).get("pipewire.sec.uid")==os.getuid()]
    return len(clients)==1 and record_link(entries, output, capture)


def monitor(epoch):
    if not re.fullmatch(r"[a-f0-9]{32}", epoch):
        return 2
    graph = fixture_graph if os.environ.get("PA_PATCHBAY_PRIVATE") == "1" else UserGraph().graph
    output = resolve_output(graph(), PORT, epoch)
    if output.name != NAME:
        raise ValueError("not the dedicated optical bus")
    parent = os.getpid()
    libc = ctypes.CDLL(None, use_errno=True)
    capture = PREFIX + uuid4().hex
    properties = json.dumps({"node.name": capture, "node.dont-fallback": True,
        "node.dont-reconnect": True, "node.dont-move": True, "node.passive": True,
        "stream.capture.sink": True, "stream.dont-remix": True})

    def guard_parent():
        if libc.prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != parent:
            os._exit(126)

    def cancel(_signum, _frame):
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, cancel)
    signal.signal(signal.SIGINT, cancel)
    command = ["/usr/bin/pw-cat", "--record", "--target", output.serial,
               "--properties", properties, "--raw", "--format", "s16",
               "--rate", str(RATE), "--channels", "2", "--channel-map", "FL,FR", "-"]
    with subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, preexec_fn=guard_parent) as child:
        try:
            deadline = time.monotonic() + 3
            # Drop all startup bytes before the exact owned monitor link
            # exists; no measured result can precede graph proof.
            meter = StereoPeak()
            while time.monotonic() < deadline:
                if child.poll() is not None:
                    return 1
                if select.select([child.stdout], [], [], 0.04)[0]:
                    chunk = os.read(child.stdout.fileno(), 4096)
                    if not chunk:
                        return 1
                    meter.feed(chunk)
                    meter.take()
                if exact_link(graph(), output, capture, child.pid):
                    break
            else:
                return 1
            # Preserve framing, but never emit a partial startup frame.
            skip = (-len(meter.tail)) % 4
            meter.tail = b""
            meter.take()
            stamp = time.monotonic()
            received = stamp
            while child.poll() is None:
                if select.select([child.stdout], [], [], .08)[0]:
                    chunk = os.read(child.stdout.fileno(), 4096)
                    if not chunk:
                        return 1
                    if skip:
                        count = min(skip, len(chunk))
                        skip -= count
                        chunk = chunk[count:]
                    meter.feed(chunk)
                    received = time.monotonic()
                now = time.monotonic()
                if now - received > .45:
                    return 1
                if now - stamp >= .16:
                    # No continued output or automatic retarget after owner,
                    # exact channel edges or actual child identity changes.
                    if not exact_link(graph(), output, capture, child.pid):
                        return 1
                    if time.monotonic() - received > .45:
                        return 1
                    # A numerical zero is measured only from actual complete
                    # PCM frames, never from an empty read interval.
                    if meter.frames:
                        print(*meter.take(), flush=True)
                    stamp = time.monotonic()
        finally:
            if child.poll() is None:
                child.terminate()
                try:
                    child.wait(timeout=.2)
                except subprocess.TimeoutExpired:
                    child.kill()
    return 1


def main():
    try:
        return monitor(sys.argv[1]) if len(sys.argv) == 2 else 2
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
