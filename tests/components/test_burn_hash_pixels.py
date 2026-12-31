"""Native synthetic artwork and halo comparison (no screenshot of desktop)."""
import sys
from pathlib import Path
from PIL import Image
root = Path(sys.argv[1])
for backend in ("rhi", "software"):
    on = Image.open(root / backend / "hash-on.png").convert("RGBA")
    off = Image.open(root / backend / "hash-off.png").convert("RGBA")
    assert on.size == off.size == (120, 100)
    original = list(off.getdata())
    shown = list(on.getdata())
    assert any(a > 220 and r > 180 and g > 85 and b < 110 for r, g, b, a in shown)
    assert any(a > 220 and r > 130 and g > 160 and b > 160 and g > r and b > r for r, g, b, a in shown)
    # The empty face is genuinely dark, not the old broad red backing.
    assert max(off.getpixel((42, 34))[:3]) < 80
    if backend == "software":
        assert original == shown  # unsupported shader never adds a duplicate glyph
        continue
    assert sum(a != b for a, b in zip(original, shown)) > 300
    def delta(x,y):
        a,b=on.getpixel((x,y)),off.getpixel((x,y))
        assert max(b[:3]) < 80 and a[3] == b[3] == 255
        return tuple(a[i]-b[i] for i in range(3))
    # Same actual SVG's warm upper arc and cyan-rich inner arc contribute
    # distinct spectra to the blur on dark pixels, not one red tint.
    upper=delta(58,42)
    inner=delta(58,57)
    assert upper[0] > upper[2] + 5 and upper[2] > 0, upper
    assert inner[2] > upper[2] + 4 and inner[1] > upper[1] + 3, (upper,inner)
print("BURN_HASH_PIXELS_PASS RGB-preserving RHI blur, intact software face")
