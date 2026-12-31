"""Actual >512 frame MP4 encoder with bounded generator, no live data."""
import base64
import json
from pathlib import Path
import subprocess
import sys
import tempfile
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/soul"))
import timelapse_video as V

class Stream:
    def __init__(self,count):self.i=0;self.count=count
    def readline(self,_):
        i=self.i;self.i+=1
        if i==self.count:return b'{"end":true}\n'
        assert i<self.count
        rgb=(255,0,0,255) if i<512 else (0,255,0,255)
        raw=base64.b64encode(bytes(rgb)*32*32).decode()
        return (json.dumps({"index":i,"rgba":raw})+"\n").encode()

def main():
    count=540
    meta=V.header({"width":32,"height":32,"fps":12,"count":count,"name":"Synthetic long artwork"})
    with tempfile.TemporaryDirectory() as td:
        path=Path(td)/"long.mp4";ack=[]
        V.receive_encode(Stream(count),meta,path,lambda event,**fields:ack.append((event,fields["index"])))
        assert ack==[("ready",i) for i in range(count+1)]
        probe=json.loads(subprocess.check_output(["ffprobe","-v","error","-count_frames","-show_streams","-of","json",str(path)]))
        assert len(probe["streams"])==1 and int(probe["streams"][0]["nb_read_frames"])==count
        raw=subprocess.check_output(["ffmpeg","-v","error","-i",str(path),"-f","rawvideo","-pix_fmt","rgb24","pipe:1"])
        stride=32*32*3
        assert len(raw)==count*stride and raw[511*stride]>200 and raw[512*stride+1]>200 and raw[-2]>200
        print("SOUL_LONG_MP4_PASS",count,"actual decoded frames; 512 boundary retained, silent fragmented stream")
if __name__=="__main__":main()
