"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1920x1080
headless output; never point this fixture at an operator desktop.
"""
import json
import math
import os
import socket
import struct
import sys
import subprocess
import time

assert os.environ.get("PA_SOUL_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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



seen=set()
composite_sample=None
for _ in range(1300):
    if not os.path.exists(log_path):time.sleep(.1);continue
    with open(log_path) as f: lines=f.readlines()
    sample=next((json.loads(l.split("SOUL_P6_SAMPLE",1)[1]) for l in lines if "SOUL_P6_SAMPLE" in l),None)
    if sample and not composite_sample:
        composite_sample=sample
        destination=os.path.join(os.path.dirname(log_path),"out","multiply-art.png")
        subprocess.run(["grim",destination],check=True)
        from PIL import Image
        rgb=Image.open(destination).convert("RGB").getpixel((round(sample["x"]),round(sample["y"])))
        assert max(rgb)<=8,("actual red x green Multiply pixel",rgb,sample)
        print("SOUL_P6_MULTIPLY_PIXEL_PASS",rgb,flush=True)
    if any("SOUL_P6_POPUP_PHYSICAL_PASS" in l for l in lines):break
    if any("SOUL_P6_POPUP_FAIL" in l for l in lines):break
    rows=[json.loads(l.split("SOUL_P6_POINTER",1)[1]) for l in lines if "SOUL_P6_POINTER" in l]
    ready=next((r for r in rows if r["step"] not in seen),None)
    if not ready:time.sleep(.1);continue
    stage=ready["step"];seen.add(stage);print("physical input",ready,flush=True)
    subprocess.run(["grim",os.path.join(os.path.dirname(log_path),"out","physical-before-"+str(stage)+".png")],check=True)
    if ready["action"]=="wheelUp":
        motion(ready["x"],ready["y"])
        send(5,3,u(millis(),0,(-100*256)&0xffffffff));send(5,4);time.sleep(.4)
    else:click(ready["x"],ready["y"],272)
    subprocess.run(["grim",os.path.join(os.path.dirname(log_path),"out","physical-after-"+str(stage)+".png")],check=True)

assert any("SOUL_P6_POPUP_PHYSICAL_PASS" in l for l in lines),"full real pointer proof did not complete"
from PIL import Image
for name,stage in [("tag",4),("blend",8)]:
    r=next(json.loads(l.split("SOUL_P6_POPUP_RECT",1)[1]) for l in lines if "SOUL_P6_POPUP_RECT" in l and json.loads(l.split("SOUL_P6_POPUP_RECT",1)[1])["name"]==name)
    im=Image.open(os.path.join(os.path.dirname(log_path),"out","physical-before-"+str(stage)+".png")).convert("RGB")
    crop=im.crop((round(r["x"]),round(r["y"]),round(r["x"]+r["width"]),round(r["y"]+r["height"])))
    colors=list(crop.getdata());dark=sum(v[0]<65 and v[1]<55 and 12<v[2]<85 for v in colors)
    assert dark>len(colors)*.65,(name,dark,len(colors))
print("SOUL_P6_POPUP_PIXELS_PASS",flush=True)
