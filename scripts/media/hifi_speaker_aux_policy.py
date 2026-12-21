"""Prototype: fail-closed AUX admission from a dedicated Library speaker feed.

There is intentionally no provider-table entry, launcher, settings mutation,
or PipeWire command here. A future explicit owner must issue this witness only
after validating its selected speaker and bind the returned plan to a lease.
"""
from collections import Counter
from dataclasses import dataclass

from hifi_deck_out import (
    CHANNELS, LINK, NODE, STREAM, audio_ports, exact, process_client, props, serial,
)

BUS_NAME = "post-apollo-hifi-library-speaker-source"
PORT = "hifi:speaker-aux"


@dataclass(frozen=True)
class Pin:
    node_id: int
    serial: int
    name: str


@dataclass(frozen=True)
class Witness:
    bus: Pin
    bus_client_pid: int
    player: Pin
    player_pid: int
    speaker: Pin


@dataclass(frozen=True)
class Plan:
    source: Pin
    target: Pin
    existing_speaker: Pin
    pairs: tuple[tuple[int, int], ...]


def pin(items, ticket, media_class):
    return exact(items, lambda n: n["type"] == NODE and n["id"] == ticket.node_id
                 and props(n).get("node.name") == ticket.name and serial(n) == ticket.serial
                 and props(n).get("media.class") == media_class, "AUX exact owner or endpoint changed")


def stereo(items, node, direction, *, monitor=False):
    channel_ports = audio_ports(items, node, direction)
    if monitor and not all(props(p).get("port.monitor") is True for p in channel_ports.values()):
        raise ValueError("AUX source is not an exact stereo monitor")
    return tuple(channel_ports[ch]["id"] for ch in CHANNELS)


def edges(items):
    return tuple((data["output-node-id"], data["output-port-id"],
                  data["input-node-id"], data["input-port-id"]) for item in items
                 if item["type"] == LINK and (data := item.get("info")))


def can_reach(arcs, start, goal):
    todo, seen = [start], set()
    while todo:
        node = todo.pop()
        if node == goal:
            return True
        if node not in seen:
            seen.add(node)
            todo.extend(dest for source, _, dest, _ in arcs if source == node)
    return False


def plan_aux(items, witness, explicit_distinct_input):
    """Prove existing pre-fanout ownership and exactly one unused destination.

    Calling code would supply a verified, user-selected stereo input receipt,
    not a sink name or desktop default. This prototype performs no writes.
    """
    if not isinstance(witness, Witness) or not isinstance(explicit_distinct_input, Pin):
        raise ValueError("AUX requires an explicit distinct endpoint")
    identities = (witness.bus, witness.player, witness.speaker, explicit_distinct_input)
    if len({ticket.node_id for ticket in identities}) != len(identities):
        raise ValueError("AUX cannot duplicate the speaker or its own owner")
    if witness.bus.name != BUS_NAME or witness.player.name != STREAM:
        raise ValueError("AUX requires the dedicated Library speaker mode")
    bus = pin(items, witness.bus, "Audio/Sink")
    player = pin(items, witness.player, "Stream/Output/Audio")
    speaker = pin(items, witness.speaker, "Audio/Sink")
    target = pin(items, explicit_distinct_input, "Audio/Sink")
    bus_props = props(bus)
    if (bus_props.get("factory.name") != "support.null-audio-sink"
            or not bus_props.get("node.virtual") or bus_props.get("device.id") is not None
            or bus_props.get("device.api") is not None
            or not process_client(items, bus, witness.bus_client_pid)
            or not process_client(items, player, witness.player_pid)):
        raise ValueError("AUX bus/player is not owned by the supplied Library session")
    bus_in = stereo(items, bus, "in")
    bus_monitor = stereo(items, bus, "out", monitor=True)
    producer = stereo(items, player, "out")
    speaker_in = stereo(items, speaker, "in")
    target_in = stereo(items, target, "in")
    arcs = edges(items)
    expected_producer = {(player["id"], a, bus["id"], b) for a,b in zip(producer,bus_in)}
    expected_speaker = {(bus["id"], a, speaker["id"], b) for a,b in zip(bus_monitor,speaker_in)}
    if Counter(row for row in arcs if row[2] == bus["id"] or row[0] == player["id"]) != Counter(expected_producer):
        raise ValueError("AUX refuses a mixed, missing, or additionally routed Library producer")
    if Counter(row for row in arcs if row[0] == bus["id"]) != Counter(expected_speaker):
        raise ValueError("AUX requires one exact existing speaker route and no earlier send")
    if any(row[2] == target["id"] for row in arcs):
        raise ValueError("AUX destination already has a source")
    if (can_reach(arcs, target["id"], bus["id"])
            or can_reach(arcs, target["id"], speaker["id"])
            or can_reach(arcs, target["id"], player["id"])):
        raise ValueError("AUX destination would feed back or double the same speaker")
    return Plan(witness.bus,explicit_distinct_input,witness.speaker,tuple(zip(bus_monitor,target_in)))
