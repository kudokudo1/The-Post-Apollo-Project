"""Bounded PX-9 PCM receiver core. No discovery, devices, I/O or implicit routes."""
from dataclasses import dataclass
import struct

PORTS = {"left": "optical:rca:left", "right": "optical:rca:right"}
MAX_FRAMES = 4096


@dataclass(frozen=True)
class Seat:
    cable: str
    source: str
    target: str
    epoch: int


class Receiver:
    def __init__(self):
        self._leases = {}
        self._epoch = 0

    def attach(self, channel, *, cable, source, target):
        if (channel not in PORTS or PORTS[channel] != target
                or source != "app-control:empress-out:rca:" + channel
                or not isinstance(cable, str) or not cable
                or channel in self._leases or any(s.cable == cable for s in self._leases.values())):
            raise ValueError("Distinct exact RCA audio seat required")
        self._epoch += 1
        seat = Seat(cable, source, target, self._epoch)
        self._leases[channel] = seat
        return seat

    def detach(self, channel, lease):
        if self._leases.get(channel) is lease and lease is not None:
            del self._leases[channel]

    def render(self, frames, left=None, right=None):
        # Candidate arguments are (same lease instance, one synchronized mono block).
        if type(frames) is not int or not 0 < frames <= MAX_FRAMES:
            raise ValueError("Expected one bounded synchronous PCM block")
        mono = []
        for channel, payload in (("left", left), ("right", right)):
            if payload is None or channel not in self._leases or self._leases[channel] is not payload[0]:
                mono.append((0,) * frames)
            else:
                samples = payload[1]
                if type(samples) is not bytes or len(samples) != 2 * frames:
                    raise ValueError("Expected exact-size signed 16-bit mono PCM")
                mono.append(struct.unpack(f"<{frames}h", samples))
        return b"".join(struct.pack("<hh", l, r) for l, r in zip(*mono))
