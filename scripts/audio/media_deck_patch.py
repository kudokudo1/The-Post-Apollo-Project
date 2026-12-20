"""Socket-defined stereo patching pilot, deliberately restricted to an isolated graph.

The jack catalogue owns direction and channel identity. Wire ends have no
fixed assignment. The renderer can move a plug without calling this backend.
This pilot is not run from a production widget or a normal user session.
"""
from __future__ import annotations

import json
import os
from dataclasses import dataclass
from pathlib import Path
import stat
import subprocess
import time


CATALOGUE = Path(__file__).with_name("media_deck_patch_sockets.json")
CHANNELS = ("FL", "FR")
PREFIX = "pa-patch-fixture-"


@dataclass(frozen=True)
class Socket:
    id: str
    direction: str
    signal: str
    label: str
    qt_device_id: str = ""
    mixer_strip: str = ""


@dataclass(frozen=True)
class Endpoint:
    name: str
    serial: int
    monitor: bool = False
    fanout: bool = False
    upstream: tuple[int, ...] = ()


@dataclass(frozen=True)
class Cable:
    output: Socket
    input: Socket


def read_sockets() -> dict[str, Socket]:
    definition = json.loads(CATALOGUE.read_text())
    if definition["version"] != 1:
        raise ValueError("unsupported patch socket catalogue")
    result = {}
    for row in definition["ports"]:
        socket = Socket(**row)
        if socket.id in result:
            raise ValueError("duplicate patch socket")
        result[socket.id] = socket
    return result


def match(sockets: dict[str, Socket], a: str, b: str) -> Cable:
    first, second = sockets.get(a), sockets.get(b)
    if not first or not second:
        raise ValueError("unknown physical socket")
    if {first.direction, second.direction} != {"in", "out"}:
        raise ValueError("patch requires one OUT and one IN")
    if first.signal != second.signal or first.signal != "stereo":
        raise ValueError("incompatible socket signals")
    output, input_ = (first, second) if first.direction == "out" else (second, first)
    return Cable(output, input_)


def assert_private_graph() -> None:
    runtime = Path(os.environ.get("PIPEWIRE_RUNTIME_DIR", "/")).resolve()
    xdg = Path(os.environ.get("XDG_RUNTIME_DIR", "/")).resolve()
    if (os.environ.get("PA_PATCHBAY_PRIVATE") != "1" or runtime != xdg
            or not str(runtime).startswith("/var/tmp/pa-patchbay.")
            or os.environ.get("PIPEWIRE_REMOTE") != "pipewire-0"
            or Path("/dev/snd").exists() or Path("/run/user").exists()):
        raise RuntimeError("audio patch pilot requires its disposable graph")
    info = runtime.stat()
    if info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise RuntimeError("private runtime permissions required")
    socket = runtime / "pipewire-0"
    if not stat.S_ISSOCK(socket.lstat().st_mode):
        raise RuntimeError("private PipeWire socket not found")


def command(*args: str) -> str:
    assert_private_graph()
    return subprocess.run(args, timeout=3, check=True, text=True, capture_output=True).stdout


def props(item: dict) -> dict:
    return (item.get("info") or {}).get("props") or {}


def graph() -> list[dict]:
    entries = json.loads(command("pw-dump"))
    if not entries or any(props(x).get("device.api") in ("alsa", "bluez5") for x in entries):
        raise RuntimeError("hardware is not permitted in the pilot graph")
    return entries


def resolve_node(entries: list[dict], endpoint: Endpoint, socket: Socket) -> int:
    if not endpoint.name.startswith(PREFIX):
        raise ValueError("only fixture-owned endpoints may be patched")
    expected = ("Audio/Sink" if socket.direction == "in" or endpoint.monitor or socket.id == "hifi:deck-out"
                else "Stream/Output/Audio")
    exact = [x for x in entries if x["type"] == "PipeWire:Interface:Node"
             and props(x).get("node.name") == endpoint.name
             and props(x).get("object.serial") == endpoint.serial
             and props(x).get("media.class") == expected]
    if len(exact) != 1:
        raise ValueError("the exact owned source or receiver no longer exists")
    return exact[0]["id"]


