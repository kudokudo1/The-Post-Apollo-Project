"""Rendered pixel witness for the side-facing exact antenna joint."""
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
assert abs(ready["hinge"]["x"]-mouth["x"]+9*scale)<.02 and abs(ready["hinge"]["y"]-mouth["y"])<.02
# One column on each side of the vertical contact plane; no bracket.
x_move=math.floor(seat["x"]-.7*scale)
x_fixed=math.ceil(seat["x"]+.55*scale)
y_lo=math.ceil(seat["y"]-5.3*scale);y_hi=math.floor(seat["y"]+5.3*scale)
def envelope(x):
    lit=[y for y in range(y_lo,y_hi+1) if max(image.getpixel((x,y)))>35]
    assert lit,f"No visible mating rim at {x}"
    return min(lit),max(lit)
move=envelope(x_move);fixed=envelope(x_fixed)
assert abs(move[0]-fixed[0])<=1 and abs(move[1]-fixed[1])<=1,(move,fixed)
assert fixed[1]-fixed[0]>=math.floor(7.5*scale),fixed
assert abs((move[0]+move[1])/2-seat["y"])<=1.5 and abs((fixed[0]+fixed[1])/2-mouth["y"])<=1.5
print("PX3_ANTENNA_MATING_PIXEL_PASS",{"moving":move,"fixed":fixed,"seat":seat,"mouth":mouth,"scale":scale})
