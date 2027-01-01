"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1700x1300
headless output; never point this fixture at an operator desktop.
"""
import json
import math
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_PX3_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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
    send(5, 1, u(millis(), round(x), round(y), 1700, 1300))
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


def latest(marker):
    with open(log_path, encoding="utf-8") as file:
        rows = [json.loads(line.split(marker, 1)[1]) for line in file if marker in line]
    return rows[-1] if rows else None


def wait_state(description, predicate):
    for _ in range(35):
        state = latest("ANTENNA_POINTER_STATE")
        if state and predicate(state):
            print("PX3_POINTER", description, state, flush=True)
            return state
        time.sleep(.15)
    raise AssertionError(f"{description}: {latest('ANTENNA_POINTER_STATE')}")


ready = latest("ANTENNA_POINTER_READY")
assert ready["workspaceArt"]
x, y, sc = ready["mouth"]["x"], ready["mouth"]["y"], ready["scale"]
sx, sy = ready["seat"]["x"], ready["seat"]["y"]
assert abs(sy-y) < .02 and abs(sx-x) < .02, ready
# Actual fixed port click unlocks; actual moving collar click must lock.
state = wait_state("initial locked", lambda d: d["locked"] and d["seated"]
    and d["telescope"] == "unavailable" and d["pivot"] == "unavailable"
    and d["telescopeInk"] == "#d16041" and d["collarInk"] == "#f2be4e")
angle = math.radians(state["sweep"])
hx, hy=ready["hinge"]["x"],ready["hinge"]["y"]
distance = (55-20)*1.12*sc
motion(hx+math.sin(angle)*distance, hy-math.cos(angle)*distance)
wait_state("locked upper hover remains unavailable", lambda d: d["telescope"] == "unavailable-hover" and d["hoverRole"] == 2)
motion(x+3*sc, y)
wait_state("collar orange hover", lambda d: d["collar"] == "hover" and d["hoverRole"] == 1 and d["collarInk"] == "#ed981a")
button(273,1)
wait_state("collar magenta press", lambda d: d["collar"] == "engaged" and d["pressRole"] == 1 and d["collarInk"] == "#c74ec7")
button(273,0)
wait_state("right-click unlocked seated collar", lambda d: not d["locked"] and d["seated"] and d["telescope"] == "ready" and d["pivot"] == "ready")
click(x-2*sc, y, 272)
wait_state("left-click moving collar locked", lambda d: d["locked"] and d["seated"])
click(x+3*sc, y, 273)
state = wait_state("unlock before mast drag", lambda d: not d["locked"] and d["seated"])
angle=math.radians(state["sweep"])
hx, hy=ready["hinge"]["x"],ready["hinge"]["y"]
# Grip on the upper telescope, then drag in its actual axial direction.
distance = (55-20)*1.12*sc
tx, ty = hx+math.sin(angle)*distance, hy-math.cos(angle)*distance
stroke = max(29, 13*1.12*sc)
motion(tx,ty)
wait_state("upper orange hover", lambda d: d["telescope"] == "hover" and d["pivot"] == "ready")
button(272,1)
wait_state("upper magenta press", lambda d: d["telescope"] == "engaged" and d["pivot"] == "ready" and d["telescopeInk"] == "#c74ec7" and d["pivotInk"] == "#f2be4e")
for step in range(1,6):
    motion(tx+math.sin(angle)*stroke*step/5, ty-math.cos(angle)*stroke*step/5)
wait_state("upper magenta drag", lambda d: d["telescope"] == "engaged")
button(272,0)
state = wait_state("physical upper mast extended", lambda d: d["raised"] and d["seated"])
# Lower grip rotates the elbow rather than changing the telescope's length.
distance = (55-44)*1.12*sc
tx, ty = hx+math.sin(angle)*distance, hy-math.cos(angle)*distance
motion(tx,ty)
wait_state("lower orange hover", lambda d: d["pivot"] == "hover" and d["telescope"] == "ready")
button(272,1)
wait_state("lower magenta press", lambda d: d["pivot"] == "engaged" and d["telescope"] == "ready" and d["pivotInk"] == "#c74ec7" and d["telescopeInk"] == "#f2be4e")
for step in range(1,6):
    motion(tx+16*sc*step/5,ty)
wait_state("lower magenta drag", lambda d: d["pivot"] == "engaged")
button(272,0)
wait_state("physical lower mast aimed", lambda d: abs(d["sweep"]-state["sweep"]) > 10 and d["raised"])
# Eject follows the left-facing normal, then the same nose enters
# horizontally onto the exact contact and re-locks without changing mast aim.
click(x+3*sc,y,273)
released=wait_state("physical collar eject leftwards",lambda d:not d["seated"] and d["looseNose"])
assert released["looseNose"]["x"]<x-5*sc
nx,ny=released["looseNose"]["x"]-2*sc,released["looseNose"]["y"]
motion(nx,ny)
button(272,1)
for step in range(1,6):
    motion(nx+(x-2*sc-nx)*step/5,ny+(y-ny)*step/5)
button(272,0)
wait_state("physical horizontal re-seat locks",lambda d:d["locked"] and d["seated"])
send(5,8)
s.close()
print("PX3_ANTENNA_NATIVE_POINTER_PASS", flush=True)
