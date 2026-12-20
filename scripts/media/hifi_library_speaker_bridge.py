"""Disposable-only bridge: exact Receiver monitor into a private PX-6 strip strip."""
import os

from hifi_deck_out import CHANNELS, LINK, PORT, process_client, serial, sink
from media_deck_patch import assert_private_graph, ports
from px6_speaker_mix import PREFIX, node, signature
from px6_speaker_session import exact_sink


class PrivateLibrarySpeakerBridge:
    def __init__(self, graph, mix, speaker):
        assert_private_graph()
        for key in ("PIPEWIRE_RUNTIME_DIR", "XDG_RUNTIME_DIR", "PIPEWIRE_REMOTE"):
            if graph.env.get(key) != os.environ.get(key):
                raise ValueError("Bridge graph must be the exact disposable graph")
        if (not mix.session or not mix.session.fixture or mix.prefix != PREFIX
                or speaker.mix is not mix or not speaker.ready()):
            raise ValueError("Choose an explicit speaker in the private PX-6 session")
        self.mix, self.speaker = mix, speaker

    strip = "lib"

    def plan(self, entries, receiver):
        mix, speaker = self.mix, self.speaker
        if (speaker.process.poll() is not None
                or mix.processes[self.strip].poll() is not None):
            raise ValueError("PX-6 strip or speaker owner stopped")
        target = exact_sink(entries, speaker.serial, fixture=True)
        lib = sink(entries, mix.input_name(self.strip))
        bus = sink(entries, mix.speaker_name)
        capture = node(entries, mix.input_name(self.strip) + "-capture", "Stream/Input/Audio")
        send = node(entries, mix.input_name(self.strip) + "-playback", "Stream/Output/Audio")
        final_cap = node(entries, speaker.recv_name, "Stream/Input/Audio")
        final_send = node(entries, speaker.send_name, "Stream/Output/Audio")
        if (not all(process_client(entries, n, mix.processes[self.strip].pid) for n in (capture, send))
                or not all(process_client(entries, n, speaker.process.pid) for n in (final_cap, final_send))
                or signature(lib) != mix.capture[self.strip] or signature(bus) != mix.speaker
                or signature(send) != mix.playback[self.strip] or signature(target) != speaker.dest):
            raise ValueError("Exact PX-6 strip or chosen speaker identity changed")

        def wired(src, dst, monitor=False):
            a = ports(entries, src["id"], "out", monitor=monitor)
            b = ports(entries, dst["id"], "in")
            wanted = {(a[c], b[c]) for c in CHANNELS}
            touched = [pair for pair in edges if pair[0] in a.values()
                       or (monitor and pair[1] in b.values())]
            if len(touched) != 2 or set(touched) != wanted:
                raise ValueError("PX-6 strip does not reach the pinned speaker exclusively")
            return set(a.values()) | set(b.values())

        edges = [(e["info"]["output-port-id"], e["info"]["input-port-id"])
                 for e in entries if e["type"] == LINK and e.get("info")]
        outgoing = ports(entries, receiver["id"], "out", monitor=True)
        incoming = ports(entries, lib["id"], "in")
        pins = (set(outgoing.values()) | set(incoming.values())
                | wired(lib, capture, True) | wired(send, bus)
                | wired(bus, final_cap, True) | wired(final_send, target))
        commands = [(receiver["id"], outgoing[c], lib["id"], incoming[c]) for c in CHANNELS]
        identity = tuple(signature(n) for n in
                         (receiver, lib, capture, send, bus, final_cap, final_send, target))
        port_identity = tuple(sorted((p["id"], serial(p)) for p in entries
                                     if p["type"] == PORT and p["id"] in pins))
        if len(port_identity) != len(pins):
            raise ValueError("A pinned route port disappeared")
        return (identity, port_identity), commands, set(outgoing.values()), set(incoming.values())
