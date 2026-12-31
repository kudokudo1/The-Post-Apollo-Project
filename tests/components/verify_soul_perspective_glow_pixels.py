"""Native OpenGL RHI actual Perspective row with HASH on/off."""
from pathlib import Path
import sys
from PIL import Image
out=Path(sys.argv[1])
on=Image.open(out/"perspective-row-hash-on.png").convert("RGB")
off=Image.open(out/"perspective-row-hash-off.png").convert("RGB")
assert on.size==off.size
assert sum(a!=b for a,b in zip(on.getdata(),off.getdata()))>=100, "HASH effect not actually rendered"
def bbox(image,left,right,match):
    pts=[(x,y) for y in range(2,image.height-2) for x in range(left,right) if match(*image.getpixel((x,y)))]
    assert len(pts)>10
    return (min(x for x,y in pts),min(y for x,y in pts),max(x for x,y in pts),max(y for x,y in pts))
checks=[(2,100,lambda r,g,b:g>125 and b>110 and g>r+35),
        (on.width-70,on.width-2,lambda r,g,b:r>140 and g>65 and b<95 and r>b+60)]
for left,right,match in checks:
    a,b=bbox(on,left,right,match),bbox(off,left,right,match)
    assert all(abs(x-y)<=1 for x,y in zip(a,b)),(a,b,"detached glyph or lost actual face")
print("SOUL_PERSPECTIVE_HASH_PIXELS_PASS actual cyan and orange glyph bounds, HASH on/off aligned")
