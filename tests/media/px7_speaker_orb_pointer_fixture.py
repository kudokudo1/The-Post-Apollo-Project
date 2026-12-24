"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1900x1600
headless output; never point this fixture at an operator desktop.
"""
import json
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_PX7_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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
        state = latest("SPEAKER_ORB_STATE")
        if state and predicate(state):
            print("PX7_POINTER", description, state, flush=True)
            return state
        time.sleep(.15)
    raise AssertionError(f"{description}: {latest('SPEAKER_ORB_STATE')}")


ready=latest("SPEAKER_ORB_READY")
x,y=ready["speaker"]["x"],ready["speaker"]["y"]
click(x,y,273)
s1=wait_state("first right",lambda d:d.get("face")=="output" and not d.get("motion") and not d["requested"])
click(x,y,273)
s2=wait_state("second right",lambda d:d.get("face")=="disc" and not d.get("motion") and not d["requested"])
cx,cy=s2["center"]["x"],s2["center"]["y"]
r=s2["radius"]
# Drag along outer rim, outside the visible media face.
drag(cx+r*.84,cy-r*.23,-r*.54,-r*.5)
wait_state("orb can move after dismiss",lambda d:not d.get("motion") and d.get("pose") and d["pose"]!=s2["pose"])
# Two presses while glass is raised must cancel the pending request, not
# unexpectedly turn the orb after the glass becomes available.
closed=latest("SPEAKER_ORB_STATE")
click(closed["cap"]["x"],closed["cap"]["y"],274)
raised=wait_state("raised glass",lambda d:d.get("lid") and d.get("glass") and not d.get("motion"))
click(x,y,273)
wait_state("speaker request queued while lid raised",lambda d:d.get("lid") and d["requested"])
time.sleep(.65)
click(x,y,273)
wait_state("second right cancels unaccepted speaker request",lambda d:d.get("lid") and not d["requested"])
raised=latest("SPEAKER_ORB_STATE")
click(raised["cap"]["x"],raised["cap"]["y"],274)
rest=wait_state("closed glass keeps prior face and remains enabled",lambda d:not d.get("lid") and d.get("glass") and not d.get("motion") and not d["requested"] and d.get("face")==closed["face"] and d.get("enabled"))
assert rest["recordMode"] and not rest["syntheticCapture"] and rest["device"]=="" and not rest["muted"]
cx,cy=rest["center"]["x"],rest["center"]["y"]
r=rest["radius"]
drag(cx-r*.84,cy+r*.23,r*.54,r*.5)
locked=wait_state("idle record-mode roll succeeds and synthetic active owner arms",lambda d:d.get("syntheticCapture") and d.get("capturePhase")=="recording" and d.get("pose")!=rest["pose"] and not d.get("motion"))
start=len(samples("SPEAKER_ORB_STATE"))
drag(cx+r*.84,cy-r*.23,-r*.54,-r*.5)
time.sleep(1)
assert any(d.get("rolling") and d.get("pose")!=locked["pose"] for d in samples("SPEAKER_ORB_STATE")[start:]), "active-capture pointer never acquired orb"
locked2=wait_state("active capture still denies settled rotation",lambda d:d.get("syntheticCapture") and not d.get("motion") and d.get("pose")==locked["pose"])
assert locked2["recordMode"] and locked2["capturePhase"]=="recording" and not locked2["muted"] and locked2["device"]==""
print("PX7_SPEAKER_ORB_NATIVE_PASS",flush=True)
send(5,8);s.close()
