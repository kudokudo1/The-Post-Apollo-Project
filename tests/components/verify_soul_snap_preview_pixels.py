"""Actual rendered guide Canvas is translucent except real stroke geometry."""
from pathlib import Path
from PIL import Image, ImageChops
import sys
out=Path(sys.argv[1])
guides={}
for name,minimum in (("snap-circle-center",250),("snap-circle-radius",250),("snap-arc-preview",100),("snap-five-point-preview",1000)):
    image=Image.open(out/(name+".png")).convert("RGBA")
    alpha=image.getchannel("A")
    histogram=alpha.histogram()
    assert sum(histogram[1:])>minimum,(name,"guide lines absent; only anchor dots")
    assert histogram[0]>1000,(name,"transparency lost")
    guides[name]=alpha
assert ImageChops.difference(guides["snap-circle-center"],guides["snap-circle-radius"]).getbbox() is not None
print("SOUL_SNAP_PREVIEW_PIXELS_PASS")
