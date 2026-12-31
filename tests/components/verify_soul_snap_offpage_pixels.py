from pathlib import Path
from PIL import Image
import sys
out=Path(sys.argv[1])
for name,minimum in (("snap-offpage-circle",100),("snap-offpage-point",1000)):
    image=Image.open(out/(name+".png")).convert("RGBA")
    histogram=image.getchannel("A").histogram()
    assert sum(histogram[1:])>minimum,(name,"offpage guide lines absent")
    assert histogram[0]>100,(name,"outside guide transparency lost")
print("SOUL_SNAP_OFFPAGE_PIXELS_PASS")
