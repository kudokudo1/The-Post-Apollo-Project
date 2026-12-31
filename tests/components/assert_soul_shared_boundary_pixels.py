#!/usr/bin/env python3
from PIL import Image
from pathlib import Path
import sys
root=Path(sys.argv[1])
for name,horizontal in (("shared-vertical",False),("shared-horizontal",True),("shared-p5-p6-rose",False)):
    img=Image.open(root/(name+".png")).convert("RGBA")
    w,h=img.size
    assert (w if horizontal else h)==5,(name,img.size)
    values=[img.getpixel((i,h//2) if horizontal else (w//2,i)) for i in range(5)]
    # One saturated nonduplicated rail core; adjacent samples remain softer.
    cores=[i for i,rgba in enumerate(values) if rgba[3]>=230]
    assert len(cores)==1,(name,values)
    r,g,b,a=values[cores[0]]
    assert abs(r-201)<=3 and abs(g-67)<=3 and abs(b-117)<=3,(name,values)
    assert all(0<v[3]<230 for i,v in enumerate(values) if i!=cores[0]),(name,values)
    print("SOUL_SHARED_BOUNDARY_PIXELS_PASS",name,values)

for name in ("soul-p3-flame-star","soul-p7-flame-star","soul-p3-flame-relocated"):
    img=Image.open(root/(name+".png")).convert("RGBA")
    w,h=img.size
    assert 8<=w<=11 and 8<=h<=11,(name,img.size)
    x=w//2
    top=img.getpixel((x,round((h-1)*.2)))
    center=img.getpixel((x,h//2))
    bottom=img.getpixel((x,round((h-1)*.8)))
    assert all(q[3]>=100 for q in (top,center,bottom)),(name,top,center,bottom)
    # Native upright Soul gradient, not one magenta fill. Tip is magenta-
    # orange, center red-orange and lower ray shifts to yellow.
    assert top[2]>center[2]+45 and bottom[1]>center[1]+15,(name,top,center,bottom)
    assert center[0]>220 and center[1]>125 and center[2]<80,(name,center)
    assert all(img.getpixel(p)[3]==0 for p in ((0,0),(w-1,0),(0,h-1),(w-1,h-1))),name
    print("SOUL_PLACEMENT_FLAME_PIXELS_PASS",name,top,center,bottom)
