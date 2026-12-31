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