def ports(entries: list[dict], node: int, direction: str, *, monitor=False) -> dict[str, int]:
    found = {}
    for item in entries:
        if item["type"] != "PipeWire:Interface:Port":
            continue
        p = props(item)
        chan = p.get("audio.channel")
        if p.get("node.id") == node and p.get("port.direction") == direction and chan in CHANNELS:
            if monitor and p.get("port.monitor") is not True:
                continue
            if chan in found:
                raise ValueError("ambiguous stereo port")
            found[chan] = item["id"]
    if set(found) != set(CHANNELS):
        raise ValueError("both independent stereo ports are required")
    return found


def links(entries: list[dict]) -> dict[int, tuple[int, int]]:
    return {x["id"]: (x["info"]["output-port-id"], x["info"]["input-port-id"])
            for x in entries if x["type"] == "PipeWire:Interface:Link" and x.get("info")}


class StereoPatchbay:
    def __init__(self, bindings: dict[str, Endpoint], *, sockets=None):
        assert_private_graph()
        self.sockets = dict(read_sockets() if sockets is None else sockets)
        self.bindings = dict(bindings)
        self.active: dict[str, tuple[Cable, dict[int, tuple[int, int]]]] = {}

    def attach(self, wire: str, a: str, b: str) -> Cable:
        cable = match(self.sockets, a, b)
        output = self.bindings.get(cable.output.id)
        if (not wire or wire in self.active or any(
                (cable.output.id == other.output.id and not (output and output.fanout))
                or cable.input.id == other.input.id
                for other, _ in self.active.values())):
            raise ValueError("unplug the existing wire first")
        input_ = self.bindings.get(cable.input.id)
        if not output or not input_:
            raise ValueError("socket is declared but has no live fixture binding")
        snapshot = graph()
        out_node = resolve_node(snapshot, output, cable.output)
        in_node = resolve_node(snapshot, input_, cable.input)
        if out_node == in_node or input_.serial in output.upstream:
            raise ValueError("a socket cannot feed its own bus")
        # Deck Out is a stable stereo bus, not the current MPD stream.
        # Repatching its monitor ports leaves the owned player and its queue alone.
        out_ports = ports(snapshot, out_node, "out", monitor=output.monitor or cable.output.id == "hifi:deck-out")
        in_ports = ports(snapshot, in_node, "in")
        pairs = {(out_ports[ch], in_ports[ch]) for ch in CHANNELS}
        before = links(snapshot)
        if any(y in in_ports.values() or (not output.fanout and x in out_ports.values())
               for x, y in before.values()):
            raise ValueError("an existing connection already owns these ports")
        downstream = {}
        for item in snapshot:
            if item["type"] == "PipeWire:Interface:Link":
                info = item.get("info") or {}
                downstream.setdefault(info.get("output-node-id"), set()).add(info.get("input-node-id"))
        pending, seen = [in_node], set()
        while pending:
            current = pending.pop()
            if current == out_node:
                raise ValueError("patch would create feedback")
            if current not in seen:
                seen.add(current)
                pending.extend(downstream.get(current, ()))
        try:
            for channel in CHANNELS:
                command("pw-link", str(out_ports[channel]), str(in_ports[channel]))
            owned = self._new_links(before, pairs)
            current = graph()
            if (len(owned) != 2 or set(owned.values()) != pairs
                    or resolve_node(current, output, cable.output) != out_node
                    or resolve_node(current, input_, cable.input) != in_node
                    or any(links(current).get(link) != pair for link, pair in owned.items())):
                raise RuntimeError("stereo patch did not verify")
        except (ValueError, RuntimeError, subprocess.SubprocessError):
            self._remove(self._new_links(before, pairs))
            raise
        self.active[wire] = cable, owned
        return cable

    def _new_links(self, before, pairs):
        for attempt in range(8):
            found = {i: pair for i, pair in links(graph()).items()
                     if i not in before and pair in pairs}
            if len(found) == len(pairs) or attempt == 7:
                return found
            time.sleep(0.025)
        raise AssertionError("unreachable")

    def _remove(self, owned) -> None:
        # An unrelated edge or a reused ID must never be torn down.
        for identifier, pair in owned.items():
            if links(graph()).get(identifier) == pair:
                command("pw-link", "-d", str(identifier))
        if any(links(graph()).get(i) == pair for i, pair in owned.items()):
            raise RuntimeError("patch did not fully unplug")

    def detach(self, wire: str) -> None:
        if wire in self.active:
            _, edges = self.active[wire]
            self._remove(edges)
            del self.active[wire]
