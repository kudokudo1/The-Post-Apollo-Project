#!/usr/bin/env python3
"""Verify actual composed window alpha, including all three parent fills."""
import json
import re
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1])
log = Path(sys.argv[2]).read_text()
samples = json.loads(re.findall(r"SOUL_BACKDROP_SAMPLES (\{[^\n]+\})", log)[-1])
window = Image.open(root / "soul-pane-backdrop.png").convert("RGBA")
base = Image.open(root / "soul-pane-base-fill.png").convert("RGBA")
alpha = {name: window.getpixel(tuple(point))[3] for name, point in samples.items()}
assert 18 <= alpha["wheel"] <= 23, alpha
assert 103 <= alpha["list"] <= 112, alpha
assert alpha["normal"] >= 240, alpha
assert base.getpixel(tuple(samples["wheel"]))[3] == 0
assert base.getpixel(tuple(samples["list"]))[3] == 0
assert base.getpixel(tuple(samples["normal"]))[3] >= 240
print("SOUL_PANE_COMPOSITED_ALPHA_PASS", alpha)
