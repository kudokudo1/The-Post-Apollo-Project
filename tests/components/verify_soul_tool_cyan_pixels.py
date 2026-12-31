"""Actual native captures, not a source-only color check."""
import sys
from pathlib import Path
from PIL import Image
out=Path(sys.argv[1])
cases={name+"-idle":(85,207,202) for name in ("pen","pencil","eraser","line","text","magick-fx","magick-wand","operation","camera")}
cases.update({"operation-hover":(237,152,26),"operation-selected":(199,78,199)})
for name, rgb in cases.items():
    im=Image.open(out/(name+".png")).convert("RGBA")
    pixels=list(im.getdata())
    matches=sum(a>=30 and max(abs(v-e) for v,e in zip((r,g,b),rgb))<=5 for r,g,b,a in pixels)
    assert matches>=5,(name,matches)
print("SOUL_NATIVE_CYAN_PIXELS_PASS nine actual cyan tools and orange/magenta Operation")
