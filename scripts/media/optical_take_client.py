"""Client for the exact, optional Recorder disc lease on the Optical owner."""
import json
from pathlib import Path
import sys

from media_controller_cli import send
from media_controller_server import default_socket

if __name__ == "__main__":
    try:
        peer, request = sys.argv[1:]
        obj = json.loads(request)
        if not isinstance(obj, dict):
            raise ValueError("Expected one recorder disc action")
        reply = send(default_socket().with_name("owned-optical.sock"),
                     "optical_take", obj, owner_peer=peer, timeout=120 if obj.get("action") == "write-cdr" else 5)
    except (OSError, ValueError, RuntimeError):
        reply = {"ok": False, "error":{"message":"EXACT OPTICAL OWNER UNAVAILABLE"}}
    print(json.dumps(reply, ensure_ascii=True))
    sys.exit(0 if reply.get("ok") else 1)
