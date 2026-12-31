#!/usr/bin/env python3
"""Read native synthetic raster witnesses, never user camera data."""
from collections import Counter
from pathlib import Path
import sys
from PIL import Image

paths=sorted(Path(sys.argv[1]).glob("preview-*.png"))
assert len(paths)==50, f"Expected 50 actual rendered captures, got {len(paths)}"
counts=Counter()
for path in paths:
    with Image.open(path) as image:
        rgb=image.convert("RGB")
        assert rgb.size==(96,72)
        r,g,b=rgb.getpixel((48,36))
        if r>170 and g<90 and b<90:counts["red"]+=1
        elif g>170 and r<90 and b<90:counts["green"]+=1
        else:raise AssertionError(f"Blank or incomplete rendered frame {path.name}: {(r,g,b)}")
assert counts["red"]>2 and counts["green"]>2, counts
print("CAMERA_PREVIEW_PIXELS_PASS",dict(counts))
