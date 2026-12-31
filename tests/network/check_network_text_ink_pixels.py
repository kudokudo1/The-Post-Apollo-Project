from pathlib import Path
from PIL import Image
import sys
out=Path(sys.argv[1]);rhi=sys.argv[2]=='rhi'
white=(220,243,250);cyan=(85,207,202);orange=(237,152,26)
near=lambda p,t,d=24:all(abs(a-b)<=d for a,b in zip(p[:3],t))
for kind in ('ellipsis','notation'):
    on=Image.open(out/f'network-{kind}.png').convert('RGBA');off=Image.open(out/f'network-{kind}-no-glow.png').convert('RGBA')
    assert on.size==off.size
    w,h=on.size
    marks=[(x,y) for y in range(h) for x in range(w) if (lambda p:p[3]>100 and p[0]>90 and p[1]>165 and p[2]>190 if rhi else p[3]>160 and near(p,white))(off.getpixel((x,y)))]
    assert len(marks)>3,(kind,'actual white punctuation core')
    if kind=='ellipsis':
        assert min(x for x,y in marks)>w*.70,(marks,'literal identity punctuation stayed semantic, only generated ellipsis white')
        assert any(off.getpixel((x,y))[3]>160 and near(off.getpixel((x,y)),orange) for y in range(h) for x in range(w//2)), 'literal user data stays orange'
    if rhi:
        halo=[]
        for x,y in marks:
            for yy in range(max(0,y-4),min(h,y+5)):
                for xx in range(max(0,x-4),min(w,x+5)):
                    p=on.getpixel((xx,yy));q=off.getpixel((xx,yy))
                    if q[3]==0 and p[3]>0 and near(p,cyan,55):halo.append(p)
        assert halo and max(p[3] for p in halo)<200,(kind,'actual cyan sampled hash halo')
    else:assert on.tobytes()==off.tobytes(),(kind,'software preserves exact face')
print('NETWORK_TEXT_INK_PIXELS_PASS',sys.argv[2])
