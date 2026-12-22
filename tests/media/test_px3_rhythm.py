"""Original synthetic pulse fixture; no audio files or device use."""
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from px3_rhythm import chart, Game, Note

rate = 8000
pcm = [0] * rate
for ms, hz in ((200, 85), (470, 300), (810, 1000)):
    for i in range(400):
        pcm[ms * 8 + i] = round(11000 * math.sin(i * 2 * math.pi * hz / rate))
notes = chart(pcm, rate)
assert notes == (Note(200, 0), Note(470, 1), Note(810, 2)), notes
assert not chart([0] * rate, rate)
g = Game(notes, ("fixture", "unforgeable-in-production"))
r = g.receipt
assert not g.hit(0, r, 200)
assert not g.start(("different",), 0)
assert g.start(r, 0)
assert g.hit(0, r, 220)
assert not g.hit(0, r, 225)
assert g.tick(r, 600) and g.misses == 1
assert g.hit(2, r, 810)
assert not g.tick(r, 700)
assert g.start(r, 470) and g.hit(1, r, 470)
assert not g.tick(("replaced",), 500)
print("PX3_RHYTHM_SYNTHETIC_PASS")
