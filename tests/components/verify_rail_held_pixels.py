"""Rendered source-face witness: no blank held label, real palette, release."""
from pathlib import Path
from PIL import Image
import sys

root, family = Path(sys.argv[1]), sys.argv[2]

def inside(name):
    im = Image.open(root / (name + ".png")).convert("RGB")
    return list(im.crop((3, 3, im.width - 3, im.height - 3)).getdata())

def yellow(rgb):
    r, g, b = rgb
    return r > 220 and 170 < g < 215 and 50 < b < 100

def orange(rgb):
    r, g, b = rgb
    return r > 225 and 140 < g < 170 and b < 45

def white(rgb):
    r, g, b = rgb
    return r > 185 and g > 185 and b > 140

if family == "social":
    for name, minimum in (("social-held-folder", 8), ("social-held-app", 35)):
        pixels = inside(name)
        assert sum(map(yellow, pixels)) > len(pixels) * .65, name
        # Exclude the border: these are actual orange glyph/label pixels.
        assert sum(map(orange, pixels)) > minimum, (name, "blank text")
    canceled = inside("social-canceled-app")
else:
    held = inside("network-held-mode")
    assert sum(map(yellow, held)) > len(held) * .65
    assert sum(map(white, held)) > 20, "blank Network text"
    canceled = inside("network-canceled-mode")

assert sum(map(yellow, canceled)) < len(canceled) * .05, "stale held paint"
print("RAIL_HELD_PIXELS_PASS", family)
