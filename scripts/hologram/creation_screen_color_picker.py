#!/usr/bin/python3
"""One explicit Wayland logical-pixel pick; return only opaque RGB hex.

Use the same installed slurp/grim route as Camera, not its screenshot
storage. No path, clipboard, screenshot file, network or application action.
"""
import ctypes
import os
import re
import select
import shutil
import signal
import subprocess
import sys
import time


class PickError(Exception):
    def __init__(self, code):
        self.code = code


def bounded_command(args, timeout, maximum):
    """Strict bounded stdout; always reap child, including owner cancellation."""
    deadline = time.monotonic() + timeout
    parent = os.getpid()
    libc = ctypes.CDLL(None, use_errno=True)

    def guard_parent():
        # Same existing Linux parent-death rule as audio's bounded helpers.
        # Even a killed Palette helper cannot strand the input selector.
        if libc.prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != parent:
            os._exit(126)

    with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, preexec_fn=guard_parent) as child:
        data = bytearray()
        try:
            while True:
                remaining = deadline - time.monotonic()
                if remaining <= 0 or not select.select([child.stdout], [], [], remaining)[0]:
                    raise PickError(70)
                chunk = os.read(child.stdout.fileno(), maximum + 1 - len(data))
                if not chunk:
                    break
                data.extend(chunk)
                if len(data) > maximum:
                    raise PickError(65)
            return child.wait(timeout=max(.01, deadline - time.monotonic())), bytes(data)
        finally:
            if child.poll() is None:
                child.terminate()
                try:
                    child.wait(timeout=1)
                except subprocess.TimeoutExpired:
                    child.kill()
                    child.wait()


def geometry(value):
    m = re.fullmatch(rb"(-?\d{1,7}),(-?\d{1,7}) 1x1\n?", value)
    if not m:
        raise PickError(65)
    return f"{int(m[1])},{int(m[2])} 1x1"


def pixel(value):
    # Grim's raw P6 PPM at scale=1: exactly one RGB triplet. Do not
    # accept a multi-pixel image, trailing bytes, or arbitrary image data.
    m = re.fullmatch(rb"P6\s+1\s+1\s+255[ \t\r\n](.{3})", value, re.DOTALL)
    if not m:
        raise PickError(65)
    return "#" + m[1].hex().upper()


def pick():
    if not os.environ.get("WAYLAND_DISPLAY"):
        raise PickError(69)
    slurp, grim = shutil.which("slurp"), shutil.which("grim")
    if not slurp or not grim:
        raise PickError(69)
    code, output = bounded_command([slurp, "-p", "-b", "00000000", "-s",
                                    "00000000", "-c", "00000000", "-f",
                                    "%x,%y %wx%h"], 120, 64)
    if code != 0:
        raise PickError(1)
    target = geometry(output)
    # Selector exits before capture; allow the compositor to remove its
    # surface. All selector paint is transparent, and grim excludes cursor.
    time.sleep(.08)
    code, raw = bounded_command([grim, "-s", "1", "-g", target, "-t", "ppm", "-"], 8, 128)
    if code != 0:
        raise PickError(69)
    return pixel(raw)


def interrupted(*_):
    raise PickError(1)


def main():
    if len(sys.argv) != 1:
        return 65
    signal.signal(signal.SIGTERM, interrupted)
    signal.signal(signal.SIGINT, interrupted)
    try:
        result = pick()
        print(result)
        return 0
    except PickError as exc:
        return exc.code
    except (OSError, subprocess.SubprocessError, ValueError):
        return 69


if __name__ == "__main__":
    raise SystemExit(main())
