"""Verify actual rendered popup/Hub deck captures, not the abstract style binding."""
from pathlib import Path
import sys
from PIL import Image

out = Path(sys.argv[1])
rhi = sys.argv[2] == "rhi"
# Existing semantic metric palette (CPU, RAM, SWAP, GPU, storage, network).
tones = [(237,152,26),(199,78,199),(242,190,78),(0,247,130),(91,95,212),(85,207,202)]
for name in ("system-popup-deck", "system-hub-compact"):
    on = Image.open(out / (name+".png")).convert("RGBA")
    off = Image.open(out / (name+"-nohash.png")).convert("RGBA")
    assert on.size == off.size, name
    if not rhi:
        assert on.tobytes() == off.tobytes(), (name,"software must preserve exact face")
        continue
    w,h = on.size
    row = (h-27)//3
    icon_width = 36 if row == 59 else 40
    for k,tone in enumerate(tones):
        r,c = divmod(k,2)
        x = int(c*(w+5)/2)
        right = int((c+1)*(w+5)/2-5)
        y = r*(row+4)
        # Both icon and readout must contribute halo outside the original
        # painted glyph. Match the real hue, not just a blanket alpha fill.
        for left,end in ((x,x+icon_width),(x+icon_width,right)):
            box = (left,y,end,y+row)
            added = [a for a,b in zip(on.crop(box).getdata(),off.crop(box).getdata()) if a[3]>16 and b[3]==0]
            match = [a for a in added if max(abs(u-v) for u,v in zip(a[:3],tone)) < 36]
            assert len(match)>20, (name,k,left,"missing semantic halo",len(match))
            # A solid painted box outside the original face would produce
            # near-opaque samples. Real sampled blur falls off around glyphs.
            assert max(a[3] for a in added)<180, (name,k,left,"opaque wash outside glyph")
print("SYSTEM_REPORT_HASH_PIXELS_PASS",sys.argv[2])
