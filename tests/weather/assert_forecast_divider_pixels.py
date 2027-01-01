#!/usr/bin/env python3
"""Actual native screenshot regression: five hourly and two aligned daily dividers."""
from pathlib import Path
from PIL import Image

# Fixture receipts pair each actual mapped divider rectangle with the exact
# screenshot raster size. No stale screen coordinates or relaxed thresholds.
import json
import math
import sys
CASES = {
    "weather-w14-visual-preview.png",
    "weather-w14-compact-preview.png",
    "weather-w17-overview-compact.png",
    "weather-w17-overview-wide.png",
}
ROOT=Path(sys.argv[1]) if len(sys.argv)>1 else Path("/tmp")
receipts=[json.loads(line) for line in
    (ROOT/"weather-forecast-divider-geometry.jsonl").read_text().splitlines()]
assert len(receipts)==len(CASES) and {r["name"] for r in receipts}==CASES, receipts

def cyan(rgb):
    r,g,b=rgb[:3]
    return g > r+15 and b > r+15

def magenta(rgb):
    r,g,b=rgb[:3]
    return r > g+25 and b > g+25

def line(im, rect, test):
    x,y,w,h=(rect[k] for k in ("x","y","width","height"))
    assert all(math.isfinite(v) for v in (x,y,w,h))
    assert 2<=w<=4 and h>=20 and 0<=x<x+w<=im.width and 0<=y<y+h<=im.height, rect
    # Ignore only the two antialiased endpoint pixels. A genuine missing
    # divider still fails against its own known QML allocation.
    y0,y1=math.ceil(y)+1,math.floor(y+h)-1
    candidates=range(math.ceil(x), math.floor(x+w))
    best=max(candidates,key=lambda col:sum(test(im.getpixel((col,row))) for row in range(y0,y1)))
    hits=sum(test(im.getpixel((best,row))) for row in range(y0,y1))
    assert hits >= (y1-y0)*0.90, (im.filename,rect,best,hits,y1-y0)
    return best

for receipt in receipts:
    filename=receipt["name"]
    with Image.open(ROOT/filename) as image:
        im=image.convert("RGBA")
        im.filename=filename
        assert im.size==(receipt["width"],receipt["height"]), (filename,im.size)
        assert [r["index"] for r in receipt["hour"]]==list(range(1,6))
        assert [r["index"] for r in receipt["day"]]==[1,2]
        hours=[line(im,r,cyan) for r in receipt["hour"]]
        days=[line(im,r,magenta) for r in receipt["day"]]
        assert hours==sorted(set(hours)) and days==sorted(set(days)), (filename,hours,days)
        assert all(abs(days[j]-hours[(j+1)*2-1])<=3 for j in range(2)), (filename,hours,days)
        print(filename, "hours",hours,"days",days,"PASS")

# Current compact Station uses the exact palette for measurement faces and
# the actual two translucent Omnitrix outer-halo bands, never the icon tint.
with Image.open(ROOT/"weather-w14-compact-preview.png") as image:
    im=image.convert("RGB")
    current=im.crop((500,130,875,260))
    pixels=list(current.getdata())
    assert pixels.count((158,206,106))>100,"green wind/AQI face"
    assert pixels.count((237,152,26))>100,"orange humidity face"
    assert pixels.count((22,54,54))>40 and pixels.count((24,29,45))>40,"visible Omnitrix meter halo"
    forecast=list(im.crop((0,295,880,440)).getdata())
    assert forecast.count((91,95,212))>30 and forecast.count((237,152,26))>30,"blue rain and orange humidity faces"
    print("Station actual color/glow/forecast meter pixels PASS")
