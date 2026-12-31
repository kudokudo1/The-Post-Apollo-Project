from pathlib import Path
from PIL import Image
import sys
base=Path(sys.argv[1])
scene=Image.open(base/"perspective-layer.png").convert("RGB")
editor=Image.open(base/"perspective-editor.png").convert("RGB")
def crop(im,x0,y0,x1,y1):
    w,h=im.size
    return list(im.crop((int(w*x0),int(h*y0),int(w*x1),int(h*y1))).getdata())
def wire(p):
    r,g,b=p
    return g>135 and g>r*1.7 and g>b*1.25
def cyan(p):
    r,g,b=p
    return g>40 and b>50 and b>r*1.4 and g>r*1.2
def grey(p):
    r,g,b=p
    return 60<=r<=140 and 60<=g<=140 and abs(r-g)<13 and abs(b-g)<16
a=crop(scene,.42,.39,.58,.58)
assert sum(map(wire,a))>30,"actual Omnitrix box edges missing"
assert sum(map(grey,a))>80,"actual translucent neutral contact face missing"
assert sum(map(cyan,crop(scene,.30,.42,.70,.76)))>35,"actual cyan ground geometry missing"
e=crop(editor,.38,.40,.66,.78)
assert sum(map(wire,e))>60,"actual editor box geometry lost after property/primitive updates"
assert sum(map(cyan,e))>50,"actual editor ground/plane geometry missing"
print("SOUL_PERSPECTIVE_LAYER_PIXELS_PASS")
