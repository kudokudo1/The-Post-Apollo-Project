#!/usr/bin/python3
"""Exact dock recycle glyph and single-source radio artwork, native pixels."""
from pathlib import Path
from PIL import Image
import sys
p=Path(sys.argv[1])
def read(name):
    return Image.open(p/(name+".png")).convert("RGBA")
glyph=read("trash-face");dock=read("trash-dock-reference")
assert glyph.size==dock.size and glyph.tobytes()==dock.tobytes(),(glyph.size,dock.size)
assert sum(glyph.getchannel("A").getdata())>12000,"full canonical glyph, not ellipsis"
button=read("trash-button")
assert button.size==(28,28),button.size
hover=read("trash-hover");press=read("trash-press")
assert hover.size==press.size==button.size
def colored_count(im,channel):
    return sum(c[channel]>100 and all(c[channel]>c[j]*1.25 for j in range(3) if j!=channel) for c in im.crop((5,5,23,23)).getdata())
assert colored_count(button,1)>20, "actual green glyph"
assert colored_count(hover,0)>20, "actual red hover glyph"
assert max(button.getpixel((4,4))[:3])<100, "dark idle face"
assert hover.tobytes()!=press.tobytes()
# Isolate the actual sampled glyph HASH from the independently colored rim
# and face. On yellow hover red light reduces the green channel relative to red.
if len(sys.argv)>2 and sys.argv[2]=="rhi":
    for on,off,channel in ((button,read("trash-off"),1),(hover,read("trash-hover-off"),0)):
        deltas=[tuple(x-y for x,y in zip(on.getpixel((i,j)),off.getpixel((i,j))))
                for i in range(5,23) for j in range(5,23)]
        assert sum(d[channel]-d[1-channel]>8 for d in deltas)>15, (channel,deltas)


def ink_points(im):
    return [(x,y) for y in range(im.height) for x in range(im.width)
            if (lambda c:c[3]>100 and min(c[:3])>170 and max(c[:3])-min(c[:3])<70)(im.getpixel((x,y)))]
for label,face_name in [("radio-off-button","radio-off-face"),("radio-off-after-toggle","radio-off-face-after-toggle")]:
    face=read(face_name);full=read(label)
    assert full.size==(86,28) and face.width<full.width and face.height<=full.height
    left=(full.width-face.width)//2;top=(full.height-face.height)//2
    actual=ink_points(full);source=ink_points(face)
    assert len(actual)>0 and len(source)>0
    # Anti-aliasing over hover yellow can alter marginal pixel counts, but
    # never admit a second full crisp source or white ink outside its row.
    assert len(actual)<len(source)*2+4,(label,len(actual),len(source))
    assert all(left-1<=x<left+face.width+1 and top-1<=y<top+face.height+1 for x,y in actual),(label,actual)
print("NETWORK_CONTROL_ICONS_PIXELS_PASS",glyph.size,sum(glyph.getchannel("A").getdata()))
