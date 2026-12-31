#!/usr/bin/env python3
from PIL import Image
from pathlib import Path
import sys
root=Path(sys.argv[1])
for name,horizontal in (("shared-vertical",False),("shared-horizontal",True)):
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
