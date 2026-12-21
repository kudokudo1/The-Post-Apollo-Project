"""Opt-in managed Library Deck Out; objects belong to foreground PipeWire clients."""
from __future__ import annotations

from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import time
from uuid import uuid4


CATALOGUE = Path(__file__).resolve().parents[1] / "audio/media_deck_patch_sockets.json"
NODE = "PipeWire:Interface:Node"
CLIENT = "PipeWire:Interface:Client"
PORT = "PipeWire:Interface:Port"
LINK = "PipeWire:Interface:Link"
DECK_OUT = "post-apollo-hifi-deck-out"
STREAM = "mpd.post-apollo-hifi-owned"
CHANNELS = ("FL", "FR")
SOCKET = re.compile(r"receiver:in-[1-4]")


def props(item):
    return (item.get("info") or {}).get("props") or {}


def serial(item):
    return int(props(item)["object.serial"])


def exact(items, check, message):
    matches = [item for item in items if check(item)]
    if len(matches) != 1:
        raise ValueError(message)
    return matches[0]


def sink(items, name):
    item = exact(items, lambda row: row["type"] == NODE
                 and props(row).get("node.name") == name,
                 "Exact stereo socket is not provisioned or has changed")
    p = props(item)
    if (p.get("media.class") != "Audio/Sink"
            or p.get("factory.name") != "support.null-audio-sink"
            or p.get("device.id") is not None or p.get("device.api") is not None):
        raise ValueError("Receiver requires its provisioned virtual stereo input")
    return item


def audio_ports(items, node, direction):
    ports = [p for p in items if p["type"] == PORT and props(p).get("node.id") == node["id"]
             and props(p).get("port.direction") == direction]
    if len(ports) != 2 or {props(p).get("audio.channel") for p in ports} != set(CHANNELS):
        raise ValueError("Expected exactly FL and FR ports")
    return {props(p)["audio.channel"]: p for p in ports}


def connections(items):
    return {(l["info"]["output-port-id"], l["info"]["input-port-id"]): l
            for l in items if l["type"] == LINK and l.get("info")}


def process_client(items, node, pid):
    return any(c["type"] == CLIENT and c["id"] == props(node).get("client.id")
               and str(props(c).get("pipewire.sec.pid")) == str(pid) for c in items)


def stop(process):
    if process is None:
        return
    try:
        if process.stdin is not None:
            process.stdin.close()
    except (BrokenPipeError, OSError):
        pass
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=.4)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=.4)


