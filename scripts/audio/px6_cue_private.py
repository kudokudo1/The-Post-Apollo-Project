"""Shared exact stereo CUE taps for the PX-6 session and disposable witness."""
from __future__ import annotations

from contextlib import ExitStack
import math
import os
import secrets
import subprocess
import time

from hifi_deck_out import CHANNELS, LINK, PORT, process_client, serial, sink, stop
from media_deck_patch import assert_private_graph, ports
from px6_speaker_mix import PREFIX, node, signature
from px6_speaker_session import LIVE_PREFIX, exact_sink


TRACKS = {"recorder": "rec", "library": "lib", "radio": "rad",
          "weather": "wx", "empress": "emp", "system": "sys"}


class CueTap:
    """Tap the authenticated MAIN mix or explicitly selected pre-fader strips."""

    def __init__(self, graph, mix, main, *, output_serial, source, tracks=(), level=1):
        if not mix.session or main.mix is not mix:
            raise ValueError("CUE requires the same owned mixer session")
        if any(graph.env.get(k) != os.environ.get(k) for k in
               ("PIPEWIRE_RUNTIME_DIR", "XDG_RUNTIME_DIR", "PIPEWIRE_REMOTE")):
            raise ValueError("CUE must use the same graph as the mixer")
        if type(output_serial) is not int or output_serial < 1 or output_serial == main.serial:
            raise ValueError("Select a separate exact CUE output, not MAIN")
        if not ((source == "main" and not tracks)
                or (source == "tracks" and tracks and len(set(tracks)) == len(tracks)
                    and set(tracks) <= TRACKS.keys())):
            raise ValueError("Choose MAIN or one or more exact PX-6 strips")
        self.graph, self.mix, self.main = graph, mix, main
        self.output_serial, self.sources = output_serial, tuple(TRACKS[track] for track in tracks) if tracks else ("main",)
        self.level = self.normalized(level)
        self.token = secrets.token_hex(16)
        self.stack = ExitStack()
        self.loops = {}
        self.handle = self.pins = None

    @staticmethod
    def normalized(level):
        if type(level) not in (int, float) or not math.isfinite(level) or not 0 <= level <= 1:
            raise ValueError("CUE level must be normalized")
        return level

    def loop_names(self, source):
        name = self.mix.prefix + "cue-" + self.token + "-" + source
        return name + "-capture", name + "-playback"

    def inspect(self):
        snapshot = self.graph.snapshot()
        if not self.main.ready():
            raise ValueError("MAIN session or exact current MAIN output is no longer present")
        dest = exact_sink(snapshot, self.output_serial, fixture=self.mix.session.fixture)
        if signature(dest) == self.main.dest:
            raise ValueError("CUE cannot use MAIN output")
        targets = ports(snapshot, dest["id"], "in")
        commands, owned_inputs, owned_outputs = [], set(), set()
        pin_nodes = [signature(dest), self.main.dest]
        pin_ports = set(targets.values())
        live = {}
        for source in self.sources:
            proc = self.loops[source]
            if proc.poll() is not None:
                raise ValueError("CUE tap process stopped")
            if source == "main":
                tap = sink(snapshot, self.mix.speaker_name)
                expected = self.mix.speaker
            else:
                tap = sink(snapshot, self.mix.input_name(source))
                expected = self.mix.capture[source]
                if not self.mix._wired(snapshot, source):
                    raise ValueError("A selected CUE strip disappeared")
            if signature(tap) != expected or tap["id"] == dest["id"]:
                raise ValueError("Exact CUE source changed")
            cap_name, send_name = self.loop_names(source)
            cap = node(snapshot, cap_name, "Stream/Input/Audio")
            send = node(snapshot, send_name, "Stream/Output/Audio")
            if not all(process_client(snapshot, entry, proc.pid) for entry in (cap, send)):
                raise ValueError("CUE nodes are not the private tap's own")
            select = ports(snapshot, tap["id"], "out", monitor=True)
            capture = ports(snapshot, cap["id"], "in")
            outgoing = ports(snapshot, send["id"], "out")
            owned_inputs.update(capture.values())
            owned_outputs.update(outgoing.values())
            pin_ports.update((*select.values(), *capture.values(), *outgoing.values()))
            pin_nodes.extend(signature(entry) for entry in (tap, cap, send))
            live[source] = send["id"]
            for c in CHANNELS:
                commands += [(tap["id"], select[c], cap["id"], capture[c]),
                             (send["id"], outgoing[c], dest["id"], targets[c])]
        desired = {(a, b) for _, a, _, b in commands}
        touched = {}
        for edge in snapshot:
            if edge["type"] != LINK or not edge.get("info"):
                continue
            pair = (edge["info"]["output-port-id"], edge["info"]["input-port-id"])
            if pair[0] in owned_outputs or pair[1] in owned_inputs:
                if pair in touched:
                    raise ValueError("Duplicate CUE link")
                touched[pair] = edge
        identities = tuple(sorted((p["id"], serial(p)) for p in snapshot
                                  if p["type"] == PORT and p["id"] in pin_ports))
        if len(identities) != len(pin_ports):
            raise ValueError("An exact CUE port disappeared")
        return (tuple(pin_nodes), identities), commands, desired, touched, live

    def __enter__(self):
        try:
            # Register detached streams, with no policy-managed targets and no fallback.
            for source in self.sources:
                cap, send = self.loop_names(source)
                common = "node.autoconnect=false node.dont-reconnect=true node.dont-fallback=true"
                process = subprocess.Popen([
                    "pw-loopback", "-n", send, "-m", "[ FL FR ]", "-l", "20",
                    "-i", "{ node.name=" + cap + " " + common + " }",
                    "-o", "{ node.name=" + send + " " + common + " }",
                ], env=self.graph.env, stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                self.loops[source] = process
                self.stack.callback(stop, process)
            until = time.monotonic() + 2
            while time.monotonic() < until:
                try:
                    self.pins, commands, _, existing, live = self.inspect()
                    break
                except (RuntimeError, ValueError) as exc:
                    if isinstance(exc, ValueError) and str(exc) != 'both independent stereo ports are required':
                        raise
                    time.sleep(.035)
            else:
                raise ValueError("Private CUE stereo taps did not appear")
            if existing:
                raise ValueError("A private CUE tap already connected; not safe to claim")
            for id in live.values():
                self.mix.command("wpctl", "set-volume", str(id), str(self.level))
            self.handle = self.graph.cli([
                "create-link " + " ".join(map(str, entry))
                + " { object.linger=false post-apollo.deck-out.link=" + self.token + " }"
                for entry in commands])
            self.stack.callback(stop, self.handle)
            until = time.monotonic() + .75
            while time.monotonic() < until and self.handle.poll() is None:
                if self._verified():
                    return self
                time.sleep(.03)
            raise ValueError("Exact owned CUE stereo pairs did not verify")
        except BaseException:
            self.__exit__()
            raise

    def _verified(self):
        if not self.handle or self.handle.poll() is not None:
            return None
        pins, _, desired, touched, live = self.inspect()
        from hifi_deck_out import props
        if (pins == self.pins and desired == touched.keys()
                and all(props(link).get("post-apollo.deck-out.link") == self.token for link in touched.values())):
            return live
        return None

    def ready(self):
        """Poll from the foreground fixture loop. Loss always retires CUE."""
        try:
            if self._verified() is not None:
                return True
        except (ValueError, RuntimeError, OSError, subprocess.SubprocessError):
            pass
        self.__exit__()
        return False

    def set_level(self, level):
        level = self.normalized(level)
        try:
            live = self._verified()
            if live is None:
                raise ValueError("CUE path is no longer connected")
            for id in live.values():
                self.mix.command("wpctl", "set-volume", str(id), str(level))
            self.level = level
        except BaseException:
            self.__exit__()
            raise

    def __exit__(self, *_):
        self.stack.close()
        self.handle = self.pins = None


class PrivateCue(CueTap):
    def __init__(self, graph, mix, main, **kwargs):
        assert_private_graph()
        if not mix.session or not mix.session.fixture or mix.prefix != PREFIX:
            raise ValueError("CUE requires the private PX-6 mix")
        super().__init__(graph, mix, main, **kwargs)


class OwnedCue(CueTap):
    def __init__(self, graph, mix, main, **kwargs):
        if not mix.session or mix.session.fixture or mix.prefix != LIVE_PREFIX:
            raise ValueError("CUE requires the foreground PX-6 session")
        super().__init__(graph, mix, main, **kwargs)
