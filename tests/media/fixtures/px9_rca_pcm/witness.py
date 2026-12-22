import struct
import subprocess
from px9_rca_pcm import Receiver

def ff(data, channels, dest):
    flags = ["-f", "s16le", "-ar", "48000", "-ac", str(channels)]
    return subprocess.run(["ffmpeg","-hide_banner","-loglevel","error", *flags,
                           "-i","pipe:0","-f",dest,"pipe:1"], input=data,
                          capture_output=True,check=True).stdout

l=struct.pack("<4h", 1000,-1000,3000,-3000)
r=struct.pack("<4h", -831,2031,4121,-6211)
rx=Receiver()
def seat(channel, cable):
    return rx.attach(channel,cable=cable,source="app-control:empress-out:rca:"+channel,
                     target="optical:rca:"+channel)
a,b=seat("left","white-wire"),seat("right","red-wire")
def hear(left,right):
    wav=ff(rx.render(4,left,right),2,"wav")
    pcm=subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-i","pipe:0","-f","s16le","pipe:1"],
                       input=wav,capture_output=True,check=True).stdout
    return struct.unpack("<8h",pcm)
assert hear((a,l),(b,r))==(1000,-831,-1000,2031,3000,4121,-3000,-6211)
rx.detach("right",b)
assert hear((a,l),(None,r))==(1000,0,-1000,0,3000,0,-3000,0)
assert hear((a,l),(b,r))==(1000,0,-1000,0,3000,0,-3000,0)
c=seat("right","red-wire")
assert hear((a,l),(b,r))==(1000,0,-1000,0,3000,0,-3000,0)
assert hear((a,l),(c,r))==(1000,-831,-1000,2031,3000,4121,-3000,-6211)
try:
    seat("video","yellow-wire")
except ValueError:
    pass
else:
    raise AssertionError("Yellow RCA cannot carry audio")
print("PX9_PCM_STEREO_INDEPENDENT_CHANNELS_PASS")
