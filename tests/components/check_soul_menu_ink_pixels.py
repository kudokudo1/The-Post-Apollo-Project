"""Actual native label captures, not re-rendered mock text."""
from pathlib import Path
from PIL import Image
import sys
root=Path(sys.argv[1]);backend=sys.argv[2] if len(sys.argv)>2 else "rhi"
def read(n):return Image.open(root/(n+".png")).convert("RGBA")
def bbox(im,threshold=0):return im.getchannel("A").point(lambda a:255 if a>threshold else 0).getbbox()
def centroid(im):
    a=im.getchannel("A");total=sx=sy=0
    for y in range(im.height):
        for x in range(im.width):
            w=a.getpixel((x,y));total+=w;sx+=x*w;sy+=y*w
    return sx/total,sy/total,total
face=read("soul-paper-color-face");glow=read("soul-paper-color-glow")
assert face.size==glow.size
f=bbox(face);g=bbox(glow);assert f and g and f[0]>=15 and f[2]<=face.width and g[0]>=max(0,f[0]-12) and g[2]<=min(face.width,f[2]+12),(f,g)
fc,gc=centroid(face),centroid(glow)
assert abs(fc[0]-gc[0])<3 and abs(fc[1]-gc[1])<3,(fc,gc)
if backend=="rhi":assert gc[2]>fc[2]*1.08 and g[0]<f[0] and g[2]>f[2],(f,g,fc,gc)
# Check real hue witnesses, tolerating Qt subpixel raster/halo blending.
def hues(im):
    p=[(r,g,b) for r,g,b,a in im.getdata() if a>105]
    return {"red":sum(r>g+35 and r>b+35 for r,g,b in p),"green":sum(g>r+20 and g>b+35 for r,g,b in p),"blue":sum(b>r+35 and b>g+35 for r,g,b in p),"cyan":sum(g>r+20 and b>r+20 for r,g,b in p),"magenta":sum(r>g+25 and b>g+25 for r,g,b in p),"yellow":sum(r>b+45 and g>b+35 for r,g,b in p),"white":sum(min(r,g,b)>185 for r,g,b in p)}
for filename,required in (("soul-paper-color-face",("red","yellow","green","cyan","magenta")),("soul-basic-color-glow",("red","yellow","green","cyan","magenta")),("soul-rgb-glow",("red","green","blue")),("soul-cmyk-choice-glow",("cyan","magenta","yellow","white")),("soul-cmyk-summary-glow",("cyan","magenta","yellow","white")),("soul-timelapse-off",("red",)),("soul-timelapse-on",("green",))):
    hits=hues(read(filename));assert all(hits[k]>1 for k in required),(filename,hits)
print("SOUL_MENU_INK_PIXELS_PASS",f,g,fc,gc)
