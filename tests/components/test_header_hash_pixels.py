"""Render assertions on native synthetic header controls."""
import sys
from pathlib import Path
from PIL import Image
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
    assert idle.getpixel((69,60))[0]>220  # close glyph retains white face
    assert idle.crop((216,30,260,90)).tobytes()!=selected.crop((216,30,260,90)).tobytes()
print("HEADER_HASH_PIXELS_PASS red/cube/flame rims and dark face; selected actual Soul")
