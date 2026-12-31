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
