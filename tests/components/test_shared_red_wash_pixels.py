"""Actual native rendered button face and retained red rim after remount."""
from PIL import Image
from pathlib import Path
import sys
root=Path(sys.argv[1])
for backend in ("rhi","software"):
    load=lambda n:Image.open(root/backend/(n+".png")).convert("RGBA")
    initial,reopen=load("red-idle"),load("red-reopen")
    assert initial.size==reopen.size==(400,120)
    for i,x in enumerate((24,84,196)):
        idle=initial.getpixel((x,46));again=reopen.getpixel((x,46))
        hover=load("red-hover-"+str(i)).getpixel((x,46))
        pressed=load("red-press-"+str(i)).getpixel((x,46))
        assert idle==again and max(idle[:3])<70 and idle[3]==255,(backend,i,idle,again)
        assert hover[0]>180 and hover[1]>130 and hover[2]<120,(backend,hover)
        assert pressed[0]>140 and pressed[1]<140 and pressed[2]<100,(backend,pressed)
    # Real red outline remains illuminated, without replacing face pixels.
    r,g,b,a=initial.getpixel((18,62));assert r>g>b and a>200
    if backend=="rhi":
        assert initial.getpixel((17,62))[3]>0 and initial.getpixel((16,62))[3]>0
    # Explicit special-face design is not converted to ordinary black.
    assert initial.getpixel((301,46))[0]>80 and reopen.getpixel((301,46))[0]>80
print("RED_WASH_PIXELS_PASS three ordinary black faces restored, red rim, deliberate special retained")
