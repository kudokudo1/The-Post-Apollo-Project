"""Direct owned Weather Radio → PX-6 WX stereo lease; no Receiver or desktop default."""
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from dedicated_hifi_gain import WEATHER_OUTPUT_NAME
from hifi_deck_out import LibraryDeckOut, serial, PORT
from media_deck_patch import ports
from receiver_emp_seated import exact_speaker_strip

WX_DECK_OUT = "post-apollo-hifi-weather-wx"
WX_INPUT = "px6:wx-in"
WX_OUTPUT = "weather:radio-out"


class DirectWxSpeaker:
    def __init__(self, runtime):
        self.manifest = Path(runtime) / "post-apollo-px6" / "mix.json"

    def target(self, entries):
        return exact_speaker_strip(entries, self.manifest, strip="wx")

    def plan(self, entries, target):
        exact, proof = self.target(entries)
        if exact["id"] != target["id"] or serial(exact) != serial(target):
            raise ValueError("The exact PX-6 WX input changed")
        inputs = ports(entries, exact["id"], "in")
        ids = set(inputs.values())
        pin = tuple(sorted((row["id"], serial(row)) for row in entries
                           if row["type"] == PORT and row["id"] in ids))
        if len(pin) != 2:
            raise ValueError("The exact stereo PX-6 WX ports disappeared")
        # No Receiver bridge: the two guarded MPD channels link directly
        # into this already-owned input and nowhere else.
        return (proof, pin), [], set(), ids


class WeatherPatch(LibraryDeckOut):
    bus_name = WX_DECK_OUT
    stream_name = "mpd." + WEATHER_OUTPUT_NAME

    def __init__(self, graph, bus, bus_owner, mpd, *, runtime):
        super().__init__(graph, bus, bus_owner, mpd, speaker_bridge=DirectWxSpeaker(runtime))
        self.names = {WX_INPUT: WX_INPUT}

    def target_sink(self, items, socket_id):
        if socket_id != WX_INPUT:
            raise ValueError("Only the exact PX-6 WX input is admitted")
        return self.speaker_bridge.target(items)[0]

    def exchange(self, data):
        action, ticket = data.get("action"), data.get("ticket")
        if not isinstance(ticket, str) or not re.fullmatch(r"[0-9a-f]{32}", ticket):
            raise ValueError("Exact Weather WX lease ticket required")
        if (action == "attach" and data.get("send") == WX_OUTPUT and data.get("strip") == WX_INPUT
                and data.get("socket") == WX_INPUT
                and set(data) == {"action", "ticket", "socket", "send", "strip"}):
            self.attach(WX_INPUT, ticket)
        elif action == "renew" and set(data) == {"action", "ticket"}:
            self.renew(ticket)
        elif action == "release" and set(data) == {"action", "ticket"}:
            self.release(ticket)
        else:
            raise ValueError("Only Weather OUT → PX-6 WX is admitted")
        return self.status()
