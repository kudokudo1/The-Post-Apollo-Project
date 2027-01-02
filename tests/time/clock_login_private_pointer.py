"""Clock Login private headless Wayland seat focus witness."""
import os
import array
import ctypes
import socket
import struct
import sys
import time
from pathlib import Path

assert os.environ.get("PA_CLOCK_PRIVATE_POINTER") == "HEADLESS_TEST_ONLY"
runtime = Path(os.environ["XDG_RUNTIME_DIR"]).resolve()
display = Path(os.environ["WAYLAND_DISPLAY"])
display = display if display.is_absolute() else runtime / display
assert display.resolve().parent == runtime and display.is_socket()
assert len(sys.argv) in (5, 6)
x, y, width, height = map(int, sys.argv[1:5])
action = sys.argv[5] if len(sys.argv) == 6 else "tab"
# Fixed test-only fixture actions; no injected arbitrary key or string.
assert action in ("tab", "name", "clear")
assert 0 <= x < width <= 10000 and 0 <= y < height <= 10000
with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
    s.settimeout(2)
    s.connect(str(display))
    def u(*values): return struct.pack("=" + "I" * len(values), *values)
    def string(value):
        b = value.encode() + b"\0"
        return u(len(b)) + b + b"\0" * ((-len(b)) % 4)
    def send(obj, op, payload=b""):
        s.sendall(u(obj, ((8 + len(payload)) << 16) | op) + payload)
    def recv(n):
        b = b""
        while len(b) < n:
            part = s.recv(n-len(b))
            if not part: raise RuntimeError("private compositor closed")
            b += part
        return b
    send(1, 1, u(2))
    send(1, 0, u(3))
    manager = keyboard_manager = seat = None
    while True:
        obj, header = struct.unpack("=II", recv(8))
        payload = recv((header >> 16)-8)
        if obj == 2 and header & 65535 == 0:
            name, n = struct.unpack_from("=II", payload)
            interface = payload[8:8+n-1]
            if interface == b"zwlr_virtual_pointer_manager_v1":
                manager = name
            elif interface == b"zwp_virtual_keyboard_manager_v1":
                keyboard_manager = name
            elif interface == b"wl_seat":
                seat = name
        if obj == 3: break
    assert manager is not None and keyboard_manager is not None and seat is not None
    send(2, 0, u(manager) + string("zwlr_virtual_pointer_manager_v1") + u(1, 4))
    send(4, 0, u(0, 5))
    send(2, 0, u(seat) + string("wl_seat") + u(1, 6))
    send(2, 0, u(keyboard_manager) + string("zwp_virtual_keyboard_manager_v1") + u(1, 7))
    send(7, 0, u(6, 8))
    lib = ctypes.CDLL("libxkbcommon.so.0")
    lib.xkb_context_new.argtypes = [ctypes.c_int]
    lib.xkb_context_new.restype = ctypes.c_void_p
    lib.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int]
    lib.xkb_keymap_new_from_names.restype = ctypes.c_void_p
    lib.xkb_keymap_get_as_string.argtypes = [ctypes.c_void_p, ctypes.c_int]
    lib.xkb_keymap_get_as_string.restype = ctypes.c_char_p
    ctx = lib.xkb_context_new(0)
    km = lib.xkb_keymap_new_from_names(ctx, None, 0)
    assert km
    data = lib.xkb_keymap_get_as_string(km, 1) + b"\0"
    fd = os.memfd_create("clock-private-keymap")
    os.write(fd, data); os.lseek(fd, 0, 0)
    assert s.sendmsg([u(8, (16<<16)|0, 1, len(data))],
                     [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd]))]) == 16
    os.close(fd)
    time.sleep(.25)
    def millis(): return int(time.monotonic()*1000) & 0xffffffff
    send(5, 1, u(millis(), x, y, width, height)); send(5, 4)
    time.sleep(.15)
    send(5, 2, u(millis(), 272, 1)); send(5, 4)
    time.sleep(.12)
    send(5, 2, u(millis(), 272, 0)); send(5, 4)
    time.sleep(.35)
    # Linux evdev fixed test keys. Real Wayland events, not QTest synthesis.
    # Name fixture enters one ASCII 'n'; clear goes to End before Backspace.
    for key in {"tab": (15,), "name": (49,), "clear": (107,14)}[action]:
        send(8, 1, u(millis(), key, 1))
        time.sleep(.12)
        send(8, 1, u(millis(), key, 0))
        time.sleep(.25)
