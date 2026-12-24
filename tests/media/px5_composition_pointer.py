"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 2200x1800
headless output; never point this fixture at an operator desktop.
"""
import json
import math
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_PX5_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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
    send(5, 1, u(millis(), round(x), round(y), 2200, 1800))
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



def latest():
    with open(log_path, encoding="utf-8") as file:
        rows = [json.loads(line.split("PX5_MOVE_STATE",1)[1]) for line in file if "PX5_MOVE_STATE" in line]
    return rows[-1] if rows else None

def wait_state(predicate):
    for _ in range(40):
        state=latest()
        if state and predicate(state): return state
        time.sleep(.2)
    raise AssertionError(latest())

start=wait_state(lambda s:s["enabled"] and s["open"])
x,y=start["point"]
motion(x,y); button(272,1); time.sleep(.7)
motion(x+20,y+20)
mid=wait_state(lambda s:s["pressed"] and s["left"]>start["left"])
motion(x+80,y+45)
end=wait_state(lambda s:s["pressed"] and s["left"]==start["left"]+80 and s["top"]==start["top"]+45)
button(272,0)
final=wait_state(lambda s:not s["pressed"])
for row in ("home","mixer"):
    for axis,delta in (("x",80),("y",45)):
        assert abs(final[row][axis]-start[row][axis]-delta)<2, (row, axis, start, final)
assert final["reservations"]==start["reservations"]=={"fixture:isolated-cable-end":"px6:patch-in"} and final["open"]
# Click-only must never reposition; a fresh drag can return exactly home.
x,y=final["point"]
click(x,y,272)
time.sleep(.3)
assert latest()["left"]==final["left"] and latest()["top"]==final["top"]
motion(x,y); button(272,1)
motion(x-80,y-45)
wait_state(lambda s:s["pressed"] and s["left"]==start["left"] and s["top"]==start["top"])
button(272,0)
back=wait_state(lambda s:not s["pressed"])
assert back["home"]==start["home"] and back["mixer"]==start["mixer"]
assert back["reservations"]==start["reservations"]
print("PX5_COMPOSITION_MOVE_PASS",start["width"],start["left"],final["left"],start["top"],final["top"])
