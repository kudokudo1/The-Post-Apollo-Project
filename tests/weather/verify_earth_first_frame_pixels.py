"""Check actual native geographic pixels, not just a rendered-window receipt."""
from pathlib import Path
import sys
from PIL import Image, ImageChops

out=Path(sys.argv[1])
first=Image.open(out/"earth-first.png").convert("RGB")
zoom=Image.open(out/"earth-zoom.png").convert("RGB")
reopen=Image.open(out/"earth-reopen.png").convert("RGB")
assert first.size==zoom.size==reopen.size
w,h=first.size
assert w>1000 and h>200
def geo(img,lon,lat):
    return img.getpixel((round(w/2+lon*w/360),round(h/2-lat*h/180)))
for img in (first,reopen):
    land=[geo(img,-100,43),geo(img,140,-25),geo(img,-55,-13)]
    ocean=[geo(img,-140,16),geo(img,-40,15),geo(img,170,10)]
    assert land.count((22,5,31))>=2, ("land not rendered",land)
    assert ocean.count((27,6,35))>=2, ("ocean not rendered",ocean)
    assert len(img.getcolors(w*h))>100
assert ImageChops.difference(first,zoom).getbbox() is not None
print("EARTH_FAST_NATIVE_PIXELS_PASS")
