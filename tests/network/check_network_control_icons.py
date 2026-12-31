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
def white_count(im):
    return sum(min(c[:3])>155 and max(c[:3])-min(c[:3])<85 for c in im.crop((5,5,23,23)).getdata())
assert white_count(button)>15, "actual white idle glyph"
# The hover artwork itself must be red, not merely the surrounding rim.
# Capture the native Text separately: same alpha silhouette, different ink.
red=(209,96,65);green=(158,206,106);yellow=(242,190,78)
hover_face=read("trash-hover-face")
assert hover_face.size==glyph.size
def near(pixel,target,tolerance=12):
    return max(abs(pixel[i]-target[i]) for i in range(3))<=tolerance
assert sum(c[3]>100 and near(c,red) for c in hover_face.getdata())>15, "red native glyph pixels"
assert abs(sum(hover_face.getchannel("A").getdata())-sum(glyph.getchannel("A").getdata()))<1000,"same recycle silhouette"
assert sum(near(c,red,20) for c in hover.crop((5,5,23,23)).getdata())>15, "visible red hover glyph"
assert white_count(hover)<5, "no white hover artwork remains"
assert sum(near(button.getpixel((x,0)),green) for x in range(button.width))>=24,"actual green idle rim"
assert sum(near(hover.getpixel((x,0)),red) for x in range(hover.width))>=24,"actual red hover rim"
assert near(hover.getpixel((4,4)),yellow,22), "unchanged standard yellow hover face"
assert max(button.getpixel((4,4))[:3])<100, "dark idle face"
assert hover.tobytes()!=press.tobytes()
# Isolate the actual sampled glyph HASH from the independently colored rim
# and face. Native hover red light reduces the green channel relative to red.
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
