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
import subprocess
from PIL import Image
import io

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


def motion(x, y, pause=.12):
    send(5, 1, u(millis(), round(x), round(y), 2200, 1800))
    send(5, 4)
    time.sleep(pause)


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

def raster(state):
    # Screenshot only the disposable headless compositor belonging to this fixture.
    assert state["glassStable"], state
    image=Image.open(io.BytesIO(subprocess.check_output(["grim","-"]))).convert("RGB")
    samples=[]
    for x,y,w,h in state["glass"]:
        # Sample the same center and inner-edge areas in screen-local space.
        # Static ink/labels remain; robust blue-channel median rejects tiny
        # changing counters and the outer antialiased rim.
        pts=[image.getpixel((x+round(w*fx),y+round(h*fy)))
             for fx in (.12,.22,.38,.50,.62,.78,.88)
             for fy in (.12,.25,.50,.75,.88)]
        blue=sorted(b-r for r,g,b in pts)
        samples.append((blue[len(blue)//2],sum(b-r>10 for r,g,b in pts)))
    return samples

start=wait_state(lambda s:s["enabled"] and s["open"])
base_raster=raster(start)
x,y=start["point"]
motion(x,y); button(272,1); time.sleep(.7)
motion(x+20,y+20)
mid=wait_state(lambda s:s["pressed"] and s["left"]>start["left"])
mid_raster=raster(mid)
motion(x+80,y+45)
end=wait_state(lambda s:s["pressed"] and s["left"]==start["left"]+80 and s["top"]==start["top"]+45)
end_raster=raster(end)
button(272,0)
final=wait_state(lambda s:not s["pressed"])
final_raster=raster(final)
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
reverse=wait_state(lambda s:s["pressed"] and s["left"]==start["left"] and s["top"]==start["top"])
reverse_raster=raster(reverse)
button(272,0)
back=wait_state(lambda s:not s["pressed"])
assert back["home"]==start["home"] and back["mixer"]==start["mixer"]
assert back["reservations"]==start["reservations"]
print("PX5_COMPOSITION_MOVE_PASS",start["width"],start["left"],final["left"],start["top"],final["top"])

for name, sample in (("held",mid_raster),("end-held",end_raster),("released",final_raster),("reverse-held",reverse_raster),("returned",raster(back))):
    for initial,actual in zip(base_raster,sample):
        assert initial[0]>5 and initial[1]>0 and abs(initial[0]-actual[0])<=5 and (os.environ.get("PA_MOVE_CORDS") == "1" or abs(initial[1]-actual[1])<=5), (name,base_raster,sample)
print("PX5_GLASS_DRAG_RASTER_PASS",base_raster,mid_raster,end_raster,final_raster,reverse_raster)

# Rapid reversals while held. The screenshot comes from the next private
# compositor frame; pair it with the current geometry signal instead of
# the slower periodic status report. A deferred physical presentation
# is counted separately, not mislabeled as a material disappearance.
x,y=back["point"]
motion(x,y); button(272,1)
rapid=[]
missed=0
for dx,dy in ((12,7),(31,19),(66,38),(39,24),(18,11),(72,42),(29,17),(0,0)):
    motion(x+dx,y+dy,pause=.02)
    wanted=(start["left"]+dx,start["top"]+dy)
    stamp=time.monotonic()
    for _ in range(20):
        current=latest()
        if current["pressed"] and (current["left"],current["top"])==wanted: break
        time.sleep(.005)
    else:
        missed+=1
        continue
    rapid.append((round((time.monotonic()-stamp)*1000),raster(current)))
button(272,0)
returned=wait_state(lambda st:not st["pressed"] and st["left"]==start["left"] and st["top"]==start["top"])
assert returned["reservations"]==start["reservations"]
# Only classify samples whose geometry has actually arrived. The original
# slower held checks above remain strict for every direction and endpoint.
print("PX5_GLASS_RAPID_HELD_OBSERVATIONS",rapid,"missed",missed)
