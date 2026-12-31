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
def red_count(im):
    return sum(r>g+60 and r>b+40 and g<b+50 for r,g,b,a in im.crop((2,2,im.width-2,im.height-2)).getdata() if a>0)
assert red_count(hover)>red_count(idle)+20,(red_count(idle),red_count(hover))
print("NETWORK_DISCONNECT_RED_HOVER_PIXELS_PASS",idle.size,red_count(idle),red_count(hover))
