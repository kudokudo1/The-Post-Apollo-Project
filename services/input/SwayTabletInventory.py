"""Explicit read-only tablet/display inventory; no mapping commands."""
import json
import os
import socket
import sys
import time
# -I excludes script directory; exact sibling imports only.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from SwayTabletMappingTransport import Transport, GET_INPUTS, GET_OUTPUTS, parse_snapshot

def read_inventory(path):
    deadline=time.monotonic()+2
    with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as channel:
        channel.settimeout(2);channel.connect(path)
        t=Transport(channel)
        before=t._call(GET_OUTPUTS,"",deadline)
        devices=t._call(GET_INPUTS,"",deadline)
        after=t._call(GET_OUTPUTS,"",deadline)
        if before!=after or not isinstance(devices,list) or len(devices)>512:
            raise ValueError("unstable inventory")
        outputs=[]
        for o in after:
            if o.get("active") is True:
                outputs.append({"name":str(o.get("name",""))[:128],"generation":o.get("post_apollo_output_generation",0),
                                "rect":o.get("rect"),"transform":o.get("transform")})
        rows=[]
        for d in devices:
            if not isinstance(d,dict) or d.get("type")!="tablet_tool":continue
            ident=d.get("identifier")
            if not isinstance(ident,str) or not 0<len(ident)<=200:continue
            item={"identifier":ident,"name":str(d.get("name","Tablet"))[:128],"verified":False}
            try:
                snap=parse_snapshot(devices,after,ident,t.session)
                item.update(verified=True,incarnation=snap.device.incarnation,generation=snap.device.generation,
                            mapping={"kind":snap.device.mapping.kind,"output":snap.device.mapping.output,"region":snap.device.mapping.region},
                            matrix=snap.device.matrix)
            except ValueError:pass
            rows.append(item)
        return {"version":1,"status":"sampled","devices":rows,"outputs":outputs}
if __name__=="__main__":
    try: result=read_inventory(os.environ["SWAYSOCK"])
    except (KeyError,OSError,ValueError,TimeoutError,TypeError):result={"version":1,"status":"unavailable","devices":[],"outputs":[]}
    print(json.dumps(result,allow_nan=False,separators=(",",":")))
