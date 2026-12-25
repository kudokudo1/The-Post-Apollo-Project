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

assert os.environ.get("PA_PX7_RIM_POINTER") == "HEADLESS_TEST_ONLY"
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
        state = latest("PX7_RIM_STATE")
        if state and predicate(state):
            print("PX7_POINTER", description, state, flush=True)
            return state
        time.sleep(.15)
    raise AssertionError(f"{description}: {latest('PX7_RIM_STATE')}")



# Click an actual visible rim pixel outside the old six inscribed bands.
drag(486,410,75,0)
state=wait_state("visible top Ogg rim owns pointer, not larger backing",lambda d:d["upper"]["x"]>380 and d["lower"]["x"]==300)
assert state["identity"]=="upper"
# Backing remains separately reachable and was not consumed.
drag(312,410,-70,0)
wait_state("exposed lower remains exact independent",lambda d:d["lower"]["x"]<260 and d["upper"]["x"]==state["upper"]["x"])
