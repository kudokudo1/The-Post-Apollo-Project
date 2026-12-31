"""Actual installed P2 brush and caption face alignment with local HASH disabled/enabled."""
from pathlib import Path
import sys
from PIL import Image
out=Path(sys.argv[1])
on=Image.open(out/'soul-brush-choice-with-halo.png').convert('RGB')
off=Image.open(out/'soul-brush-choice-no-halo.png').convert('RGB')
assert on.size==off.size
assert on.width>=120
changed=sum(a!=b for a,b in zip(on.getdata(),off.getdata()))
if len(sys.argv)>2 and sys.argv[2]=='software':
    assert changed==0, ('software crisp fallback differs',changed)
else:
    assert changed>=100, ('HASH not rendered',changed)
def face(im,left,right):
    pts=[]
    for y in range(2,im.height-2):
        for x in range(left,right):
            r,g,b=im.getpixel((x,y))
            if g>125 and b>110 and g>r+35:pts.append((x,y))
    assert len(pts)>10
    return (min(x for x,y in pts),min(y for x,y in pts),max(x for x,y in pts),max(y for x,y in pts)),len(pts)
for left,right in [(3,int(on.width*.46)-2),(int(on.width*.46),on.width-5)]:
    a,na=face(on,left,right);b,nb=face(off,left,right)
    assert all(abs(x-y)<=1 for x,y in zip(a,b)),(a,b,'detached brush or text')
    assert .8<=na/nb<=1.35,(na,nb,'duplicate/lost crisp face')
print('SOUL_BRUSH_HASH_PIXELS_PASS',changed)
