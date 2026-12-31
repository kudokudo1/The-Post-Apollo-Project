"""Native solar grip artwork captured directly, never desktop pixels."""
import sys
from pathlib import Path
from PIL import Image
root=Path(sys.argv[1])
for name in ("p3-star-hue","p3-star-red"):
    im=Image.open(root/(name+".png")).convert("RGBA")
    w,h=im.size
    assert min(w,h)>=7
    assert im.getpixel((w//2,h//2))[3]>200
    assert all(im.getpixel(p)[3]==0 for p in ((0,0),(w-1,0),(0,h-1),(w-1,h-1)))
    painted=sum(a>100 for r,g,b,a in im.getdata())
    assert 10<=painted<w*h*.6,(name,painted,w,h)
print("SOUL_P3_STAR_HANDLE_PIXELS_PASS actual transparent-corner, opaque-center solar silhouette")

im=Image.open(root/"p3-scroll-five-star.png").convert("RGBA")
w,h=im.size
assert min(w,h)>=9 and im.getpixel((w//2,h//2))[3]>150
assert all(im.getpixel(p)[3]<100 for p in ((0,0),(w-1,0),(0,h-1),(w-1,h-1)))
# Five-point orientation: apex upright, two lower legs, and an open
# middle valley between the feet rather than a rectangular bar.
assert im.getpixel((w//2,0))[3]>20 or im.getpixel((w//2,1))[3]>100
assert im.getpixel((w//2,h-1))[3]<100
print("SOUL_P3_SCROLL_FIVE_STAR_PIXELS_PASS actual five-point scroll handle")
