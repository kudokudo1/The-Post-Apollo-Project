"""Real native renderer witnesses: Ash travels beyond the upper button edge."""
from pathlib import Path
import sys
from PIL import Image

for backend in ("rhi", "software"):
    directory = Path(sys.argv[1]) / backend
    idle, working = (
        Image.open(directory / f"burn-two-{phase}.png").convert("RGB")
        for phase in ("idle", "working")
    )
    assert idle.size == working.size == (130, 150)
    # The actual button is centered at y=53..97; this band is far above
    # its perimeter and cannot be a changed button label or face.
    upper = sum(
        sum(abs(a-b) for a, b in zip(idle.getpixel((x,y)), working.getpixel((x,y)))) > 70
        for y in range(35) for x in range(idle.width)
    )
    assert upper > 100, (backend, upper)
    print(f"{backend}: {upper} changed pixels well above Burn button")

    # The actual first arm and terminal cool must have visibly distinct frames.
    def frame(name):return Image.open(directory / f"burn-two-{name}.png").convert("RGB")
    def changed(a,b):
        return sum(sum(abs(x-y) for x,y in zip(a.getpixel((i,j)),b.getpixel((i,j))))>24 for j in range(a.height) for i in range(a.width))
    if backend=="rhi":
        assert changed(frame("armed-start"),frame("armed"))>15, "real ramp remains visible"
    assert changed(frame("success-mid"),frame("success-late"))>35, "the real late Ash frames move"
