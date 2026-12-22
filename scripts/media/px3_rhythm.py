"""Standalone PX-3 rhythm rules. Receives authorized PCM/clock from its caller.
Does not open a file, sample a device, or control any media transport.
"""
from dataclasses import dataclass
from math import isfinite


@dataclass(frozen=True)
class Note:
    ms: int
    lane: int


def chart(samples, rate):
    """Three lanes, derived from mono window energy and adjacent-sample motion."""
    if not isinstance(rate, int) or not 8000 <= rate <= 96000:
        raise ValueError("Unsupported sample rate")
    if len(samples) > rate * 120:
        raise ValueError("Sample limit exceeded")
    hop = rate // 100
    floor, prev, last = 0.0, 0.0, -180
    notes = []
    for start in range(0, len(samples) - hop + 1, hop):
        block = samples[start:start + hop]
        energy = sum(abs(x) for x in block) / hop
        rise = energy - prev
        ms = round(start * 1000 / rate)
        if energy >= 280 and rise > max(180, floor * .65) and ms - last >= 180:
            motion = sum(abs(b - a) for a, b in zip(block, block[1:])) / hop
            ratio = motion / energy
            notes.append(Note(ms, 0 if ratio < .12 else 1 if ratio < .50 else 2))
            last = ms
        floor = .95 * floor + .05 * energy
        prev = energy
    return tuple(notes)


class Game:
    window = 110

    def __init__(self, notes, receipt):
        self.notes, self.receipt = tuple(notes), receipt
        self.playing = False
        self.seek(0)

    def start(self, receipt, ms):
        if self.receipt != receipt:
            return False
        self.seek(ms)
        self.playing = True
        return True

    def stop(self):
        self.playing = False

    def seek(self, ms):
        if not isfinite(ms) or ms < 0:
            raise ValueError("Invalid transport position")
        self.position = ms
        self.consumed = {i for i, n in enumerate(self.notes) if n.ms < ms}
        self.hits = self.misses = self.combo = 0

    def tick(self, receipt, ms):
        if not self.playing or receipt != self.receipt:
            self.stop()
            return False
        if not isfinite(ms) or ms < self.position:
            self.stop()  # explicit seek/restart required
            return False
        self.position = ms
        for i, n in enumerate(self.notes):
            if i not in self.consumed and n.ms < ms - self.window:
                self.consumed.add(i)
                self.misses += 1
                self.combo = 0
        return True

    def hit(self, lane, receipt, ms):
        if not self.tick(receipt, ms):
            return False
        targets = [(abs(n.ms - ms), i) for i, n in enumerate(self.notes)
                   if i not in self.consumed and n.lane == lane and abs(n.ms - ms) <= self.window]
        if not targets:
            self.combo = 0
            return False
        self.consumed.add(min(targets)[1])
        self.hits += 1
        self.combo += 1
        return True
