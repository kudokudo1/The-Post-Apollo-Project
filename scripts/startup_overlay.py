#!/usr/bin/python3
"""Explicit Post Apollo startup overlay; never restarts or stops a shell."""
import argparse
import os
from pathlib import Path
import secrets
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time

PREFIX = "POST_APOLLO_STARTUP_"
TOKEN = PREFIX + "TOKEN"
ENDPOINT = PREFIX + "SOCKET"
HELPER = PREFIX + "HELPER"


def notify():
    """Run only as the instrumented Quickshell child process's one-shot helper."""
    payload = ("READY " + os.environ[TOKEN]).encode("ascii")
    with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as conn:
        conn.settimeout(0.35)
        conn.connect(os.environ[ENDPOINT])
        conn.sendall(payload)
        return 0 if conn.recv(8) == b"OK" else 1


def parent_pid(pid):
    # /proc status comm can contain parentheses, unlike the stat grammar.
    for line in Path(f"/proc/{pid}/status").read_text().splitlines():
        if line.startswith("PPid:"):
            return int(line.split()[1])
    return None


def verified_ready(listener, token, target):
    """Accept only this launch's capability from its current direct child."""
    try:
        conn, _ = listener.accept()
    except BlockingIOError:
        return False
    with conn:
        conn.settimeout(0.015)
        try:
            payload = conn.recv(96)
            if target.poll() is not None:
                return False
            pid, uid, _ = struct.unpack("3i", conn.getsockopt(
                socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i")))
            if not (uid == os.getuid()
                    and parent_pid(pid) == target.pid
                    and os.readlink(f"/proc/{pid}/ns/pid") == os.readlink(f"/proc/{target.pid}/ns/pid")
                    and secrets.compare_digest(payload, ("READY " + token).encode("ascii"))):
                return False
            conn.sendall(b"OK")
            return True
        except (ValueError, OSError):
            return False


def main():
    if sys.argv[1:] == ["--ready"]:
        try:
            return notify()
        except (KeyError, OSError):
            return 1
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--path", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--timeout", type=float, default=45,
                        help="seconds before hiding the overlay; never stops Quickshell")
    args = parser.parse_args()
    if not 0.1 <= args.timeout <= 180:
        parser.error("timeout must be between 0.1 and 180 seconds")
    command = shutil.which("quickshell")
    if not command or not (args.path / "shell.qml").is_file():
        parser.error("quickshell and the selected shell.qml are required")
    argv = [command, "--no-duplicate", "--no-color", "--path", str(args.path.resolve())]
    base_env = {k: v for k, v in os.environ.items() if not k.startswith(PREFIX)}

    def fallback(reason):
        print("STARTUP OVERLAY UNAVAILABLE: " + reason + " // starting without it", file=sys.stderr)
        os.execve(command, argv, base_env)

    if not base_env.get("WAYLAND_DISPLAY"):
        return fallback("Wayland required")
    try:
        import cairo
        import gi
        gi.require_version("Gtk", "3.0")
        gi.require_version("Gdk", "3.0")
        gi.require_version("GtkLayerShell", "0.1")
        from gi.repository import Gtk, Gdk, GtkLayerShell as Layer, GLib
        if not Gtk.init_check()[0] or not Layer.is_supported():
            return fallback("GTK layer shell unsupported")
    except (ImportError, ValueError):
        return fallback("GTK3, PyGObject, pycairo or GtkLayerShell not available")
    runtime = base_env.get("XDG_RUNTIME_DIR")
    if not runtime:
        return fallback("private runtime directory unavailable")

    try:
        private_directory = tempfile.TemporaryDirectory(prefix="pa-load-",dir=runtime)
    except OSError:
        return fallback("private runtime directory unavailable")
    with private_directory as directory:
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as listener:
            endpoint = str(Path(directory) / "r")
            try:
                listener.bind(endpoint)
                listener.listen(4)
                listener.setblocking(False)
            except OSError:
                listener.close()
                private_directory.cleanup()
                return fallback("private readiness socket unavailable")
            launch_env = dict(base_env)
            token = secrets.token_hex(32)
            launch_env.update({TOKEN:token, ENDPOINT:endpoint, HELPER:str(Path(__file__).resolve())})
            win = Gtk.Window(title="Post Apollo startup")
            Layer.init_for_window(win)
            Layer.set_namespace(win,"post-apollo-startup")
            Layer.set_layer(win,Layer.Layer.OVERLAY)
            Layer.set_exclusive_zone(win,0)
            Layer.set_keyboard_mode(win,Layer.KeyboardMode.NONE)
            win.set_accept_focus(False)
            win.set_resizable(False)
            win.set_default_size(400,104)
            area=Gtk.DrawingArea()
            area.set_size_request(400,104)
            win.add(area)
            started = time.monotonic_ns()
            spawned = 0
            target = None
            result = 1
            finished = False

            def elapsed():
                return (time.monotonic_ns()-started)/1e9

            def draw(widget,cr):
                # EnergyProgressFace / Colors.qml: Omnitrix, white, dark.
                # EnergyBeamFlow.trackGeometry uses a bounded recessed inset.
                w,h=widget.get_allocated_width(),widget.get_allocated_height()
                cr.set_source_rgb(0x16/255,0x05/255,0x1f/255); cr.paint()
                cr.set_source_rgb(0,0xf7/255,0x82/255); cr.rectangle(0,0,w,5); cr.fill()
                cr.set_source_rgb(0xdc/255,0xf3/255,0xfa/255)
                cr.select_font_face("sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_BOLD)
                cr.set_font_size(17); cr.move_to(18,30); cr.show_text("POST APOLLO  //  STARTUP")
                cr.select_font_face("sans",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_NORMAL)
                t = elapsed()
                label = "Waiting for both bars" if target else "Starting up"
                cr.set_font_size(13); cr.move_to(18,58); cr.show_text(f"{label}  ·  {t:.2f} s")
                bar_h=16
                inset=min(1+min(6,3*bar_h/34),(w-36)/4,bar_h/4)
                cr.set_source_rgb(0x1b/255,0x06/255,0x23/255)
                cr.rectangle(18,73,w-36,bar_h);cr.fill()
                cr.set_source_rgba(0,0xf7/255,0x82/255,.36)
                cr.rectangle(18.5,73.5,w-37,bar_h-1);cr.stroke()
                # Indeterminate motion, not inferred percent complete.
                x=18+inset+((t*85)%(w-100-2*inset))
                cr.set_source_rgb(0,0xf7/255,0x82/255)
                cr.rectangle(x,73+inset,62,bar_h-2*inset);cr.fill()
                return False

            def finish(reason, code):
                nonlocal result, finished
                if not finished:
                    finished = True
                    result = code
                    print(f"POST APOLLO STARTUP // {reason}", flush=True)
                    win.destroy()
                    Gtk.main_quit()
                return False

            def start_target(witness=True):
                nonlocal target, spawned
                if not finished and target is None:
                    try:
                        spawned = time.monotonic_ns()
                        target = subprocess.Popen(argv,env=launch_env if witness else base_env,start_new_session=True)
                    except OSError:
                        return finish("could not start Quickshell",1)
                return False

            def realize(widget):
                widget.get_window().input_shape_combine_region(cairo.Region(),0,0)
                clock=widget.get_frame_clock()
                def painted(frame_clock):
                    frame_clock.disconnect(paint_handler)
                    GLib.idle_add(start_target)
                paint_handler = clock.connect("after-paint",painted)
                clock.request_phase(Gdk.FrameClockPhase.PAINT)

            def mapped(widget):
                widget.get_frame_clock().request_phase(Gdk.FrameClockPhase.PAINT)
                area.queue_resize()

            def tick():
                if target and verified_ready(listener,token,target):
                    load=(time.monotonic_ns()-spawned)/1e9
                    return finish(f"top + dock buffers ready in {load:.2f}s",0)
                status = target.poll() if target else None
                if status is not None:
                    return finish(f"Quickshell exited ({status})",status or 1)
                if target is None and elapsed() >= min(1,args.timeout):
                    # A compositor that never paints must not block startup.
                    start_target(witness=False)
                    if target:
                        return finish("overlay did not paint; Quickshell left running",0)
                if target and (time.monotonic_ns()-spawned)/1e9 >= args.timeout:
                    return finish("readiness timed out; Quickshell left running",0)
                area.queue_draw()
                return True

            area.connect("draw",draw)
            win.connect("realize",realize)
            win.connect("map",mapped)
            GLib.timeout_add(33,tick)
            win.show_all()
            Gtk.main()
            return result


if __name__ == "__main__":
    raise SystemExit(main())
