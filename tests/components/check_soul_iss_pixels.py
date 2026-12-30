from PIL import Image
from pathlib import Path
import sys
root=Path(sys.argv[1])
for name in ("board","workspace"):
    before=Image.open(root/f"iss-{name}-off.png").convert("RGBA")
    after=Image.open(root/f"iss-{name}-on.png").convert("RGBA")
    assert before.size==after.size and before.tobytes()!=after.tobytes(),name
    w,h=after.size
    # Actual cyan solar panel pixels appear only with the distinct ISS marker,
    # at the real normalized receipt location around the middle of the map.
    candidates=[]
    for y in range(h):
        for x in range(w):
            r,g,b,a=after.getpixel((x,y));old=before.getpixel((x,y))
            if r<140 and g>130 and b>g+20 and g>r+40 and a>150 and old!=(r,g,b,a):
                candidates.append((x,y))
    assert len(candidates)>=8,(name,len(candidates))
    cx=sum(x for x,y in candidates)/len(candidates);cy=sum(y for x,y in candidates)/len(candidates)
    assert abs(cx-w*.48438)<max(12,w*.1) and abs(cy-h*.51042)<max(12,h*.1),(name,cx,cy,w,h)
    print(f"{name}: {len(candidates)} actual ISS marker pixels at {cx:.1f},{cy:.1f}")
