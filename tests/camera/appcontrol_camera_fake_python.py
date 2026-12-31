#!/usr/bin/python3
"""Private fixture camera transport: admit passive status only, never a device."""
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
index = next((i for i, arg in enumerate(args)
              if arg.endswith(("/scripts/camera/camera_cli.py",
                               "/scripts/camera/camera_preview.py",
                               "/scripts/camera/ZoomWebHost.py"))), None)
if index is None:
    os.execv("/usr/bin/python3", ["/usr/bin/python3", *args])
name = Path(args[index]).name
action = args[index + 1] if len(args) > index + 1 else ""
with open(os.environ["PA_CAMERA_ROUTE_LOG"], "a", encoding="utf-8") as receipt:
    receipt.write(json.dumps([name, action]) + "\n")
if name == "camera_cli.py" and action == "status":
    print(json.dumps({"ok": True, "kind": "status", "recording": {"recording": False},
                      "videoDevices": ["/dev/video-pa-fixture"], "ffmpeg": True}))
else:
    print(json.dumps({"ok": False, "error": "UNEXPECTED_FIXTURE_ACTION"}))
    sys.exit(1)
