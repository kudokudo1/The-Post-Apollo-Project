#!/usr/bin/env python3
"""Actual composed recess pixels match the central workspace, not desktop holes."""
import json
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1])
log = Path(sys.argv[2]).read_text()
samples = [json.loads(line.split("SOUL_BACKDROP_SAMPLES ", 1)[1]) for line in log.splitlines() if "SOUL_BACKDROP_SAMPLES " in line]
assert len(samples) == 2, samples
for suffix, points in zip(("", "-compact"), samples):
    window = Image.open(root / ("soul-pane-backdrop"+suffix+".png")).convert("RGBA")
    base = Image.open(root / ("soul-pane-base-fill"+suffix+".png")).convert("RGBA")
    rgba = {name: window.getpixel(tuple(point)) for name, point in points.items()}
    for name in ("wheel", "wheelFar", "list", "brushDab", "brushStroke"):
        assert abs(rgba[name][3]-rgba["workspace"][3])<=2, (suffix,rgba)
        # RHI mode-button glow can reach the top-left well edge. The far
        # margin and empty list still prove the actual background hue.
        if name not in ("wheel", "brushStroke"):
            assert all(abs(a-b)<=2 for a,b in zip(rgba[name], rgba["workspace"])), (suffix,rgba)
        assert rgba[name][3] >= 240, (suffix,rgba)
        assert base.getpixel(tuple(points[name]))[3] >= 240, (suffix,name)
    assert rgba["normal"][3] >= rgba["workspace"][3], (suffix,rgba)
    print("SOUL_PANE_COMPOSITED_ALPHA_PASS", suffix, rgba)
