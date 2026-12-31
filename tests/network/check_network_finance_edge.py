#!/usr/bin/python3
"""Verify actual compositor screenshot border rows, not just QML margins."""
import sys
from pathlib import Path
from PIL import Image

receipt=next(line for line in Path(sys.argv[1]).read_text().splitlines() if "NETWORK_FINANCE_EDGE_READY " in line)
width,height,finance_x,network_x,frame_w,frame_h,network_top,finance_top=map(int,receipt.split("NETWORK_FINANCE_EDGE_READY ",1)[1].split())
im=Image.open(sys.argv[2]).convert("RGB")
assert im.size==(width,height)
assert network_top==finance_top==9
def edge(left):
    ys=[]
    for fraction in (.25,.5,.75):
        x=left+12+int(frame_w*fraction)
        ys.append(next(y for y in range(70,100) if max(im.getpixel((x,y)))>=120 and max(im.getpixel((x,y)))-min(im.getpixel((x,y)))>=40))
    return ys
f,n=edge(finance_x),edge(network_x)
assert f==n==[79,79,79],(f,n)
print("NETWORK_FINANCE_EDGE_PIXELS_PASS", f,n)
