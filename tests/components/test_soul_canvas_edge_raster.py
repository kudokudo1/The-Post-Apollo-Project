import math
import pathlib
import re
import sys
from PIL import Image

log = pathlib.Path(sys.argv[1]).read_text(errors="replace")
root = pathlib.Path(sys.argv[2])
assert "SOUL_EDGE_PASS" in log, "native fixture did not complete"
cases = re.findall(r"SOUL_EDGE_CASE\s+(\d+)\s+([-\d.e+]+)\s+([-\d.e+]+)\s+([-\d.e+]+)\s+([-\d.e+]+)\s+([-\d.e+]+)\s+([-\d.e+]+)", log)
assert len(cases) == 7, cases
for number, left, top, right, bottom, width, height in cases:
    left, top, right, bottom, width, height = map(float,(left,top,right,bottom,width,height))
    x0=max(0,math.floor(left)); x1=min(int(width),math.ceil(right))
    y0=max(0,math.floor(top)); y1=min(int(height),math.ceil(bottom))
    expected=set()
    if top >= 0: expected.update((x,y0) for x in range(x0,x1))
    if bottom <= height: expected.update((x,y1-1) for x in range(x0,x1))
    if left >= 0: expected.update((x0,y) for y in range(y0,y1))
    if right <= width: expected.update((x1-1,y) for y in range(y0,y1))
    im=Image.open(root/f"edge-{number}.png").convert("RGB")
    assert im.size==(int(width),int(height))
    actual={(x,y) for y in range(im.height) for x in range(im.width) if im.getpixel((x,y))==(242,190,78)}
    assert actual==expected, (number,"missing",len(expected-actual),"extra",len(actual-expected))
print("SOUL_EDGE_RASTER_PASS", len(cases))
