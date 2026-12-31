"""Actual rendered control visual footprint contract, not glyph source text."""
from pathlib import Path
import sys
from PIL import Image

root=Path(sys.argv[1])
def pixels(name,ink,arrow=False):
    im=Image.open(root/(name+".png")).convert("RGB")
    w,h=im.size
    return [(x,y) for y in range(2,h-2) for x in range(w-22 if arrow else 2,w-2)
            if ink(*im.getpixel((x,y)))]
def bounds(pts):
    assert pts
    return max(x for x,y in pts)-min(x for x,y in pts)+1,max(y for x,y in pts)-min(y for x,y in pts)+1
magenta=lambda r,g,b:r>140 and b>115 and g<165
yellow=lambda r,g,b:r>175 and g>105 and b<150
cyan=lambda r,g,b:g>120 and b>120 and r<155
grid=pixels("snap-grid-reference",cyan);gw,gh=bounds(grid)
for name in ("aa","soft"):
    pts=pixels(name+"-on",magenta);w,h=bounds(pts)
    assert w>=gw*.8 and h>=gh*.7 and len(pts)>=len(grid)*.5,(name,w,h,len(pts),gw,gh,len(grid))
    assert not pixels(name+"-off",magenta),name
for name,ink in (("dropdown-closed",yellow),("dropdown-open",magenta)):
    pts=pixels(name,ink,True);w,h=bounds(pts)
    assert w>=9 and h>=7 and len(pts)>=25,(name,w,h,len(pts))
print("SOUL_CONTROL_ARTWORK_PIXEL_PASS")
