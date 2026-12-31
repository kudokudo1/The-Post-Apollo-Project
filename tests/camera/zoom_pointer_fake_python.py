#!/usr/bin/python3
"""Native fixture only: record exact camera requests, never launch external Zoom."""
import json,os,sys
from pathlib import Path
args=sys.argv[1:]
script=next((i for i,x in enumerate(args) if x.endswith("/scripts/camera/camera_cli.py") or x.endswith("/scripts/camera/ZoomWebHost.py")),None)
if script is None:
    os.execv("/usr/bin/python3",["/usr/bin/python3",*args])
name=Path(args[script]).name
action=args[script+1] if len(args)>script+1 else ""
with open(os.environ["PA_ZOOM_FIXTURE_LOG"],"a",encoding="utf-8") as f:
    f.write(json.dumps([name,action])+"\n")
if name=="camera_cli.py" and action=="status":
    result={"ok":True,"kind":"status","recording":{"recording":False}}
elif name=="camera_cli.py" and action=="zoom-activate":
    result={"ok":True,"kind":"zoom-activate","activation":"WINDOW_FOCUSED","windowVerified":True,"authentication":"UNKNOWN","client":"flatpak","installation":"system"}
elif name=="ZoomWebHost.py" and action=="enter":
    marker=Path(os.environ["PA_ZOOM_FIXTURE_LOG"]+".actor")
    if not marker.exists():
        marker.touch()
        with open(os.environ["PA_ZOOM_FIXTURE_LOG"],"a",encoding="utf-8") as f:f.write(json.dumps(["ZoomWebHost.py","actor-create"])+"\n")
    result={"ok":False,"kind":"zoom-web-enter","error":"FIXTURE_WEB"}
elif name=="ZoomWebHost.py" and action=="hide":
    result={"ok":True,"kind":"zoom-web-hide"}
else:
    result={"ok":False,"error":"UNEXPECTED_FIXTURE_ACTION"}
print(json.dumps(result))

