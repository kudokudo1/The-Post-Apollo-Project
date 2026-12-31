"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1920x1080
headless output; never point this fixture at an operator desktop.
"""
import array
import ctypes
import json
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_FINANCE_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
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
if os.environ.get("PA_RED_PHYSICAL_KEYBOARD") == "1":
    assert keyboard_manager and seat
    send(2,0,u(seat)+string("wl_seat")+u(1,6))
    send(2,0,u(keyboard_manager)+string("zwp_virtual_keyboard_manager_v1")+u(1,7))
    send(7,0,u(6,8))
    lib=ctypes.CDLL("libxkbcommon.so.0")
    lib.xkb_context_new.argtypes=[ctypes.c_int];lib.xkb_context_new.restype=ctypes.c_void_p
    lib.xkb_keymap_new_from_names.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_int];lib.xkb_keymap_new_from_names.restype=ctypes.c_void_p
    lib.xkb_keymap_get_as_string.argtypes=[ctypes.c_void_p,ctypes.c_int];lib.xkb_keymap_get_as_string.restype=ctypes.c_char_p
    lib.xkb_keymap_mod_get_index.argtypes=[ctypes.c_void_p,ctypes.c_char_p];lib.xkb_keymap_mod_get_index.restype=ctypes.c_uint
    ctx=lib.xkb_context_new(0); km=lib.xkb_keymap_new_from_names(ctx,None,0)
    assert km
    data=lib.xkb_keymap_get_as_string(km,1)+b"\0"; control=1<<lib.xkb_keymap_mod_get_index(km,b"Control")
    fd=os.memfd_create("private-red-keymap");os.write(fd,data);os.lseek(fd,0,0)
    assert s.sendmsg([u(8,(16<<16)|0,1,len(data))],[(socket.SOL_SOCKET,socket.SCM_RIGHTS,array.array("i",[fd]))]) == 16
    os.close(fd)
    time.sleep(.2)

def ctrl(key):
    send(8,1,u(millis(),29,1));send(8,2,u(control,0,0,0));time.sleep(.15)
    send(8,1,u(millis(),key,1));time.sleep(.15);send(8,1,u(millis(),key,0))
    send(8,1,u(millis(),29,0));send(8,2,u(0,0,0,0));time.sleep(.15)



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
for _ in range(900):
    if not os.path.exists(log_path):
        time.sleep(.1);continue
    with open(log_path) as f:
        lines=f.readlines()
    if any("FINANCE_PHYSICAL_FAIL" in l for l in lines):
        raise RuntimeError("Finance fixture refused")
    for line in lines:
        if "FINANCE_POINTER_READY" not in line:continue
        row=json.loads(line.split("FINANCE_POINTER_READY",1)[1])
        seq=row["serial"]
        if seq in seen:continue
        assert seq==len(seen)+1,row
        assert 0<=row["x"]<1920 and 0<=row["y"]<1080,row
        print("physical pointer",row,flush=True)
        if row["kind"]=="wheel":
            assert row["delta"] in (-120,120)
            motion(row["x"],row["y"])
            steps=row.get("steps",3);assert steps in (1,2,3)
            for _ in range(steps):
                send(5,3,u(millis(),0,(row["delta"]*256)&0xffffffff));send(5,4);time.sleep(.12)
        elif row["kind"]=="move":
            motion(row["x"],row["y"])
        elif row["kind"]=="plain-key":
            assert os.environ.get("PA_RED_PHYSICAL_KEYBOARD") == "1"
            assert row["key"] == 30  # synthetic popup reply test, one Latin A
            send(8,1,u(millis(),row["key"],1));time.sleep(.12);send(8,1,u(millis(),row["key"],0))
        elif row["kind"]=="key":
            assert os.environ.get("PA_RED_PHYSICAL_KEYBOARD") == "1"
            assert row["key"] in (30,46);ctrl(row["key"])
        elif row["kind"]=="typing":
            # Dedicated synthetic Hub search fixture uses the private
            # compositor's real keymap, never a live window or clipboard.
            assert os.environ.get("PA_RED_PHYSICAL_KEYBOARD") == "1"
            assert 1 <= len(row["keys"]) <= 12 and all(k in (14,30,48,49) for k in row["keys"])
            for key in row["keys"]:
                send(8,1,u(millis(),key,1));time.sleep(.1)
                send(8,1,u(millis(),key,0));time.sleep(.1)
        elif row["kind"]=="double":
            assert row["button"]==272;motion(row["x"],row["y"])
            for state in (1,0,1,0):
                send(5,2,u(millis(),272,state));send(5,4);time.sleep(.04)
        elif row["kind"]=="click":
            assert row["button"] in (272,273);click(row["x"],row["y"],row["button"])
        else:
            assert row["kind"]=="drag" and 0<=row["endX"]<1920 and 0<=row["endY"]<1080,row
            drag(row["x"],row["y"],row["endX"]-row["x"],row["endY"]-row["y"])
        seen.add(seq)
    if any("FINANCE_PHYSICAL_NATIVE_PASS" in l for l in lines):
        assert len(seen)>=int(os.environ.get("PA_DOCUMENT_POINTER_MIN","12"))
        break
    time.sleep(.1)
else:
    raise RuntimeError("private Finance pointer timeout")
