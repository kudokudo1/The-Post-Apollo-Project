"""Disposable headless Sway Social title test: real Wayland pointer press/move/release.

The shell launcher supplies a private Wayland socket and fixed 1920x1080
headless output; never point this fixture at an operator desktop.
"""
import json
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_SOCIAL_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
from pathlib import Path
runtime=Path(os.environ["XDG_RUNTIME_DIR"]).resolve()
display=Path(os.environ["WAYLAND_DISPLAY"]); display=display if display.is_absolute() else runtime/display
assert display.resolve().parent==runtime and display.is_socket(), "not a private compositor socket"
log_path = sys.argv[1]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(2)
s.connect(str(display))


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
keyboard_manager = None
seat = None
while True:
    obj, header = struct.unpack("=II", recv(8))
    payload = recv((header >> 16) - 8)
    if obj == 2 and header & 65535 == 0:
        name, n = struct.unpack_from("=II", payload)
        interface = payload[8:8 + n - 1].decode()
        if interface == "zwlr_virtual_pointer_manager_v1":
            manager = name
        if interface == "zwp_virtual_keyboard_manager_v1":
            keyboard_manager=name
        if interface == "wl_seat":
            seat=name
    if obj == 3:
        break
assert manager is not None, "headless Sway virtual pointer manager unavailable"
send(2, 0, u(manager) + string("zwlr_virtual_pointer_manager_v1") + u(1, 4))
send(4, 0, u(0, 5))
def millis():
    return int(time.monotonic() * 1000) & 0xffffffff


def motion(x, y):
    send(5, 1, u(millis(), round(x), round(y), 1920, 1080))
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




seen=False
for _ in range(900):
    if not os.path.exists(log_path):
        time.sleep(.1);continue
    with open(log_path) as log:
        lines=log.readlines()
    if any("SOCIAL_NATIVE_TITLE_FAIL" in line for line in lines):
        raise RuntimeError("actual Social title fixture refused")
    if not seen:
        for line in lines:
            if "SOCIAL_TITLE_POINTER_READY" not in line:continue
            row=json.loads(line.split("SOCIAL_TITLE_POINTER_READY",1)[1])
            assert all(0<=row[key]<1920 for key in ("x","endX"))
            assert all(0<=row[key]<1080 for key in ("y","endY"))
            drag(row["x"],row["y"],row["endX"]-row["x"],row["endY"]-row["y"])
            print("SOCIAL_REAL_WAYLAND_POINTER",row,flush=True)
            seen=True;break
    if any("SOCIAL_NATIVE_TITLE_PASS" in line for line in lines):
        assert seen
        break
    time.sleep(.1)
else:
    raise RuntimeError("private Social native pointer timeout")
