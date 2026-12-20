"""Exact Receiver-to-LIB wiring for an explicitly started Library owner."""
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_deck_out import LibraryDeckOut, PORT, serial
from media_deck_patch import ports
from receiver_emp_seated import exact_speaker_bridge, exact_speaker_strip


class LibrarySpeakerBridge:
    def __init__(self, runtime):
        self.manifest = Path(runtime) / "post-apollo-px6" / "mix.json"

    def verify_output(self, entries):
        return exact_speaker_strip(entries, self.manifest, strip="lib")

    def plan(self, entries, receiver):
        lib, identities = exact_speaker_bridge(entries, receiver, self.manifest, strip="lib")
        outgoing = ports(entries, receiver["id"], "out", monitor=True)
        inputs = ports(entries, lib["id"], "in")
        ids = set(outgoing.values()) | set(inputs.values())
        pin = tuple(sorted((r["id"], serial(r)) for r in entries if r["type"] == PORT and r["id"] in ids))
        if len(pin) != 4 or len(ids) != 4:
            raise ValueError("Exact Library stereo patch port disappeared")
        commands = [(receiver["id"], outgoing[channel], lib["id"], inputs[channel])
                    for channel in ("FL", "FR")]
        return (identities, pin), commands, set(outgoing.values()), set(inputs.values())


class LibraryPx6Patch(LibraryDeckOut):
    def plan(self, items):
        result = super().plan(items)
        if result is None:
            # Before the first Play, still withdraw a waiting lease if its
            # originally selected speaker disappears or changes identity.
            target = self.target_sink(items, self.target[0])
            pin, _, _, _ = self.speaker_bridge.plan(items, target)
            if pin != self.speaker_pin:
                raise ValueError("Receiver or exact LIB speaker changed")
        return result

    def exchange(self, data):
        action, ticket = data.get("action"), data.get("ticket")
        if not isinstance(ticket, str) or not re.fullmatch(r"[0-9a-f]{32}", ticket):
            raise ValueError("Exact Library lease ticket required")
        if (action == "attach" and set(data) == {"action", "ticket", "socket", "send", "strip"}
                and data["send"] == "receiver:send-1" and data["strip"] == "px6:lib-in"):
            self.attach(data["socket"], ticket)
        elif action == "renew" and set(data) == {"action", "ticket"}:
            self.renew(ticket)
        elif action == "release" and set(data) == {"action", "ticket"}:
            self.release(ticket)
        else:
            raise ValueError("Only the exact Receiver SEND 1 to PX-6 LIB path is admitted")
        return self.status()
