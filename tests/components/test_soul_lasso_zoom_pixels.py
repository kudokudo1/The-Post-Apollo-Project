"""Verify actual rendered image and vector positions, including in-flight wheel frames."""
import json, math, sys
from pathlib import Path
from PIL import Image

log, directory = map(Path, sys.argv[1:3])
samples = {}
for line in log.read_text().splitlines():
    if "SOUL_LASSO_ZOOM_PIXELS " not in line:
        continue
    name, payload = line.split("SOUL_LASSO_ZOOM_PIXELS ", 1)[1].split(" ", 1)
    samples[name] = json.loads(payload)
expected = {
    "lasso-normal-before", "lasso-normal-in-immediate", "lasso-normal-in-settled", "lasso-normal-out",
    "lasso-blend-before", "lasso-blend-in-immediate", "lasso-blend-in-settled", "lasso-blend-out-immediate",
    "lasso-rotated-before", "lasso-rotated-in-immediate", "lasso-rotated-in-settled", "lasso-rotated-out-immediate",
    "lasso-rotated-resize",
}
assert set(samples) == expected, samples.keys()
for name, info in samples.items():
    img = Image.open(directory / (name + ".png")).convert("RGBA")
    red, green = info["red"], info["green"]
    def center_ok(pos, pred):
        x, y = map(round, pos)
        return pred(img.getpixel((x,y)))
    red_ink = lambda c: c[0] >= 220 and c[1] < 80 and c[2] < 80 and c[3] >= 220
    green_ink = lambda c: c[1] >= 180 and c[0] < 100 and c[2] < 100 and c[3] >= 220
    assert center_ok(red, red_ink), (name, "image marker missing/moved", red)
    assert center_ok(green, green_ink), (name, "vector marker missing/moved", green)
    # Check actual marker centroids, not merely a broad uniform color point.
    for pos, pred in ((red,red_ink),(green,green_ink)):
        x,y = map(round,pos)
        r = int(info["zoom"]*25+6)
        pts = [(px,py) for py in range(max(0,y-r),min(img.height,y+r+1))
               for px in range(max(0,x-r),min(img.width,x+r+1))
               if pred(img.getpixel((px,py)))]
        assert len(pts) >= 100, (name, "actual marker footprint")
        cx=sum(a for a,b in pts)/len(pts);cy=sum(b for a,b in pts)/len(pts)
        assert math.hypot(cx-pos[0],cy-pos[1]) <= 6, (name,pos,(cx,cy))
    x,y=map(round,info["corner"])
    if 3<=x<img.width-3 and 3<=y<img.height-3:
        # Antialiasing changes edge pixel coverage with rotation; retain exact
        # logical corner position within 3 physical pixels.
        assert any((lambda c: c[0]>100 and c[2]>100 and c[1]<100 and c[3]>80)(img.getpixel((px,py)))
                   for px in range(x-3,x+4) for py in range(y-3,y+4)), (name,"selection corner",x,y)
print("SOUL_LASSO_ZOOM_VISUAL_PASS actual image/vector centroid and selection border, 13 immediate/settled/rotated/resized frames")
