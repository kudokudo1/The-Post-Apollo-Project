"""Plan explicit PX-6 stereo input assignments from one PipeWire snapshot.

This module never opens audio, chooses a desktop source, or mutates the graph.
Keep the user's selection in the current graph session and revalidate against
a fresh snapshot before installing links. Numeric node/port IDs can be reused;
they are only the result of resolving the selected object serials.
"""
from __future__ import annotations

from dataclasses import dataclass
import re
from typing import Iterable, Mapping, Any

STRIPS = ("rec", "lib", "rad", "wx", "emp", "sys")
NODE = "PipeWire:Interface:Node"
PORT = "PipeWire:Interface:Port"
CLIENT = "PipeWire:Interface:Client"
MAX_SERIAL = (1 << 64) - 1
MIXER_PREFIXES = ("pa-patch-fixture-px6-", "post-apollo-px6-", "px6-mix-")
LOOPBACK = re.compile(r"(?:^|[./_ -])(?:pw[-_])?loopback(?:$|[./_ -])", re.I)
LOOPBACK_PROPERTIES = (
    "node.name", "node.description", "node.group", "application.name",
    "application.process.binary", "application.id", "factory.name",
    "module.name", "media.name", "media.class", "pulse.module.name",
)


@dataclass(frozen=True, slots=True)
class SourceAssignment:
    strip: str
    serial: int
    node_id: int
    node_name: str
    ports: tuple[int, int]  # Ordered FL, FR. No channel guessing.


def _serial(value: object) -> int | None:
    if type(value) is int and 0 < value <= MAX_SERIAL:
        return value
    if (isinstance(value, str) and re.fullmatch(r"[1-9][0-9]{0,19}", value)
            and int(value) <= MAX_SERIAL):
        return int(value)
    return None


def _id(value: object) -> bool:
    return type(value) is int and 0 <= value < (1 << 32) - 1


def _props(item: Mapping[str, Any]) -> Mapping[str, Any]:
    info = item.get("info")
    if not isinstance(info, Mapping):
        return {}
    p = info.get("props")
    return p if isinstance(p, Mapping) else {}


def _true(value: object) -> bool:
    return value is True or (isinstance(value, str) and value.lower() in {"true", "1"}) or (
        type(value) is int and value == 1)


def _internal_or_capture(p: Mapping[str, Any]) -> bool:
    identity = [p[key].lower() for key in LOOPBACK_PROPERTIES if isinstance(p.get(key), str)]
    return (
        any(name.startswith(MIXER_PREFIXES) or LOOPBACK.search(name) for name in identity)
        or any(_true(p.get(key)) for key in (
            "stream.capture.sink", "stream.monitor", "port.monitor", "node.loopback"))
        or any(isinstance(p.get(key), str) and p[key].lower() in {
            "capture", "monitor", "loopback", "audio/source"} for key in (
                "media.category", "media.role", "device.class", "port.alias"))
    )


def plan_source_assignments(
    entries: Iterable[Mapping[str, Any]],
    pins: Iterable[tuple[str, int | str]],
    *,
    owned_serials: Iterable[int | str] = (),
) -> tuple[SourceAssignment, ...]:
    """Resolve every explicit pin, or reject the entire proposed batch.

    SYS is just another explicit pin destination. Unlisted streams remain
    unassigned and an explicitly assigned stream cannot also enter SYS. More
    than one distinct stream may feed one strip. Only known FL/FR playback
    stream output ports qualify; capture, monitors, and known loopbacks do
    not. The provisioner should also supply all owned-graph serials, which
    are excluded regardless of their names or media properties.
    """
    wanted: dict[int, str] = {}
    for strip, raw_serial in pins:
        serial = _serial(raw_serial)
        if strip not in STRIPS or serial is None:
            raise ValueError("invalid PX-6 strip or source serial")
        if serial in wanted:
            raise ValueError("a playback source may feed only one PX-6 strip")
        wanted[serial] = strip
    owned = {_serial(serial) for serial in owned_serials}
    if None in owned:
        raise ValueError("invalid owned PX-6 node serial")
    if owned.intersection(wanted):
        raise ValueError("the PX-6 graph cannot feed itself")
    if not wanted:
        return ()

    nodes: dict[int, list[Mapping[str, Any]]] = {}
    port_items: dict[int, list[Mapping[str, Any]]] = {}
    clients: dict[int, Mapping[str, Any]] = {}
    for item in entries:
        p = _props(item)
        kind, ident = item.get("type"), item.get("id")
        if kind == NODE and (serial := _serial(p.get("object.serial"))) in wanted:
            nodes.setdefault(serial, []).append(item)
        elif kind == PORT and _id(parent := p.get("node.id")):
            port_items.setdefault(parent, []).append(item)
        elif kind == CLIENT and _id(ident):
            clients[ident] = p

    assignments: list[SourceAssignment] = []
    for serial, strip in sorted(wanted.items(), key=lambda pair: (STRIPS.index(pair[1]), pair[0])):
        matches = nodes.get(serial, ())
        if len(matches) != 1:
            raise ValueError(f"PX-6 source serial is missing or ambiguous: {serial}")
        item = matches[0]
        p = _props(item)
        ident, name = item.get("id"), p.get("node.name")
        if (not _id(ident) or not isinstance(name, str) or not name
                or p.get("media.class") != "Stream/Output/Audio"
                or _internal_or_capture(p)
                or _internal_or_capture(clients.get(p.get("client.id"), {}))):
            raise ValueError(f"PX-6 source is not an eligible playback stream: {serial}")

        channels: dict[str, int] = {}
        for port in port_items.get(ident, ()):
            meta, port_id = _props(port), port.get("id")
            if meta.get("port.direction") != "out":
                continue
            channel = meta.get("audio.channel")
            if (not isinstance(channel, str) or channel not in ("FL", "FR")
                    or not _id(port_id) or channel in channels or port_id in channels.values()
                    or _internal_or_capture(meta)):
                raise ValueError(f"PX-6 source lacks an exact stereo port pair: {serial}")
            channels[channel] = port_id
        if set(channels) != {"FL", "FR"}:
            raise ValueError(f"PX-6 source lacks an exact stereo port pair: {serial}")
        assignments.append(SourceAssignment(strip, serial, ident, name, (channels["FL"], channels["FR"])))

    if len({item.node_id for item in assignments}) != len(assignments):
        raise ValueError("selected PX-6 nodes have ambiguous graph IDs")
    if len({port for item in assignments for port in item.ports}) != 2 * len(assignments):
        raise ValueError("selected PX-6 streams have ambiguous graph ports")
    return tuple(assignments)

