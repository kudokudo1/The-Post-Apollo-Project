from pathlib import Path
from PIL import Image
import sys
out=Path(sys.argv[1])
rows=[]
for mode in ('apply','saved'):
    image=Image.open(out/f'notification-history-sd-{mode}.png').convert('RGBA')
    assert image.size==(43,28),(mode,image.size)
    def white_strip(y):
        return sum(1 for x in range(11,32) if (lambda p:max(p[:3])-min(p[:3])<55 and min(p[:3])>120 and p[3]>0)(image.getpixel((x,y))))
    if mode=="apply":
        assert sum(1 for x in range(2,41) if all(abs(a-b)<6 for a,b in zip(image.getpixel((x,0))[:3],(91,95,212))))>20,"canonical blue Apply border"
    else:
        assert sum(1 for y in range(4,24) for x in range(3,10) if all(abs(a-b)<6 for a,b in zip(image.getpixel((x,y))[:3],(242,190,78))))>50,"canonical yellow Saved fill"
    rows.append([y for y in range(3,25) if white_strip(y)>=8])
assert rows[0] and rows[1] and min(rows[0])>14 and max(rows[1])<14,rows
assert [27-y for y in reversed(rows[0])]==rows[1],rows
print('Actual canonical SD card white strip pixels flip 180 degrees on acknowledged Save: PASS')
