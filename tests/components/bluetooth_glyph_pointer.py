"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 640x480
headless output; never point this fixture at an operator desktop.
"""
import json
import os
import socket
import subprocess
import struct
import sys
import time

assert os.environ.get("PA_BLUETOOTH_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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
    send(5, 1, u(millis(), round(x), round(y), 640, 480))
    send(5, 4)
    time.sleep(.12)


def button(code, state):
    send(5, 2, u(millis(), code, state))
    send(5, 4)
    time.sleep(.12)



def read_state():
    with open(log_path, encoding="utf-8") as file:
        rows=[json.loads(line.split("BLUETOOTH_GLYPH_STATE",1)[1]) for line in file if "BLUETOOTH_GLYPH_STATE" in line]
    return rows[-1] if rows else None

def wait_state(hover, pressed, core, halo):
    for _ in range(40):
        state=read_state()
        if state and state["hover"]==hover and state["pressed"]==pressed and state["core"]==core and state["halo"]==halo:
            assert not state["open"] and state["width"]==85 and state["height"]==50 and state["offset"]==-2
            assert state["foreground"]=="#dcf3fa" and core in state["sourceText"]
            return state
        time.sleep(.1)
    raise AssertionError(read_state())

motion(350,200)
wait_state(False,False,"#5b5fd4","#55cfca")
# Private compositor screenshot of the single mounted glyph only.
from PIL import Image
capture_path=os.path.join(os.path.dirname(log_path),"glyph.png")
subprocess.run(["grim","-g","78,55 185x50",capture_path],check=True)
pixels=Image.open(capture_path).convert("RGB")
# Ignore outer border; measure blue glyph cores and adjacent cyan-lit pixels.
inner=pixels.crop((12,12,73,39))
blue=sum(b>r+55 and b>g+55 for r,g,b in inner.getdata())
unlit=pixels.crop((112,12,173,39))
differences=[(g2-g1,b2-b1,r2-r1) for (r1,g1,b1),(r2,g2,b2)
             in zip(unlit.getdata(),inner.getdata())]
cyan=sum(dg>dr and db>dr and dg>0 and db>0 for dg,db,dr in differences)
assert blue>4, ("blue mark absent in rendered pixels",blue,cyan)
assert cyan>4, ("shared cyan content halo absent from rendered difference",blue,cyan)
print("BLUETOOTH_GLYPH_PIXELS",blue,cyan)
motion(120,80)
wait_state(True,False,"#dcf3fa","#ed981a")
button(272,1)
wait_state(True,True,"#dcf3fa","#c74ec7")
button(272,0)
wait_state(True,False,"#dcf3fa","#ed981a")
motion(350,200)
wait_state(False,False,"#5b5fd4","#55cfca")
print("BLUETOOTH_GLYPH_NATIVE_PASS")
