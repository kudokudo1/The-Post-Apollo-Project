"""Decode actual native timelapse MP4s, not mock encoder output."""
import json,subprocess,sys
from pathlib import Path
from PIL import Image
root=Path(sys.argv[1])
def read(name,w,h):
    path=root/name
    probe=json.loads(subprocess.check_output(["ffprobe","-v","error","-show_streams","-of","json",str(path)]))
    assert len(probe["streams"])==1 and probe["streams"][0]["codec_type"]=="video",probe
    v=probe["streams"][0];assert (v["width"],v["height"])==(w,h),v
    raw=subprocess.check_output(["ffmpeg","-v","error","-i",str(path),"-f","rawvideo","-pix_fmt","rgb24","pipe:1"])
    n=w*h*3;assert len(raw)%n==0 and len(raw)//n>=4
    return [Image.frombytes("RGB",(w,h),raw[i:i+n]) for i in range(0,len(raw),n)]
def red(im,p):
    r,g,b=im.getpixel(p);return r>150 and g<100 and b<100
def white(im,p):
    return min(im.getpixel(p))>200
f=read("timelapse-full.mp4",320,240);c=read("timelapse-crop.mp4",320,80)
assert len(f)==len(c)
assert white(f[0],(95,60)) and red(f[1],(95,60)) and white(f[1],(150,60))
assert any(red(i,(150,60)) for i in f[2:]) and red(f[-1],(200,100))
assert white(f[-1],(230,140)) # drawing after explicit stop was never recorded
assert white(c[0],(137,34)) and red(c[1],(137,34)) and red(c[-1],(251,34))
print("SOUL_TIMELAPSE_MP4_DECODE_PASS",len(f),"frames, full and crop exact progression, no audio, stopped edit excluded")
