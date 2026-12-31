#!/usr/bin/python3
"""Verify the actual native satellite alpha changes during pending pulse."""
from PIL import Image
from pathlib import Path
import sys
p=Path(sys.argv[1])
hi=Image.open(p/"satellite-pending-high.png").convert("RGBA")
lo=Image.open(p/"satellite-pending-low.png").convert("RGBA")
assert hi.size==lo.size
high=sum(hi.getchannel("A").getdata())
low=sum(lo.getchannel("A").getdata())
assert high>0 and low>0 and low<high*.80,(high,low)
print("NETWORK_CONNECT_SATELLITE_PIXELS_PASS",high,low)

medium=Image.open(p/"satellite-medium-button.png").convert("RGBA")
strong=Image.open(p/"satellite-strong-button.png").convert("RGBA")
assert medium.size==strong.size,(medium.size,strong.size)
def counts(im):
    pix=im.crop((2,2,im.width-2,im.height-2)).getdata()
    cyan=sum(g>r+20 and b>r+20 for r,g,b,a in pix if a>0)
    magenta=sum(r>g+25 and b>g+25 for r,g,b,a in pix if a>0)
    return cyan,magenta
m=counts(medium);s=counts(strong)
assert m[0]>m[1] and s[1]>m[1]+10,(m,s)
print("NETWORK_FIXED_TIER_COLOR_PIXELS_PASS",medium.size,m,s)


idle=Image.open(p/"satellite-disconnect-idle.png").convert("RGBA")
hover=Image.open(p/"satellite-disconnect-hover.png").convert("RGBA")
assert idle.size==hover.size==medium.size,(idle.size,hover.size,medium.size)
# Compare actual semantic palette pixels, not broadly red-looking colors:
# a yellow hover face intentionally changes the old dark-backdrop antialiasing.
def near_count(im, rgb, inset=0):
    region=im.crop((inset,inset,im.width-inset,im.height-inset))
    return sum(a>0 and all(abs(v-c)<=12 for v,c in zip((r,g,b),rgb))
               for r,g,b,a in region.getdata())

red=(209,96,65); orange=(237,152,26); magenta=(199,78,199); yellow=(242,190,78)
assert near_count(hover,red)>near_count(idle,red)+50
assert near_count(hover,red,3)>=3 # actual interior satellite ink, not only the rim
assert near_count(hover,yellow)>.65*hover.width*hover.height
connect_hover=Image.open(p/"network-connect-hover.png").convert("RGBA")
assert connect_hover.size==hover.size
assert near_count(connect_hover,orange)>100 and near_count(connect_hover,orange,3)>5
assert near_count(connect_hover,yellow)>.65*connect_hover.width*connect_hover.height
print("NETWORK_SATELLITE_HOVER_PALETTE_PIXELS_PASS")

# Full row face includes the actual expanded information, not just a yellow title.
for filename, ink in (("network-row-hover.png",orange),("network-row-selected.png",magenta)):
    row=Image.open(p/filename).convert("RGBA")
    assert near_count(row,yellow)>.45*row.width*row.height, filename
    assert near_count(row,ink)>100 and near_count(row,ink,3)>70, filename
    if ink==magenta:
        assert row.height>42
print("NETWORK_FULL_ROW_PALETTE_PIXELS_PASS")

# Actual managed heading, same face and placement across dynamic signal tiers.
# In particular the white slash and hyphen must NOT introduce a cyan halo.
heading_orange=Image.open(p/"network-heading-orange.png").convert("RGBA")
heading_magenta=Image.open(p/"network-heading-magenta.png").convert("RGBA")
assert heading_orange.size==heading_magenta.size

def heading_counts(im):
    pixels=list(im.getdata())
    white={i for i,(r,g,b,a) in enumerate(pixels) if a>200 and min(r,g,b)>235}
    orange_halo=sum(12<a<205 and r>g+15 and g>b+10 for r,g,b,a in pixels)
    magenta_halo=sum(12<a<205 and r>g+15 and b>g+15 for r,g,b,a in pixels)
    return white,orange_halo,magenta_halo
hw1,ho1,hm1=heading_counts(heading_orange)
hw2,ho2,hm2=heading_counts(heading_magenta)
assert len(hw1 & hw2)>0, (len(hw1),len(hw2))
assert ho1>100 and hm2>100 and ho1>hm1*10 and hm2>ho2*10,(ho1,hm1,ho2,hm2)
if len(sys.argv)>2 and sys.argv[2]=="rhi":
    assert min(ho1,hm2)>1000,"actual sampled halo pixels, not only face antialiasing"
print("NETWORK_HEADING_SIGNAL_HASH_PIXELS_PASS",len(hw1 & hw2),ho1,hm2)
