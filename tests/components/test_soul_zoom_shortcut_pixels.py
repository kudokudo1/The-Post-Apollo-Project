"""Real native button grabs: terminal key orange after a white '+' separator."""
from pathlib import Path
import sys
from PIL import Image

for name in ("zoom-in", "zoom-out"):
    image = Image.open(Path(sys.argv[1]) / f"{name}.png").convert("RGB")
    width, height = image.size
    # Exclude chassis border and halo; centered native chord's interior.
    left, right = width // 4, 3 * width // 4
    top, bottom = 5, height - 5
    white, orange = [], []
    for x in range(left, right):
        for y in range(top, bottom):
            r, g, b = image.getpixel((x, y))
            if min(r, g, b) > 105 and b >= g - 10 and g >= r - 20:
                white.append(x)
            if r > 140 and g > 85 and r > g + 20 and g > b + 25:
                orange.append(x)
    assert white, (name, "no native white separator pixels")
    assert orange, (name, "no native orange glyph pixels")
    assert any(x > max(white) for x in orange), (name, "terminal key lacks orange glyph after white separator")
    print("SOUL_ZOOM_KEY_PIXEL_PASS", name, min(white), max(white), max(orange))
