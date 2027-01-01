"""Rendered pixel witness for the upward-facing exact antenna joint."""
import json
import math
import sys
from PIL import Image
assert len(sys.argv)==3
with open(sys.argv[1],encoding="utf-8") as stream:
    ready=next(json.loads(line.split("ANTENNA_POINTER_READY",1)[1]) for line in stream if "ANTENNA_POINTER_READY" in line)
image=Image.open(sys.argv[2]).convert("RGB")
scale=ready["scale"];seat=ready["seat"];mouth=ready["mouth"]
assert abs(seat["x"]-mouth["x"])<.02 and abs(seat["y"]-mouth["y"])<.02
assert abs(ready["hinge"]["x"]-mouth["x"])<.02 and abs(ready["hinge"]["y"]-mouth["y"]+9*scale)<.02
# One row on each side of the actual horizontal contact plane. Limit to
# the mating rim itself, not the bracket continuing right below the face.
y_move=math.floor(seat["y"]-.7*scale)
y_fixed=math.ceil(seat["y"]+.55*scale)
x_lo=math.ceil(seat["x"]-5.3*scale);x_hi=math.floor(seat["x"]+5.3*scale)
def envelope(y):
    lit=[x for x in range(x_lo,x_hi+1) if max(image.getpixel((x,y)))>35]
    assert lit,f"No visible mating rim at {y}"
    return min(lit),max(lit)
move=envelope(y_move);fixed=envelope(y_fixed)
assert abs(move[0]-fixed[0])<=1 and abs(move[1]-fixed[1])<=1,(move,fixed)
assert fixed[1]-fixed[0]>=math.floor(7.5*scale),fixed
assert abs((move[0]+move[1])/2-seat["x"])<=1.5 and abs((fixed[0]+fixed[1])/2-mouth["x"])<=1.5
print("PX3_ANTENNA_MATING_PIXEL_PASS",{"moving":move,"fixed":fixed,"seat":seat,"mouth":mouth,"scale":scale})
