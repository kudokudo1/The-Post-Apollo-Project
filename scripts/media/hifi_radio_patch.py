"""Explicit dedicated Radio, bound to the existing owned PX-6 speaker session."""
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from dedicated_hifi_gain import DECK_RADIO_OUTPUT_NAME
from hifi_deck_out import LibraryDeckOut, PORT, serial
from media_deck_patch import ports
from receiver_emp_seated import exact_speaker_bridge

RADIO_DECK_OUT = "post-apollo-hifi-radio-deck-out"


class RadioSpeakerBridge:
    def __init__(self, runtime):
        self.manifest = Path(runtime) / "post-apollo-px6" / "mix.json"

    def plan(self, entries, receiver):
        rad, identities = exact_speaker_bridge(entries, receiver, self.manifest, strip="rad")
        outgoing = ports(entries, receiver["id"], "out", monitor=True)
        inputs = ports(entries, rad["id"], "in")
        ids = set(outgoing.values()) | set(inputs.values())
        ticket = tuple(sorted((row["id"], serial(row)) for row in entries if row["type"] == PORT and row["id"] in ids))
        if len(ticket) != len(ids):
            raise ValueError("Exact Radio speaker patch port disappeared")
        commands = [(receiver["id"], outgoing[c], rad["id"], inputs[c]) for c in ("FL", "FR")]
        return (identities, ticket), commands, set(outgoing.values()), set(inputs.values())


class RadioPatch(LibraryDeckOut):
    bus_name = RADIO_DECK_OUT
    stream_name = "mpd." + DECK_RADIO_OUTPUT_NAME

    def __init__(self, graph, bus, bus_owner, mpd, *, runtime):
        super().__init__(graph, bus, bus_owner, mpd, speaker_bridge=RadioSpeakerBridge(runtime))

    def exchange(self, data):
        action, ticket = data.get("action"), data.get("ticket")
        if not isinstance(ticket, str) or not re.fullmatch(r"[0-9a-f]{32}", ticket):
            raise ValueError("Exact Radio lease ticket required")
        if (action == "attach" and data.get("send") == "receiver:send-2" and data.get("strip") == "px6:rad-in"
                and set(data) == {"action", "ticket", "socket", "send", "strip"}):
            self.attach(data["socket"], ticket)
        elif action == "renew" and set(data) == {"action", "ticket"}:
            self.renew(ticket)
        elif action == "release" and set(data) == {"action", "ticket"}:
            self.release(ticket)
        else:
            raise ValueError("Only the exact Receiver → PX-6 RAD path is admitted")
        return self.status()
