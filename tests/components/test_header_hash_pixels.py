"""Render assertions on native synthetic header controls."""
import sys
from pathlib import Path
from PIL import Image, ImageChops
root=Path(sys.argv[1])
for backend in ("rhi","software"):
    idle=Image.open(root/backend/"header-idle.png").convert("RGBA")
    selected=Image.open(root/backend/"header-selected.png").convert("RGBA")
    assert idle.size==selected.size==(300,120)
    # Each actual control owns its rim without filling the interior.
    for x,y in ((69,40),(123,40)):
        r,g,b,a=idle.getpixel((x,y))
        assert r>g>b and a>8,(backend,x,y,r,g,b,a)
    for x,y in ((69,49),(125,49),(229,48)):
        assert max(idle.getpixel((x,y))[:3])<85
    r,g,b,a=idle.getpixel((179,40));assert b>r>g and a>8
    r,g,b,a=idle.getpixel((233,40));assert r>b>g and a>8
    r,g,b,a=idle.getpixel((231,75));assert r>g>b and a>8
    # The brightest actual ink remains white; exact single-pixel subpixel
    # coverage differs with font rendering. The surrounding glyph-only
    # effect is now measured separately with no rim or face changes.
    assert max(min(idle.getpixel((x,y))[:3]) for x in range(64,75) for y in range(55,66))>200
    off=Image.open(root/backend/"header-off.png").convert("RGB")
    diff=ImageChops.difference(idle.convert("RGB"),off)
    if backend=="rhi":
        for cx in (69,124,179,229):
            values=[max(p) for p in diff.crop((cx-9,51,cx+10,70)).getdata()]
            assert sum(v>8 for v in values)>100 and sum(v>20 for v in values)>25,(cx,max(values))
    assert idle.crop((216,30,260,90)).tobytes()!=selected.crop((216,30,260,90)).tobytes()
print("HEADER_HASH_PIXELS_PASS red/cube/flame rims and dark face; selected actual Soul")
