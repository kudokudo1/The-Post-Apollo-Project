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

assert os.environ.get("PA_PX7_PHYSICAL_POINTER") == "HEADLESS_TEST_ONLY"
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
    for _ in range(65):
        state = latest("PX7_PHYSICAL_STATE")
        if state and predicate(state):
            print("PX7_POINTER", description, state, flush=True)
            return state
        time.sleep(.15)
    raise AssertionError(f"{description}: {latest('PX7_PHYSICAL_STATE')}")




def wait_stable_cap(description, predicate):
    # Native RHI needs the actual newly mounted window and cap mask to
    # reach the compositor. Observe four distinct settled state samples,
    # not repeated readings of one log row or an automatic second click.
    last_count=0
    stable=[]
    for _ in range(140):
        rows=samples("PX7_PHYSICAL_STATE")
        if len(rows)>last_count:
            last_count=len(rows)
            state=rows[-1]
            if predicate(state) and state.get("capCenter"):
                point=state["capCenter"]
                if stable and math.hypot(point["x"]-stable[-1]["x"],point["y"]-stable[-1]["y"])>1:
                    stable=[]
                stable.append(point)
                if len(stable)>=4:
                    print("PX7_POINTER",description,state,flush=True)
                    return state
            else:
                stable=[]
        time.sleep(.18)
    raise AssertionError(f"{description}: {latest('PX7_PHYSICAL_STATE')}")

def grip_point(state, fraction=.50):
    r=state["grip"]
    assert r["width"]>8 and r["height"]>=2, state
    return r["x"]+r["width"]*fraction, r["y"]+r["height"]*.55

def pxy(p):
    return p["x"],p["y"]

def stage_again(state, test_return=False):
    r=state["pose"]
    target=state["target"]
    drag(r["x"]+r["width"]/2,r["y"]+r["height"]/2,
         target["x"]-r["x"],target["y"]-r["y"])
    staged=wait_state("exact folder approach and owner proof",lambda d:d["staged"] and d["verified"])
    if test_return:
        click(*grip_point(staged),273)
        returned=wait_state("right click on half-fed face returns exact loose cassette",lambda d:d["token"] and not d["staged"] and not d["seated"])
        time.sleep(.35)
        return stage_again(latest("PX7_PHYSICAL_STATE"))
    click(*grip_point(staged),274)
    return wait_state("actual middle feed seated the same receipt",lambda d:d["seated"] and not d["token"] and d["slotStage"]==2)

if os.environ.get("PA_PX7_POINTER_CASE") == "disc":
    state=wait_stable_cap("closed real seeded disc, no capture, stable native mask",lambda d:d["hasDisc"] and d["settled"] and not d["lid"] and d["capEnabled"])
    click(*pxy(state["capCenter"]),272)
    state=wait_state("opened dome and mounted disc pickup",lambda d:d["hasDisc"] and d["lid"] and d["settled"] and d.get("disc"))
    drag(*pxy(state["disc"]),200,220)
    state=wait_state("real exposed disc lift",lambda d:not d["hasDisc"] and d["parkedDisc"])
    # Close by actual latch, then drag the same disc through the actual
    # lower aperture. The hidden stack accepts only the measured throat.
    click(*pxy(state["capCenter"]),272)
    state=wait_state("closed dome, lower opening ready",lambda d:not d["lid"] and d["settled"] and d["lowerReady"] and d["parkedDisc"])
    r=state["parkedDisc"]; lower=state["lower"]; d=r["width"]
    center=(r["x"]+d/2,r["y"]+d/2)
    target=(lower["x"]+lower["width"]/2,lower["y"]+d/2-2)
    drag(*center,target[0]-center[0],target[1]-center[1])
    state=wait_state("exact lower disc insertion",lambda d:d["hasDisc"] and not d["parkedDisc"] and d["exactLower"])
    click(lower["x"]+lower["width"]/2,lower["y"]-3,273)
    state=wait_state("exact lower disc right-click Eject",lambda d:not d["hasDisc"] and d["parkedDisc"] and not d["discFalling"])
    print("PX7_PHYSICAL_DISC_POINTER_NATIVE_PASS",state["width"],flush=True)
    sys.exit(0)

state=wait_state("recording busy with actual visible cassette",lambda d:d["busy"] and d["seated"] and d["grip"]["height"]>=2)
click(*grip_point(state),273)
# Wait for at least one native readback while the busy guard remains active.
state=wait_state("recording refuses right click without partial pop",lambda d:d["busy"] and d["seated"] and d["slotStage"]==2 and not d["token"])
state=wait_state("capture ended, exact cassette remains seated",lambda d:not d["busy"] and d["seated"] and d["slotStage"]==2)
r=state["grip"]
click(r["x"]+r["width"]/2,r["y"]+r["height"]+8,273)
time.sleep(.35)
state=latest("PX7_PHYSICAL_STATE")
assert state["seated"] and not state["token"], "invisible area below cassette stole right click"
click(*grip_point(state,.25),273)
state=wait_state("one right click on exposed cassette ejects exact identity",lambda d:d["transferred"] and not d["seated"] and d["token"] and d["sibling"])
time.sleep(.35)
state=stage_again(latest("PX7_PHYSICAL_STATE"),test_return=True)
# Rail is another physical entry/exit target, not the unrelated browsing item.
click(*pxy(state["mouth"]),273)
state=wait_state("physical rail ejects same visible receipt",lambda d:d["transferred"] and d["token"] and d["sibling"] and not d["seated"])
time.sleep(.35)
state=stage_again(latest("PX7_PHYSICAL_STATE"))
# Main hatch opens and closes without closing the complete widget.
state=wait_state("closed real dome ready with cassette seated",lambda d:d["settled"] and not d["lid"] and d["capEnabled"] and d["seated"])
click(*pxy(state["capCenter"]),272)
state=wait_state("raised dome and actual cord behind latch",lambda d:d["lid"] and d["settled"] and d["capEnabled"] and d["cordBehind"])
assert math.hypot(state["cordHead"]["x"]-state["capCenter"]["x"],state["cordHead"]["y"]-state["capCenter"]["y"]) < 3
click(*pxy(state["capRim"]),272)
state=wait_state("visible outer latch rim closes hatch",lambda d:not d["lid"] and d["settled"] and d["browserOpen"] and d["seated"])
click(*pxy(state["capCenter"]),274)
state=wait_state("middle opens actual hatch only",lambda d:d["lid"] and d["settled"] and d["capEnabled"])
click(*pxy(state["capCenter"]),274)
state=wait_state("middle closes with real cord underneath",lambda d:not d["lid"] and d["settled"] and d["browserOpen"] and d["seated"])
print("PX7_PHYSICAL_POINTER_NATIVE_PASS",state["width"],flush=True)
