"""Disposable headless Sway test only: use the compositor's real pointer path.

The shell launcher supplies a private Wayland socket and fixed 1700x1300
headless output; never point this fixture at an operator desktop.
"""
import array
import ctypes
import os
import socket
import struct
import sys
import time

assert os.environ.get("PA_RADIO_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
from pathlib import Path
runtime=Path(os.environ["XDG_RUNTIME_DIR"]).resolve()
display=Path(os.environ["WAYLAND_DISPLAY"]); display=display if display.is_absolute() else runtime/display
assert runtime.name.startswith("hifi-discovery-run.") and display.resolve().parent==runtime and display.is_socket()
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
assert keyboard_manager and seat
send(2,0,u(seat)+string("wl_seat")+u(1,6))
send(2,0,u(keyboard_manager)+string("zwp_virtual_keyboard_manager_v1")+u(1,7))
send(7,0,u(6,8))
lib=ctypes.CDLL("libxkbcommon.so.0")
lib.xkb_context_new.argtypes=[ctypes.c_int];lib.xkb_context_new.restype=ctypes.c_void_p
lib.xkb_keymap_new_from_names.argtypes=[ctypes.c_void_p,ctypes.c_void_p,ctypes.c_int];lib.xkb_keymap_new_from_names.restype=ctypes.c_void_p
lib.xkb_keymap_get_as_string.argtypes=[ctypes.c_void_p,ctypes.c_int];lib.xkb_keymap_get_as_string.restype=ctypes.c_char_p
ctx=lib.xkb_context_new(0); km=lib.xkb_keymap_new_from_names(ctx,None,0)
assert km
data=lib.xkb_keymap_get_as_string(km,1)+b"\0"
fd=os.memfd_create("private-radio-keymap");os.write(fd,data);os.lseek(fd,0,0)
assert s.sendmsg([u(8,(16<<16)|0,1,len(data))],[(socket.SOL_SOCKET,socket.SCM_RIGHTS,array.array("i",[fd]))]) == 16
os.close(fd)
time.sleep(.2)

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



click(int(sys.argv[1]),int(sys.argv[2]),272)
time.sleep(.6)
# Linux input keycode 28 = Enter under the actual compositor XKB map.
send(8,1,u(millis(),28,1));time.sleep(.15);send(8,1,u(millis(),28,0));time.sleep(.5)
s.close()
