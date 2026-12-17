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


STAGES = (("CONFIGURED", 45, "Desktop configuration initialized"),
          ("FIRST_FRAME", 75, "First desktop surface painted"),
          ("READY", 100, "Desktop ready"))
FLAGS = {"--configured": "CONFIGURED", "--first-frame": "FIRST_FRAME", "--ready": "READY"}


def notify(stage):
    """Run only as the instrumented Quickshell child process's one-shot helper."""
    payload = (stage + " " + os.environ[TOKEN]).encode("ascii")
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


def verified_stage(listener, token, target, expected):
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
                    and secrets.compare_digest(payload, (expected + " " + token).encode("ascii"))):
                return False
            conn.sendall(b"OK")
            return True
        except (ValueError, OSError):
            return False


def main():
    if len(sys.argv) == 2 and sys.argv[1] in FLAGS:
        try:
            return notify(FLAGS[sys.argv[1]])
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
        from startup_overlay_visual import SIZE, MARGINS, palette, render
    except ImportError:
        return fallback("startup appearance files unavailable")
    colors = palette(args.path)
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
            Layer.set_anchor(win,Layer.Edge.TOP,True)
            Layer.set_anchor(win,Layer.Edge.RIGHT,True)
            Layer.set_margin(win,Layer.Edge.TOP,MARGINS[0])
            Layer.set_margin(win,Layer.Edge.RIGHT,MARGINS[1])
            Layer.set_keyboard_mode(win,Layer.KeyboardMode.NONE)
            win.set_accept_focus(False)
            win.set_resizable(False)
            win.set_app_paintable(True)
            visual = win.get_screen().get_rgba_visual()
            if visual is not None:
                win.set_visual(visual)
            win.set_default_size(*SIZE)
            area=Gtk.DrawingArea()
            area.set_size_request(*SIZE)
            win.add(area)
            started = time.monotonic_ns()
            spawned = 0
            target = None
            result = 1
            finished = False
            stage_index = 0
            percent = 0
            label = "Starting Quickshell"
            completion_drawn = False
            completion = None

            def elapsed():
                return (time.monotonic_ns()-started)/1e9

            def draw(widget,cr):
                nonlocal completion_drawn
                render(cr, cairo, colors, elapsed(), label, percent)
                if percent == 100:
                    completion_drawn = True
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
                nonlocal target, spawned, percent, label
                if not finished and target is None:
                    try:
                        spawned = time.monotonic_ns()
                        target = subprocess.Popen(argv,env=launch_env if witness else base_env,start_new_session=True)
                        percent, label = 12, "Quickshell started"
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

            def complete_frame():
                # Only retire on the next compositor-driven GTK frame, not
                # in the same event turn as rendering/uploading the 100%.
                def after_paint(clock):
                    if completion_drawn and not finished:
                        clock.disconnect(handler)
                        def next_frame(widget, frame_clock):
                            GLib.idle_add(finish, completion, 0)
                            return False
                        area.add_tick_callback(next_frame)
                clock = area.get_frame_clock()
                if clock:
                    handler = clock.connect("after-paint", after_paint)
                area.queue_draw()
                def completion_deadline():
                    if not finished:
                        return finish(completion + "; overlay presentation not confirmed", 0)
                    return False
                GLib.timeout_add(260, completion_deadline)

            def tick():
                nonlocal stage_index, percent, label, completion
                if target and (time.monotonic_ns()-spawned)/1e9 >= args.timeout:
                    return finish("readiness timed out; Quickshell left running",0)
                if target and stage_index < len(STAGES):
                    expected, value, text = STAGES[stage_index]
                    if verified_stage(listener, token, target, expected):
                        stage_index += 1
                        percent, label = value, text
                        if value == 100:
                            load=(time.monotonic_ns()-spawned)/1e9
                            completion = f"top + dock buffers ready in {load:.2f}s"
                            complete_frame()
                            return False
                status = target.poll() if target else None
                if status is not None:
                    return finish(f"Quickshell exited ({status})",status or 1)
                if target is None and elapsed() >= min(1,args.timeout):
                    # A compositor that never paints must not block startup.
                    start_target(witness=False)
                    if target:
                        return finish("overlay did not paint; Quickshell left running",0)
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
