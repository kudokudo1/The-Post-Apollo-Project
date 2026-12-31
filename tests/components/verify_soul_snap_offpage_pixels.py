from pathlib import Path
from PIL import Image
import sys
out=Path(sys.argv[1])
for name,minimum in (("snap-offpage-circle",100),("snap-offpage-point",1000)):
    image=Image.open(out/(name+".png")).convert("RGBA")
    histogram=image.getchannel("A").histogram()
    assert sum(histogram[1:])>minimum,(name,"offpage guide lines absent")
    assert histogram[0]>100,(name,"outside guide transparency lost")
print("SOUL_SNAP_OFFPAGE_PIXELS_PASS")
preview=Image.open(out/"snap-offpage-anchor-preview.png").convert("RGBA")
committed=Image.open(out/"snap-offpage-anchor-committed.png").convert("RGBA")
assert preview.size==(8,8) and preview.tobytes()==committed.tobytes(),"offpage star changes on commit"
assert preview.getpixel((3,3))==(199,78,199,255),"canonical magenta center"
assert all(preview.getpixel(p)[3]>50 for p in ((3,1),(3,6),(1,3),(6,3))),"four cardinal points"
assert all(preview.getpixel(p)[3]<20 for p in ((1,1),(1,6),(6,1),(6,6))),"concave valleys absent"
print("SOUL_SNAP_OFFPAGE_MAGENTA_STAR_PASS")
