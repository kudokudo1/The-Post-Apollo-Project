from pathlib import Path
from PIL import Image
import sys
root=Path(sys.argv[1])
guide=Image.open(root/"soul-perspective-3d.png").convert("RGBA")
w,h=guide.size
assert w>=90 and h>=90
pixels=sum(1 for r,g,b,a in guide.getdata() if a>20 and g>r*1.5 and b>r*1.5)
assert pixels>350,pixels
assert sum(1 for *_,a in guide.getdata() if a==0)>w*h*.15
menu=Image.open(root/"soul-perspective-menu.png").convert("RGBA")
assert menu.width>=220 and menu.height>=300
print("SOUL_PERSPECTIVE3D_ACTUAL_PIXELS_PASS")
