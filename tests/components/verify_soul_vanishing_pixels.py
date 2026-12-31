"""Actual guide Canvas pixels: converging fan vs parallel infinite limit."""
from pathlib import Path
from PIL import Image
import sys
out=Path(sys.argv[1])
finite=Image.open(out/"snap-vanishing-finite.png").convert("RGBA")
parallel=Image.open(out/"snap-vanishing-parallel.png").convert("RGBA")
assert finite.size==parallel.size
w,h=finite.size
assert w>=60 and h>=60
def hits(im,y):return sum(im.getpixel((x,y))[3]>20 for x in range(w))
assert hits(finite,h//2)>10 and hits(finite,h-4)>10
# At infinity only horizontal guide rows, with small reference-anchor dots.
rows=[y for y in range(h) if hits(parallel,y)>w*.75]
assert len(rows)>=3 and len(rows)<=8,rows
assert sum(hits(parallel,y)>0 for y in range(h))<h*.35
assert finite.tobytes()!=parallel.tobytes()
print("SOUL_VANISHING_ACTUAL_PIXELS_PASS")
