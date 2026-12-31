"""Actual rendered guide Canvas is translucent except real stroke geometry."""
from pathlib import Path
from PIL import Image, ImageChops
import sys
out=Path(sys.argv[1])
guides={}
for name,minimum in (("snap-circle-center",250),("snap-circle-radius",250),("snap-arc-preview",100),("snap-five-point-preview",1000)):
    image=Image.open(out/(name+".png")).convert("RGBA")
    alpha=image.getchannel("A")
    histogram=alpha.histogram()
    assert sum(histogram[1:])>minimum,(name,"guide lines absent; only anchor dots")
    assert histogram[0]>1000,(name,"transparency lost")
    guides[name]=alpha
assert ImageChops.difference(guides["snap-circle-center"],guides["snap-circle-radius"]).getbbox() is not None
print("SOUL_SNAP_PREVIEW_PIXELS_PASS")

def magenta_mask(image):
    return {(x,y) for y in range(image.height) for x in range(image.width)
            if (lambda r,g,b,a: a>50 and r>100 and b>100 and g<r*.8 and abs(r-b)<70)(*image.getpixel((x,y)))}
def clusters(mask):
    todo=set(mask)
    while todo:
        seed=todo.pop();group={seed};edge=[seed]
        while edge:
            x,y=edge.pop()
            for p in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
                if p in todo:todo.remove(p);group.add(p);edge.append(p)
        yield group
def star(group):
    x0=min(x for x,y in group);x1=max(x for x,y in group)
    y0=min(y for x,y in group);y1=max(y for x,y in group)
    assert 5<=x1-x0+1<=9 and 5<=y1-y0+1<=9,group
    assert all(p not in group for p in ((x0,y0),(x0,y1),(x1,y0),(x1,y1))),"star valleys filled"
    assert len(group)<(x1-x0+1)*(y1-y0+1)*.8,"not a concave solar core"
    assert ((x0+x1)//2,(y0+y1)//2) in group,"anchor center missing"
for name,n in (("snap-circle-center",1),("snap-circle-radius",2),("snap-circle-committed",2)):
    image=Image.open(out/(name+".png")).convert("RGBA")
    groups=list(clusters(magenta_mask(image)))
    assert len(groups)==n,(name,len(groups))
    for group in groups:star(group)
    if name=="snap-circle-committed":
        assert sum(a>30 and g>130 and b>130 and r<120 for r,g,b,a in image.getdata())>100,"committed cyan lines lost"
    else:
        assert sum(a>30 and r>150 and 65<g<180 and b<100 for r,g,b,a in image.getdata())>100,"calibration orange lines lost"
print("SOUL_SNAP_MAGENTA_ANCHORS_PASS")
