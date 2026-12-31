#!/usr/bin/env python3
"""Actual native screenshot regression: five hourly and two aligned daily dividers."""
from pathlib import Path
from PIL import Image

# Fixtures generate these controlled, synthetic sizes and explicit row ranges.
# Stay inside each rail: no header, selected outer frame, or card below it.
CASES = {
    "weather-w14-visual-preview.png": (317, 529, 543, 592),
    "weather-w14-compact-preview.png": (324, 431, 476, 525),
    "weather-w17-overview-compact.png": (116, 463, 472, 499),
    "weather-w17-overview-wide.png": (263, 333, 363, 409),
}
def cyan(rgb):
    r,g,b=rgb[:3]
    return g > r+15 and b > r+15

def magenta(rgb):
    r,g,b=rgb[:3]
    return r > g+25 and b > g+25

def line(im, index, y0, y1, test):
    predicted=round(im.width*index/6)
    candidates=range(max(0,predicted-14), min(im.width,predicted+15))
    best=max(candidates, key=lambda x: sum(test(im.getpixel((x,y))) for y in range(y0,y1)))
    hits=sum(test(im.getpixel((best,y))) for y in range(y0,y1))
    assert hits >= (y1-y0)*0.70, (im.filename,index,y0,y1,best,hits)
    return best

for filename,(h0,h1,d0,d1) in CASES.items():
    path=Path("/tmp")/filename
    with Image.open(path) as image:
        im=image.convert("RGBA")
        im.filename=filename
        hours=[line(im,i,h0,h1,cyan) for i in range(1,6)]
        days=[line(im,i,d0,d1,magenta) for i in (2,4)]
        assert all(abs(days[j]-hours[(j+1)*2-1])<=3 for j in range(2)), (filename,hours,days)
        print(filename, "hours",hours,"days",days,"PASS")

# Current compact Station uses the exact palette for measurement faces and
# the actual two translucent Omnitrix outer-halo bands, never the icon tint.
with Image.open("/tmp/weather-w14-compact-preview.png") as image:
    im=image.convert("RGB")
    current=im.crop((500,130,875,260))
    pixels=list(current.getdata())
    assert pixels.count((158,206,106))>100,"green wind/AQI face"
    assert pixels.count((237,152,26))>100,"orange humidity face"
    assert pixels.count((22,54,54))>40 and pixels.count((24,29,45))>40,"visible Omnitrix meter halo"
    forecast=list(im.crop((0,295,880,440)).getdata())
    assert forecast.count((91,95,212))>30 and forecast.count((237,152,26))>30,"blue rain and orange humidity faces"
    print("Station actual color/glow/forecast meter pixels PASS")