class Graph:
    def __init__(self, env):
        self.env = env

    def snapshot(self):
        reply = subprocess.run(["/usr/bin/pw-dump"], env=self.env, timeout=.6,
                               capture_output=True, check=True)
        if len(reply.stdout) > 8 * 1024 * 1024:
            raise ValueError("PipeWire graph exceeds the Deck Out bound")
        return json.loads(reply.stdout)

    def cli(self, commands):
        process = subprocess.Popen(["/usr/bin/pw-cli"], env=self.env, stdin=subprocess.PIPE,
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
        try:
            process.stdin.write("\n".join(commands) + "\n")
            process.stdin.flush()
        except BaseException:
            stop(process)
            raise
        return process


@contextmanager
def deck_bus(graph, *, bus_name=DECK_OUT):
    """A separate, non-lingering lossless stereo sink; never set a default."""
    if bus_name not in (DECK_OUT, "post-apollo-hifi-radio-deck-out", "post-apollo-hifi-weather-wx", "post-apollo-hifi-optical-line-out", "post-apollo-hifi-library-speaker-source"):
        raise ValueError("Unknown managed Deck Out bus")
    if any(props(item).get("node.name") == bus_name for item in graph.snapshot()):
        raise ValueError("Deck Out bus name is already in use")
    cli = graph.cli([
        "create-node adapter { factory.name=support.null-audio-sink "
        f"node.name={bus_name} node.description=Hi-Fi-Deck-Out media.class=Audio/Sink "
        "audio.position=[FL,FR] object.linger=false priority.session=0 node.virtual=true }"
    ])
    try:
        until = time.monotonic() + 2
        while time.monotonic() < until and cli.poll() is None:
            items = graph.snapshot()
            try:
                bus = sink(items, bus_name)
            except ValueError:
                bus = None
            if bus is not None and process_client(items, bus, cli.pid):
                yield bus, cli
                return
            time.sleep(.04)
        raise ValueError("Dedicated Deck Out bus could not be verified")
    finally:
        stop(cli)


@contextmanager
def publish_owned_audio_output(path, port, node, *, selected_speaker=None):
    """Export an exact virtual sink while its already-held owner lock is live."""
    epoch = uuid4().hex
    temporary = path.with_name("." + path.name + "." + epoch)
    fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as out:
            json.dump({"version": 1, "audioOutputs": {port: {
                "epoch": epoch, "kind": "stereo-sink-monitor", "name": props(node)["node.name"],
                "serial": str(serial(node)), "id": node["id"],
                **({"localSpeakerSerial": str(selected_speaker)} if selected_speaker is not None else {})}}}, out)
        os.link(temporary, path)
        try:
            yield epoch
        finally:
            path.unlink()
    finally:
        temporary.unlink(missing_ok=True)


class LibraryDeckOut:
    bus_name = DECK_OUT
    stream_name = STREAM

    def __init__(self, graph, bus, bus_owner, mpd, *, speaker_bridge=None):
        self.graph, self.bus, self.bus_owner, self.mpd = graph, bus, bus_owner, mpd
        self.speaker_bridge = speaker_bridge
        self.speaker_pin = self.source_pin = None
        raw = json.loads(CATALOGUE.read_text())
        if raw.get("version") != 1:
            raise ValueError("Unrecognized socket catalogue")
        self.names = {p["id"]: p["qt_device_id"] for p in raw["ports"]
                      if SOCKET.fullmatch(p["id"]) and p["direction"] == "in"
                      and p["signal"] == "stereo"}
        self.lease = self.target = self.link_owner = None
        self.deadline = self.next_check = 0
        self.state = "unpatched"

    def unpatch(self, reason="unpatched"):
        stop(self.link_owner)
        self.lease = self.target = self.link_owner = None
        self.deadline = self.next_check = 0
        self.speaker_pin = self.source_pin = None
        self.state = reason

    def status(self):
        return {"state": self.state, "socket": self.target[0] if self.target else ""}

    def target_sink(self, items, socket_id):
        return sink(items, self.names[socket_id])

    def attach(self, socket_id, ticket):
        if (not isinstance(socket_id, str) or socket_id not in self.names
                or not isinstance(ticket, str) or not re.fullmatch(r"[0-9a-f]{32}", ticket)):
            raise ValueError("Select one declared Receiver stereo socket")
        if self.lease is not None:
            raise ValueError("Unplug the previous Deck Out connection first")
        items = self.graph.snapshot()
        target = self.target_sink(items, socket_id)
        ports = audio_ports(items, target, "in")
        if any(edge[1] in {p["id"] for p in ports.values()} for edge in connections(items)):
            raise ValueError("Receiver stereo input is already occupied")
        if self.speaker_bridge is not None:
            self.speaker_pin, _, _, _ = self.speaker_bridge.plan(items, target)
        self.target = (socket_id, serial(target))
        self.lease = ticket
        self.deadline = time.monotonic() + 2.5
        self.state = "waiting"
        self.tick(force=True)
        if not self.lease:
            raise ValueError("Deck Out source or Receiver input failed exact verification")

    def renew(self, ticket):
        if ticket != self.lease or self.lease is None:
            raise ValueError("Deck Out connection is no longer armed")
        if time.monotonic() >= self.deadline:
            self.unpatch("expired")
            raise ValueError("Deck Out connection expired")
        self.deadline = time.monotonic() + 2.5
        return self.status()

    def release(self, ticket):
        if self.lease is not None and ticket == self.lease:
            self.unpatch()
        return self.status()

    def plan(self, items):
        bus = sink(items, self.bus_name)
        target = self.target_sink(items, self.target[0])
        if (serial(bus) != serial(self.bus) or not process_client(items, bus, self.bus_owner.pid)
                or self.bus_owner.poll() is not None or self.mpd.poll() is not None
                or serial(target) != self.target[1]):
            raise ValueError("Deck Out or Receiver identity changed")
        candidates = [n for n in items if n["type"] == NODE
                      and props(n).get("node.name") == self.stream_name
                      and props(n).get("media.class") == "Stream/Output/Audio"
                      and process_client(items, n, self.mpd.pid)]
        if not candidates:
            return None
        if len(candidates) != 1:
            raise ValueError("Ambiguous dedicated playback source")
        stream = candidates[0]
        outgoing = audio_ports(items, stream, "out")
        original = audio_ports(items, bus, "in")
        receiving = audio_ports(items, target, "in")
        edges = connections(items)
        commands = [(stream["id"], outgoing[c]["id"], target["id"], receiving[c]["id"])
                    for c in CHANNELS]
        new_pairs = {(outgoing[c]["id"], receiving[c]["id"]) for c in CHANNELS}
        bridge_out, bridge_in = set(), set()
        if self.speaker_bridge is not None:
            source_pin = (stream["id"], serial(stream), tuple((outgoing[c]["id"], serial(outgoing[c]))
                         for c in CHANNELS), tuple((receiving[c]["id"], serial(receiving[c])) for c in CHANNELS))
            if self.source_pin is None:
                self.source_pin = source_pin
            elif self.source_pin != source_pin:
                raise ValueError("The exact Deck Out playback stream or ports changed")
            pin, bridge_commands, bridge_out, bridge_in = self.speaker_bridge.plan(items, target)
            if pin != self.speaker_pin:
                raise ValueError("Receiver or explicit LIB speaker path changed")
            commands.extend(bridge_commands)
            new_pairs.update((out, inp) for _, out, _, inp in bridge_commands)
        ids = {p["id"] for p in outgoing.values()}
        bus_pairs = {(outgoing[c]["id"], original[c]["id"]) for c in CHANNELS}
        if self.speaker_bridge is not None:
            input_ids = bridge_in | {p["id"] for p in receiving.values()}
            touched = [(row["info"]["output-port-id"], row["info"]["input-port-id"])
                       for row in items if row["type"] == LINK and row.get("info")
                       and (row["info"]["output-port-id"] in ids | bridge_out
                            or row["info"]["input-port-id"] in input_ids)]
            if len(touched) != len(set(touched)):
                raise ValueError("Duplicate links cannot be owned safely")
        own = {(a, b) for (a, b), edge in edges.items()
               if props(edge).get("post-apollo.deck-out.link") == getattr(self, "token", None)
               and props(edge).get("post-apollo.deck-out.link") is not None}
        if any(a in ids and (a, b) not in bus_pairs | own for a, b in edges):
            raise ValueError("The dedicated source has another audio destination")
        if any(b in {p["id"] for p in receiving.values()} and (a, b) not in own for a, b in edges):
            raise ValueError("Receiver stereo input is occupied")
        if any((a in bridge_out or b in bridge_in) and (a, b) not in own
               for a, b in edges):
            raise ValueError("Receiver monitor or PX-6 LIB input is occupied")
        if not bus_pairs <= edges.keys():
            return None  # MPD's strict output is not yet linked
        return commands, new_pairs, own

    def tick(self, force=False):
        if not self.lease:
            return
        now = time.monotonic()
        if now >= self.deadline:
            self.unpatch("expired")
            return
        if not force and now < self.next_check:
            return
        self.next_check = now + .35
        try:
            result = self.plan(self.graph.snapshot())
            if result is None:
                if self.speaker_bridge is not None and self.state == "linked":
                    self.unpatch("lost")
                    return
                stop(self.link_owner)
                self.link_owner = None
                self.state = "waiting"
                return
            commands, pairs, own = result
            if self.link_owner:
                if self.link_owner.poll() is not None or pairs != own:
                    raise ValueError("A live stereo link disappeared")
                return
            self.token = secrets.token_hex(16)
            self.link_owner = self.graph.cli([
                "create-link " + " ".join(map(str, command)) + " "
                "{ object.linger=false post-apollo.deck-out.link=" + self.token + " }"
                for command in commands
            ])
            limit = time.monotonic() + .7
            while time.monotonic() < limit and self.link_owner.poll() is None:
                verified = self.plan(self.graph.snapshot())
                if verified and verified[-2] == verified[-1] == pairs:
                    self.state = "linked"
                    return
                time.sleep(.03)
            raise ValueError("Exact stereo cable did not verify")
        except (OSError, RuntimeError, ValueError, KeyError, subprocess.SubprocessError):
            self.unpatch("lost")
