"""Positive integration witness only for the disposable synthetic SwayPX fixture.

Never points at SWAYSOCK; refuses a non-private path, non-synthetic tablet or
non-headless two-output setup. The temporary wlroots test device deliberately
has no libinput calibration matrix, so this qualifies map/rollback, not
physical matrix application.
"""
import argparse
from pathlib import Path
import socket
import sys
import time
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"services/input"))
import TabletMappingGuardian as g
from SwayTabletMappingTransport import Transport

class Choice:
    def __init__(self,value):self.value=value
    def wait(self,deadline):return self.value

def main():
    args=argparse.ArgumentParser()
    args.add_argument("private_socket")
    path=Path(args.parse_args().private_socket).resolve()
    if not str(path).startswith("/tmp/pa-tablet-synthetic.") or not path.name.startswith("sway-ipc.") or not path.is_socket():
        raise SystemExit("Private disposable fixture socket required")
    with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as s:
        s.connect(str(path));t=Transport(s)
        a=t.read("0:0:PA_Synthetic_Tablet",time.monotonic()+2)
        assert {o.name for o in a.outputs}=={"HEADLESS-1","HEADLESS-2"}
        assert a.device.mapping==g.Mapping("output","HEADLESS-1") and a.device.matrix is None
        notifications=[]
        result=g.Guardian(t).run(a,g.Mapping("output","HEADLESS-2"),None,Choice("revert"),notifications.append)
        assert result.state=="reverted" and notifications[0].state=="previewing"
        b=t.read(a.device.identifier,time.monotonic()+2)
        assert b.device.mapping==a.device.mapping and b.device.generation>a.device.generation
        output=next(o for o in b.outputs if o.name=="HEADLESS-2")
        x,y,w,h=output.rect;region=g.Mapping("region",region=(x+20,y+20,min(500,w-20),min(400,h-20)))
        result=g.Guardian(t).run(b,region,None,Choice("keep"),notifications.append)
        assert result.state=="kept"
        c=t.read(a.device.identifier,time.monotonic()+2);assert c.device.mapping==region
        assert g.Guardian(t).run(c,a.device.mapping,None,Choice("keep"),notifications.append).state=="kept"
        assert t.read(a.device.identifier,time.monotonic()+2).device.mapping==a.device.mapping
    print("TABLET_NATIVE_SYNTHETIC_MAPPING_PASS")
if __name__=="__main__":main()
