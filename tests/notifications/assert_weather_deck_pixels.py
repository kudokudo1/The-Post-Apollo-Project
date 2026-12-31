#!/usr/bin/env python3
"""Witness actual rendered artwork zones, not merely QLabel geometry."""
import sys
from pathlib import Path
from PIL import Image
import xml.etree.ElementTree as ET
import itertools

def counts(path, bounds, predicate):
    im=Image.open(path).convert("RGB")
    x0,y0,x1,y1=bounds
    return sum(1 for r,g,b in im.crop((x0,y0,x1,y1)).getdata() if predicate(r,g,b))
def blue(r,g,b): return b>100 and b>r*1.24 and b>g*1.02
def green(r,g,b): return g>110 and g>r*1.17 and g>b*1.35
def warm(r,g,b): return r>120 and g>80 and r>b*1.4 and g>b*1.25
out=Path(sys.argv[1])
root=Path(__file__).resolve().parents[2]
art=ET.parse(root/"BUILD/assets/weather/w1-candidates/wind.svg")
glyph=next(e for e in art.iter() if e.get("id")=="original-glyph-1")
assert glyph.get("fill").lower()=="#80db46", "recovered wind glyph itself must remain unchanged"

for name in ("weather-hub-normal.png","weather-hub-compact.png","weather-hub-compact-24h.png"):
    im=Image.open(out/name);w,h=im.size
    assert counts(out/name,(0,0,min(72,w),88),blue)>30,name
    assert counts(out/name,(w-88,0,w,88),warm)>6,name
    assert counts(out/name,(0,88,min(72,w),h),green)>20,name
    def aqi_moderate_ink(r,g,b): return abs(r-242)<=15 and abs(g-190)<=15 and abs(b-78)<=15
    def unit_green(r,g,b): return abs(r-158)<=15 and abs(g-206)<=15 and abs(b-106)<=15
    def gas_red(r,g,b): return abs(r-209)<=15 and abs(g-96)<=15 and abs(b-65)<=15
    def data_cyan(r,g,b): return abs(r-85)<=15 and abs(g-207)<=15 and abs(b-202)<=15
    assert counts(out/name,(9,100,130,124),blue)>8,(name,"blue next probability label")
    assert counts(out/name,(15,141,110,165),warm)>8,(name,"orange humidity label")
    assert counts(out/name,(18,181,68,205),unit_green)>6,(name,"green wind label")
    assert counts(out/name,(0,328,40,380),unit_green)>6,(name,"green PM label")
    assert counts(out/name,(68,328,118,380),data_cyan)>8,(name,"cyan PM concentration")
    assert counts(out/name,(75,251,145,301),unit_green)>10,(name,"green AQI number")
    assert counts(out/name,(25,299,160,330),aqi_moderate_ink)>5,(name,"actual AQI status unchanged")
    assert counts(out/name,(int(w*.56),271,int(w*.76),380),gas_red)>10,(name,"red gas labels")
    assert counts(out/name,(int(w*.65),271,int(w*.88),380),data_cyan)>10,(name,"cyan gas readings")
    # Particulate size digits share the green PM color, not cyan concentration.
    assert counts(out/name,(22,328,51,380),unit_green)>8,(name,"green PM size digits")
    # Real PM underline is continuous across both colored label fragments.
    bright=im.convert("RGB")
    underline=[]
    for y in range(327,min(383,h)):
        xs=[x for x in range(0,min(55,w)) if all(abs(a-b)<=8 for a,b in zip(bright.getpixel((x,y)),(220,243,250)))]
        run=max((len(list(g)) for _,g in itertools.groupby(enumerate(xs),lambda z:z[0]-z[1])),default=0)
        if run>=38:underline.append(y)
    assert len(underline)>=2,(name,"joined PM label underlines")
    assert counts(out/name,(115,327,min(175,w),380),unit_green)>6,(name,"green unit lettering")
    assert counts(out/name,(0,181,17,205),lambda r,g,b:abs(r-220)<15 and abs(g-243)<15 and abs(b-250)<15)>3,(name,"white direction arrow pixels")
    # Six actual distinct lower panels, each with its own warm forecast
    # temperature text. Their strip sits immediately above the receipt footer.
    for i in range(6):
        x0=(i*w)//6;x1=((i+1)*w)//6
        assert counts(out/name,(x0,h-110,x1,h-25),warm)>8,(name,i)
    for i,ink in [(0,(85,207,202)),(2,(237,152,26)),(3,(209,96,65))]:
        x0=(i*w)//6;x1=((i+1)*w)//6
        # Tiny AQI status at bottom of only matched cards. Actual rendered
        # color, not merely item property; allow antialiasing.
        def near(r,g,b): return all(abs(a-v)<=20 for a,v in zip((r,g,b),ink))
        assert counts(out/name,(x0,h-58,x1,h-25),near)>3,(name,i,"AQI pixels")
