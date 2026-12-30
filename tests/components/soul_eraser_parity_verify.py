"""Exact held versus settled native art-layer pixels, including transparent RGBA."""
from pathlib import Path
from PIL import Image
import sys

root = Path(sys.argv[1])
for name in ("artwork", "raster", "pixel1", "pixel3", "seam", "selected-seam", "huge"):
    held = Image.open(root / f"{name}-held.png").convert("RGBA")
    settled = Image.open(root / f"{name}-settled.png").convert("RGBA")
    assert held.size == settled.size and held.tobytes() == settled.tobytes(), name
    print(f"{name}: identical native RGBA")
