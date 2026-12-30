"""Assert actual private native workspace sky and RHI rim raster receipts."""
import json,sys
from pathlib import Path
from PIL import Image,ImageChops
out=Path(sys.argv[1]);render_log=Path(sys.argv[2]);rhi_log=Path(sys.argv[3])
def receipt(log,key):
    return next(json.loads(l.split(key,1)[1]) for l in log.read_text().splitlines() if key in l)
def image(name):return Image.open(out/(name+".png")).convert("RGBA")
hole=receipt(render_log,"SOUL_WORKSPACE_SKY_APERTURE ")
x,y,w,h=map(lambda k:round(hole[k]),("x","y","w","h"))
random=image("random-aperture")
assert random.crop((x,y,x+w,y+h)).getchannel("A").getbbox() is None,"no workspace sky inside active artboard"
assert random.getchannel("A").getbbox() is not None
grid=image("workspace-grid");star=image("workspace-random")
assert grid.getpixel((x+w//2,y+h//2))==star.getpixel((x+w//2,y+h//2))==(255,0,0,255)
assert ImageChops.difference(grid.convert("RGB"),star.convert("RGB")).getbbox()
assert ImageChops.difference(image("workspace-fixed").convert("RGB"),image("workspace-live").convert("RGB")).getbbox()
border=receipt(rhi_log,"SOUL_WORKSPACE_BORDER_RECT ")
cx=round(border["x"]+border["w"]/2);top=round(border["y"]);bottom=round(border["y"]+border["h"])-1
rim=image("settings-borders-rhi")
for edge in (top,bottom):
    ink=rim.getpixel((cx,edge))
    assert ink[3]==255 and all(abs(actual-target)<=2 for actual,target in zip(ink[:3],(85,207,202))),ink
halo=rim.getpixel((cx,top-1));under=rim.getpixel((cx,bottom+1))
assert 0<halo[3]<255 and halo[1]>halo[0] and 0<under[3]<255 and under[1]>under[0],(halo,under)
print("SOUL_WORKSPACE_SKY_PIXELS_PASS transparent aperture, exact red art, distinct actual skies, cyan one-pixel rim and underneath RHI glow",halo,under)
