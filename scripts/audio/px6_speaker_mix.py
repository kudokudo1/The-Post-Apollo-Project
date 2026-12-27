"""Private native PX-6 speaker mix.

Each input is a distinct stereo PipeWire sink. One explicitly targeted
loopback per strip feeds the named speaker bus. Strip gain never writes the
default sink, the source player, or another strip. Normal desktop operation
requires a separate foreground session with an explicitly selected sink.
"""
from __future__ import annotations

from contextlib import ExitStack
import json
import math
import os
from pathlib import Path
import subprocess
import time
from uuid import uuid4

from media_deck_patch import Endpoint, assert_private_graph, command, graph, links, props

STRIPS = ("rec", "lib", "rad", "wx", "emp", "sys", "patch")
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
    """Own the six fixed strips and one assignable input, not the desktop's default speaker."""

    def __init__(self, *, session=None, insert_targets=()):
        if session is None:
            assert_private_graph()
        self.session = session
        self.prefix = session.prefix if session else PREFIX
        self.speaker_name = self.prefix + "speaker"
        self.insert_targets=tuple(insert_targets)
        if self.insert_targets and ("main" not in self.insert_targets or not set(self.insert_targets)<=set(STRIPS+("main",))
                or len(set(self.insert_targets))!=len(self.insert_targets)):
            raise ValueError("FX II requires declared tracks and MAIN")
        self.sum_name=self.prefix+"pre-main" if self.insert_targets else self.speaker_name
        self.sum=None;self.insert_rack=None;self.insert_rack_failed=False
        self.stack = ExitStack()
        self.capture = {}
        self.playback = {}
        self.processes = {}
        self.speaker = None
        self.epoch = uuid4().hex

    def input_name(self, strip):
        strip_sink(strip)  # validate the declared strip
        return self.prefix + strip

    def graph(self):
        return self.session.graph() if self.session else graph()

    def command(self, *args):
        return self.session.command(*args) if self.session else command(*args)

    def __enter__(self):
        try:
            if any(str(props(item).get("node.name", "")).startswith(self.prefix) for item in self.graph()):
                raise RuntimeError("PX-6 fixture nodes already exist")
            self.speaker = self._create_sink(self.speaker_name)
            self.sum=self._create_sink(self.sum_name) if self.insert_targets else self.speaker
            for strip in STRIPS:
                name = self.input_name(strip)
                self.capture[strip] = self._create_sink(name)
                if strip in self.insert_targets:continue
                process = subprocess.Popen([
                    "pw-loopback", "-n", name + "-send", "-m", "[ FL FR ]", "-l", "20",
                    "-C", str(self.capture[strip][1]), "-P", str(self.sum[1]),
                    "-i", "{ node.name=" + name + "-capture stream.capture.sink=true "
                    "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
                    "-o", "{ node.name=" + name + "-playback "
                    "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
                ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                self.stack.callback(self._stop, process)
                self.processes[strip] = process
            if self.insert_targets:
                from px6_insert_rack import NativeInsertRack
                self.insert_rack=self.stack.enter_context(NativeInsertRack(self,self.insert_targets))
                self.processes.update({target:self.insert_rack.process for target in self.insert_targets})
            deadline = time.monotonic() + 4
            while time.monotonic() < deadline:
                try:
                    entries = self.graph()
                    self.playback = {
                        strip: signature(node(entries, self.input_name(strip) + "-playback", "Stream/Output/Audio"))
                        for strip in STRIPS
                    }
                    if all(self._wired(entries, strip) for strip in STRIPS):
                        # New session starts neutral, as the historical raw
                        # main monitor did. No default/output hardware write.
                        self.command("wpctl", "set-volume", str(self.speaker[0]), "1.0")
                        self.command("wpctl", "set-mute", str(self.speaker[0]), "0")
                        if self.session is None:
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

    def mix_endpoint(self):
        """Return the exact post-fader bus, not the playback device."""
        snapshot = self.graph()
        if (self.speaker is None
                or signature(node(snapshot, self.speaker_name, "Audio/Sink")) != self.speaker
                or not self.native_main_ready(snapshot)
                or not all(self._wired(snapshot, key) for key in STRIPS)):
            raise RuntimeError("exact PX-6 mix output unavailable")
        return Endpoint(self.speaker_name, self.speaker[1], monitor=True, fanout=True,
                        upstream=tuple(ref[1] for ref in self.capture.values())+(self.sum[1],) if self.insert_rack else tuple(ref[1] for ref in self.capture.values()))

    def _publish(self, *, output=None):
        manifest = (self.session.directory / "mix.json" if self.session else
                    Path(os.environ["XDG_RUNTIME_DIR"]) / "px6-speaker-mix.json")
        tmp = manifest.with_name("." + manifest.name + "." + str(os.getpid()))
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as stream:
                port = self.mix_endpoint()
                master = node(self.graph(), self.speaker_name, "Audio/Sink")
                capability = ({"kind": "main-monitor-volume", "epoch": self.epoch,
                               "id": self.speaker[0], "serial": str(port.serial)}
                              if signature(master) == self.speaker
                              and props(master).get("monitor.channel-volumes") is True else None)
                json.dump({"version": 1, "prefix": self.prefix, "output": output,
                           "master": capability,
                           "audioOutputs": {"px6:main-mix-out": {
                               "epoch": self.epoch, "kind": "stereo-sink-monitor",
                               "name": port.name, "serial": str(port.serial), "id": self.speaker[0]}},
                           "inputs": {key: {"id": ref[0], "serial": str(ref[1])}
                                      for key, ref in self.capture.items()},
                           "strips": {key: {"id": ref[0], "serial": str(ref[1])}
                                      for key, ref in self.playback.items()}}, stream)
            # Publish complete content without replacing another session.
            os.link(tmp, manifest)
            self.stack.callback(manifest.unlink, missing_ok=True)
        finally:
            tmp.unlink(missing_ok=True)

    def _create_sink(self, name):
        label = "PX-6 " + name.removeprefix(self.prefix).upper()
        # Only the main sum's monitor follows its normalized master volume.
        # Strip input monitors remain raw, preserving the existing pre-fader CUE.
        monitor_volume = "monitor.channel-volumes=true " if name == self.speaker_name else ""
        self.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                f'node.name={name} node.description="{label}" media.class=Audio/Sink object.linger=true '
                + monitor_volume + "node.virtual=true priority.session=0 audio.position=[ FL FR ] }")
        created = signature(node(self.graph(), name, "Audio/Sink"))
        self.stack.callback(self._destroy, name, created)
        return created

    def _destroy(self, name, expected):
        try:
            still = node(self.graph(), name, "Audio/Sink")
        except RuntimeError:
            return
        if signature(still) == expected:
            self.command("pw-cli", "destroy", str(expected[0]))

    @staticmethod
    def _stop(process):
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=1)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=1)

    def native_main_ready(self,snapshot):
        return self.insert_rack is None or (not self.insert_rack_failed and self.insert_rack.ready_links(snapshot))

    def _wired(self, entries, strip):
        cap = signature(node(entries, self.input_name(strip), "Audio/Sink"))
        speaker = signature(node(entries, self.sum_name, "Audio/Sink"))
        recv = node(entries, self.input_name(strip) + "-capture", "Stream/Input/Audio")
        send = node(entries, self.input_name(strip) + "-playback", "Stream/Output/Audio")
        if (cap != self.capture[strip] or speaker != self.sum
                or signature(send) != self.playback[strip] or self.processes[strip].poll() is not None):
            return False
        if self.insert_rack is not None and strip in self.insert_targets:
            try:self.insert_rack.read_target(entries,strip)
            except (ValueError,RuntimeError,KeyError):return False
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
        if not self._wired(self.graph(), strip):
            raise RuntimeError("strip no longer reaches the exact speaker bus")
        # target.object is pinned by serial; retain the loopback process as
        # its owner and never target the source player's node or a default ID.
        ident = str(self.playback[strip][0])
        if gain is not None:
            self.command("wpctl", "set-volume", ident, str(gain))
        if muted is not None:
            self.command("wpctl", "set-mute", ident, str(int(muted)))