for name in ("weather-popup-normal.png","weather-aqi-popup.png"):
    im=Image.open(out/name);w,h=im.size
    assert w>=400
    assert counts(out/name,(0,h//3,w,h-20),green)>15,name
    if name=="weather-popup-normal.png":
        assert counts(out/name,(0,100,130,205),blue)>30,name
        assert counts(out/name,(w-190,105,w-12,205),warm)>6,name
        assert counts(out/name,(72,190,180,211),blue)>8,(name,"blue next chance")
        assert counts(out/name,(88,228,180,248),warm)>8,(name,"orange humidity")
        assert counts(out/name,(87,268,145,287),unit_green)>5,(name,"green WIND")
        assert counts(out/name,(70,398,110,441),unit_green)>5,(name,"green PM")
        assert counts(out/name,(138,398,175,441),data_cyan)>5,(name,"cyan PM data")
        assert counts(out/name,(266,353,305,442),gas_red)>5,(name,"red gas labels")
        assert counts(out/name,(289,353,330,442),data_cyan)>5,(name,"cyan gas data")
# Actual native meter endpoints: canonical Station orange inside, cyan
# border, with the original transparent two-pixel gap even at 100%.
for value in (0,100):
    im=Image.open(out/f"weather-humidity-{value}.png").convert("RGBA")
    w,h=im.size
    assert h==11 and im.getpixel((0,h//2))==(85,207,202,255), (value,im.getpixel((0,h//2)))
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0,value
    assert im.getpixel((w//2,h//2))==((237,152,26,255) if value==100 else (0,0,0,0)), (value,im.getpixel((w//2,h//2)))
for value in (0,100):
    im=Image.open(out/f"weather-forecast-humidity-{value}.png").convert("RGBA")
    w,h=im.size
    assert h==9 and im.getpixel((0,h//2))==(85,207,202,255),(value,im.size)
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0,value
    assert im.getpixel((w//2,h//2))==((237,152,26,255) if value==100 else (0,0,0,0)),(value,im.getpixel((w//2,h//2)))
for value in (0,100):
    im=Image.open(out/f"weather-next-chance-{value}.png").convert("RGBA")
    w,h=im.size
    assert h==11 and im.getpixel((0,h//2))==(85,207,202,255),(value,im.size)
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0
    assert im.getpixel((w//2,h//2))==((91,95,212,255) if value==100 else (0,0,0,0))
for value in (0,100):
    im=Image.open(out/f"weather-forecast-rain-{value}.png").convert("RGBA")
    w,h=im.size
    assert h==9 and im.getpixel((0,h//2))==(85,207,202,255),(value,im.size)
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0,value
    assert im.getpixel((w//2,h//2))==((91,95,212,255) if value==100 else (0,0,0,0)),(value,im.getpixel((w//2,h//2)))
# A genuine half reading keeps its exact extent and transparent outer gap.
for name,h,ink in [("weather-humidity-50.png",11,(237,152,26,255)),("weather-forecast-humidity-50.png",9,(237,152,26,255)),("weather-forecast-rain-50.png",9,(91,95,212,255))]:
    im=Image.open(out/name).convert("RGBA");w,_=im.size
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0
    assert im.getpixel((max(4,w//4),h//2))==ink,(name,im.getpixel((max(4,w//4),h//2)))
    assert im.getpixel((w-4,h//2))[3]<40,(name,"unfilled distant interior")
for name,ink in [("weather-thermal-cold.png",(85,207,202)),("weather-thermal-hot.png",(255,80,88))]:
    im=Image.open(out/name).convert("RGB");w,h=im.size
    assert counts(out/name,(w//3,h//4,2*w//3,3*h//4),lambda r,g,b:all(abs(x-y)<18 for x,y in zip((r,g,b),ink)))>4,name
for index,height,inset,fill in [(0,5,2,(158,206,106,255)),(1,8,2,(237,152,26,255)),(2,11,3,(199,78,199,255))]:
    im=Image.open(out/f"weather-shared-meter-{index}.png").convert("RGBA")
    w,h=im.size;assert h==height
    assert im.getpixel((0,h//2))==(85,207,202,255)
    assert im.getpixel((1,h//2))[3]==0 and im.getpixel((w-2,h//2))[3]==0
    assert im.getpixel((inset+1,h//2))==((27,6,35,255) if index==0 else fill)
    assert im.getpixel((w-inset-2,h//2))==(fill if index==2 else (27,6,35,255))
print("WEATHER_NOTIFICATION_ACTUAL_PIXELS_PASS")

# The same actual history card, exact immutable data and layout, with only the
# sampled halo disabled. Compare alpha rather than unpremultiplied RGB in
# transparent grabs: a low-alpha colored glow appears bright in raw RGB.
on=Image.open(out/"weather-hub-normal.png").convert("RGBA")
off=Image.open(out/"weather-hub-no-glow.png").convert("RGBA")
assert on.size==off.size
if "--rhi" in sys.argv:
    w,h=on.size
    for y0,y1 in [(0,22),(36,77),(99,124),(140,205),(178,301),(286,380),(h-105,h-10)]:
        # Nearby alpha, not a repeated shifted face or a solid effect rectangle.
        halo=[on.getpixel((x,y))[3] for y in range(y0,min(y1,h)) for x in range(w)
              if off.getpixel((x,y))[3]==0 and on.getpixel((x,y))[3]>0]
        assert len(halo)>15 and max(halo)<200,(y0,y1,len(halo),max(halo,default=0))
    # Qt text antialiases subpixels; adjacent glyph halos can lightly tint
    # edge pixels of a neighboring row. All solid pixels stay within their
    # original ink tolerance and the white notation cores remain exact.
    solid=[(a,b) for a,b in zip(on.getdata(),off.getdata()) if b[3]==255]
    assert sum(max(abs(x-y) for x,y in zip(a,b))<=15 for a,b in solid)/len(solid)>.99
    white=[(a,b) for a,b in solid if b[:3]==(220,243,250)]
    assert len(white)>40 and all(a==b for a,b in white),"white notation face changed"
    print("WEATHER_REPORT_SHARED_HASH_GLOW_RHI_PASS")
else:
    assert on.tobytes()==off.tobytes(),"software fallback must preserve identical glyphs"
    print("WEATHER_REPORT_SOFTWARE_FACE_PASS")
