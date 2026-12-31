#!/usr/bin/env python3
"""Native shader pixel witness: same actual active face with only its artwork halo disabled."""
from pathlib import Path
from PIL import Image
import json, sys
data = Path(sys.argv[1])
line = next(s.split("NETWORK_GLOW_GEOMETRY ",1)[1] for s in Path(sys.argv[2]).read_text().splitlines() if "NETWORK_GLOW_GEOMETRY " in s)
g=json.loads(line)
assert g["gpu"], "native Qt Quick shader renderer is required, not property-only software fallback"
def read(name,box):
    return list(Image.open(data/(name+".png")).convert("RGB").crop(box).getdata())
# Exclude the perimeter and rear halo; this measures only the actual artwork
# cluster. When its shared effect is disabled the face and foreground remain.
box=(g["rx"]+3,g["ry"]+2,g["rx"]+g["rw"]-3,g["ry"]+g["rh"]-2)
cpu=(g["cx"]+4,g["y"]+6,g["cx"]+g["cw"]-4,g["y"]+g["h"]-6)
for state in ("hover","open"):
    active=read(state,box); reference=read(state+"-no-artwork-glow",box)
    changes=[tuple(a-b for a,b in zip(p,q)) for p,q in zip(active,reference)]
    count=sum(max(map(abs,p))>4 for p in changes)
    assert count>180,(state,count)
    # Open halo is magenta: blue increase/green decrease; current closed
    # Wi-Fi Off hover is white, so total RGB intensity must rise instead.
    energy=sum((p[2]-p[1]) if state=="open" else sum(p) for p in changes)
    assert energy>4000,(state,count,energy)
    neighbour=sum(max(abs(a-b) for a,b in zip(p,q))>4
      for p,q in zip(read(state,cpu),read(state+"-no-artwork-glow",cpu)))
    assert neighbour<20,(state,"neighbor unexpectedly changed",neighbour)
    print("NETWORK ACTIVE ARTWORK PIXELS",state,count,energy)
idle=read("idle",box); again=read("closed-again",box)
assert sum(max(abs(a-b) for a,b in zip(p,q))>3 for p,q in zip(idle,again))<20,"idle artwork did not restore"
print("NETWORK_GLOW_PIXEL_PASS")
