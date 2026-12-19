"""Private native PX-6 speaker mix.

Each input is a distinct stereo PipeWire sink. One explicitly targeted
loopback per strip feeds the named speaker bus. Strip gain never writes the
default sink, the source player, or another strip. The pilot does not install
a graph or move any playback stream in a normal desktop session.
"""
from __future__ import annotations

from contextlib import ExitStack
import json
import math
import os
from pathlib import Path
import subprocess
import time

from media_deck_patch import assert_private_graph, command, graph, links, props

STRIPS = ("rec", "lib", "rad", "wx", "emp", "sys")
PREFIX = "pa-patch-fixture-px6-"
SPEAKER = PREFIX + "speaker"


def strip_sink(strip: str) -> str:
    if strip not in STRIPS:
        raise ValueError("unknown PX-6 strip")
    return PREFIX + strip


def node(entries, name, media_class):
    matches = [item for item in entries if item["type"] == "PipeWire:Interface:Node"
               and props(item).get("node.name") == name
               and props(item).get("media.class") == media_class]
    if len(matches) != 1:
        raise RuntimeError(f"exact PX-6 node unavailable: {name}")
    return matches[0]


def signature(item):
    return item["id"], props(item)["object.serial"]


class SpeakerMix:
    """Own a disposable six-input bus, not the desktop's default speaker."""

    def __init__(self):
        assert_private_graph()
        self.stack = ExitStack()
        self.capture = {}
        self.playback = {}
        self.processes = {}
        self.speaker = None

    def __enter__(self):
        try:
            if any(str(props(item).get("node.name", "")).startswith(PREFIX) for item in graph()):
                raise RuntimeError("PX-6 fixture nodes already exist")
            self.speaker = self._create_sink(SPEAKER)
            for strip in STRIPS:
                name = strip_sink(strip)
                self.capture[strip] = self._create_sink(name)
                process = subprocess.Popen([
                    "pw-loopback", "-n", name + "-send", "-m", "[ FL FR ]", "-l", "20",
                    "-C", str(self.capture[strip][1]), "-P", str(self.speaker[1]),
                    "-i", "{ node.name=" + name + "-capture stream.capture.sink=true "
                    "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
                    "-o", "{ node.name=" + name + "-playback "
                    "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
                ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                self.stack.callback(self._stop, process)
                self.processes[strip] = process
            deadline = time.monotonic() + 4
            while time.monotonic() < deadline:
                try:
                    entries = graph()
                    self.playback = {
                        strip: signature(node(entries, strip_sink(strip) + "-playback", "Stream/Output/Audio"))
                        for strip in STRIPS
                    }
                    if all(self._wired(entries, strip) for strip in STRIPS):
                        self._publish()
                        return self
                except RuntimeError:
                    pass
                time.sleep(.075)
            raise RuntimeError("PX-6 stereo loopbacks did not reach their exact destinations")
        except BaseException:
            self.stack.close()
            raise

    def __exit__(self, *_):
        self.stack.close()

    def _publish(self):
        manifest = Path(os.environ["XDG_RUNTIME_DIR"]) / "px6-speaker-mix.json"
        fd = os.open(manifest, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        self.stack.callback(manifest.unlink, missing_ok=True)
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump({"version": 1, "strips": {key: {"id": ref[0], "serial": str(ref[1])}
                                                for key, ref in self.playback.items()}}, stream)

    def _create_sink(self, name):
        command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true "
                "node.virtual=true priority.session=0 audio.position=[ FL FR ] }")
        created = signature(node(graph(), name, "Audio/Sink"))
        self.stack.callback(self._destroy, name, created)
        return created

    @staticmethod
    def _destroy(name, expected):
        try:
            still = node(graph(), name, "Audio/Sink")
        except RuntimeError:
            return
        if signature(still) == expected:
            command("pw-cli", "destroy", str(expected[0]))

    @staticmethod
    def _stop(process):
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=1)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=1)

    def _wired(self, entries, strip):
        cap = signature(node(entries, strip_sink(strip), "Audio/Sink"))
        speaker = signature(node(entries, SPEAKER, "Audio/Sink"))
        recv = node(entries, strip_sink(strip) + "-capture", "Stream/Input/Audio")
        send = node(entries, strip_sink(strip) + "-playback", "Stream/Output/Audio")
        if (cap != self.capture[strip] or speaker != self.speaker
                or signature(send) != self.playback[strip] or self.processes[strip].poll() is not None):
            return False
        def port_pairs(source, target):
            by_id = {item["id"]: props(item) for item in entries
                     if item["type"] == "PipeWire:Interface:Port"}
            attached = [(by_id.get(a, {}), by_id.get(b, {})) for a, b in links(entries).values()]
            return {(a.get("audio.channel"), b.get("audio.channel")) for a, b in attached
                    if a.get("node.id") == source and b.get("node.id") == target}
        stereo = {("FL", "FL"), ("FR", "FR")}
        return port_pairs(cap[0], recv["id"]) == stereo and port_pairs(send["id"], speaker[0]) == stereo

    def set_strip(self, strip: str, *, gain: float | None = None, muted: bool | None = None):
        strip_sink(strip)
        if gain is not None and (type(gain) not in (int, float) or not math.isfinite(gain) or not 0 <= gain <= 1):
            raise ValueError("gain must be normalized")
        if muted is not None and type(muted) is not bool:
            raise ValueError("mute must be a boolean")
        if not self._wired(graph(), strip):
            raise RuntimeError("strip no longer reaches the exact speaker bus")
        # target.object is pinned by serial; retain the loopback process as
        # its owner and never target the source player's node or a default ID.
        ident = str(self.playback[strip][0])
        if gain is not None:
            command("wpctl", "set-volume", ident, str(gain))
        if muted is not None:
            command("wpctl", "set-mute", ident, str(int(muted)))

