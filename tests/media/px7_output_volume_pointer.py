"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1900x1600
headless output; never point this fixture at an operator desktop.
"""
import json
import math
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_PX7_OUTPUT_POINTER") == "HEADLESS_TEST_ONLY"
log_path = sys.argv[1]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(2)
s.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))


def u(*v):
    return struct.pack("=" + "I" * len(v), *v)


def string(value):
    b = value.encode() + b"\0"
    return u(len(b)) + b + b"\0" * ((-len(b)) % 4)


def send(obj, op, payload=b""):
    s.sendall(u(obj, ((8 + len(payload)) << 16) | op) + payload)


def recv(n):
    b = b""
    while len(b) < n:
        part = s.recv(n - len(b))
        if not part:
            raise RuntimeError("private compositor closed")
        b += part
    return b


# wl_display + wl_registry, then wlr_virtual_pointer_manager_v1.
send(1, 1, u(2))
send(1, 0, u(3))
manager = None
while True:
    obj, header = struct.unpack("=II", recv(8))
    payload = recv((header >> 16) - 8)
    if obj == 2 and header & 65535 == 0:
        name, n = struct.unpack_from("=II", payload)
        interface = payload[8:8 + n - 1].decode()
        if interface == "zwlr_virtual_pointer_manager_v1":
            manager = name
    if obj == 3:
        break
assert manager is not None, "headless Sway virtual pointer manager unavailable"
send(2, 0, u(manager) + string("zwlr_virtual_pointer_manager_v1") + u(1, 4))
send(4, 0, u(0, 5))


def millis():
    return int(time.monotonic() * 1000) & 0xffffffff


def motion(x, y):
    send(5, 1, u(millis(), round(x), round(y), 1900, 1600))
    send(5, 4)
    time.sleep(.12)


def button(code, state):
    send(5, 2, u(millis(), code, state))
    send(5, 4)
    time.sleep(.12)


def click(x, y, code):
    motion(x, y)
    button(code, 1)
    button(code, 0)


def drag(x, y, dx, dy):
    motion(x, y)
    button(272, 1)
    for step in range(1, 6):
        motion(x + dx*step/5, y + dy*step/5)
    button(272, 0)


def samples(marker):
    with open(log_path, encoding="utf-8") as file:
        return [json.loads(line.split(marker, 1)[1]) for line in file if marker in line]


def latest(marker):
    rows=samples(marker)
    return rows[-1] if rows else None


def wait_state(description, predicate):
    for _ in range(35):
        state = latest("PX7_OUTPUT_STATE")
        if state and predicate(state):
            print("PX7_POINTER", description, state, flush=True)
            return state
        time.sleep(.15)
    raise AssertionError(f"{description}: {latest('PX7_OUTPUT_STATE')}")


ready=latest("PX7_OUTPUT_READY")
assert ready["modelWidth"]==int(os.environ["PA_PX7_OUTPUT_WIDTH"]),ready
x,y=ready["speaker"]["x"],ready["speaker"]["y"]
click(x,y,273)
opened=wait_state("output face volume is mounted",lambda d:d.get("face")=="output" and not d.get("motion") and (d.get("x") or {}).get("ready"))
a=opened["x"]; assert a["listCount"]>=1 and a["controlAt"] and a["capClear"] and a["ownerMute"] and opened["muted"]
for group in ("vol","list","title","back","label"):
    points=a[group]
    for pt in points:
        dx,dy=pt["x"]-a["center"]["x"],pt["y"]-a["center"]["y"]
        assert math.hypot(dx,dy)<=a["aperture"]-1.5,(group,pt,a)
        assert abs(dy)>=a["capRadius"]+2.5,(group,pt,a)
    assert max(p["y"] for p in points)>min(p["y"] for p in points),(group,points)
click(a["volPoint"]["x"],a["volPoint"]["y"],272)
changed=wait_state("actual slider updates only recorded playback gain",lambda d:10<d.get("gain",100)<45 and d.get("x") and d["x"]["ownerGain"]==d["gain"] and d["x"]["current"]==d["gain"])
assert changed["muted"] and changed["x"]["ownerMute"] and changed["device"]==opened["device"] and changed["face"]=="output"
click(changed["x"]["backPoint"]["x"],changed["x"]["backPoint"]["y"],272)
wait_state("Back lies outside cap and returns to Disc",lambda d:d.get("face")=="disc" and not d.get("motion") and d["gain"]==changed["gain"])
print("PX7_OUTPUT_VOLUME_NATIVE_PASS",flush=True)
send(5,8);s.close()
