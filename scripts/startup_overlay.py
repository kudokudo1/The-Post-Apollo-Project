#!/usr/bin/python3
"""Explicit Post Apollo startup overlay; never restarts or stops a shell."""
import argparse
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time
import traceback
sys.path.insert(0, str(Path(__file__).resolve().parent))
import startup_milestones as milestones

PREFIX = "POST_APOLLO_STARTUP_"
TOKEN = PREFIX + "TOKEN"
ENDPOINT = PREFIX + "SOCKET"
HELPER = PREFIX + "HELPER"
GENERATION = PREFIX + "GENERATION"

# Exit codes of the one-shot helper the witness runs per snapshot. RETRY
# means "try again later"; any other non-zero code means stop reporting.
SENT, RETRY, GONE = 0, 1, 3

RAILS = ("top", "dock")
# A snapshot is idempotent: "configured" (0/1), then each rail's measured
# percent, or F when one of that rail's Loaders reported Error.
_PERCENT = r"(100|[1-9]?[0-9]|F)"
STATE = re.compile(rf"STATE ([01]) {_PERCENT} {_PERCENT}")

# Main bar: launcher and configuration are single verified steps; each rail
# contributes its own measured percent. 100 needs both rails at 100.
WEIGHTS = {"spawn": 10, "config": 30, "top": 30, "dock": 30}
PREVIOUS_EXIT_LIMIT_S = 15
FIRST_PAINT_LIMIT_S = 1
REPORT_LIMIT_S = 10 * 60

# Ordered elapsed intervals mean time until verification, not exclusive
# CPU time or a guessed percentage of work in Quickshell.
TASKS = (
    ("spawn", "Quickshell launcher", "Process creation confirmed"),
    ("config", "QML configuration", "Initial configuration event-loop turn"),
    ("top", "Top Bar", "Built  //  on output  //  mapped  //  first frame"),
    ("dock", "Bottom Dock", "Built  //  on output  //  mapped  //  first frame"),
)
TITLES = {"top": "Top Bar", "dock": "Bottom Dock"}


class StartupReport:
    """Startup state built only from launcher events and witness receipts."""

    def __init__(self, now):
        self.start = now
        self.began = {"spawn": now}
        self.until = {}
        self.percent = dict.fromkeys(WEIGHTS, 0)
        self.failed = set()
        self.ended = None
        self.reason = None
        self.waiting = None
        self.milestones = []

    @property
    def ready(self):
        return not self.failed and all(self.percent[r] == 100 for r in RAILS)

    @property
    def is_failed(self):
        return bool(self.failed) or self.reason is not None

    def _complete(self, key, now):
        self.percent[key] = 100
        self.until.setdefault(key, now)

    def spawned(self, now):
        self.waiting = None
        self._complete("spawn", now)
        self.began["config"] = now

    def snapshot(self, configured, top, dock, now, observations=None):
        if self.ended is not None or "spawn" not in self.until:
            return
        # Append-only observation ledger. A stale/reordered snapshot cannot
        # rewrite the observed times, and observations never affect percent.
        if (observations is not None and milestones.valid(observations,
                max_ms=max(0, (now-self.start)//1_000_000))
                and observations[:len(self.milestones)] == self.milestones):
            self.milestones = [dict(row) for row in observations]
        if configured and "config" not in self.until:
            self._complete("config", now)
            self.began.update(top=now, dock=now)
        if "config" not in self.until:
            return
        for key, value in zip(RAILS, (top, dock)):
            if key in self.failed:
                continue
            if value == "F":
                self.failed.add(key)
                self.until[key] = now
            else:
                # Follow the witness: a panel moved to another output must
                # verify again there, so a rail may also step back.
                self.percent[key] = value
                if value == 100:
                    self.until.setdefault(key, now)
                else:
                    self.until.pop(key, None)
        if self.ready or all(k in self.failed or self.percent[k] == 100 for k in RAILS):
            self.ended = now

    def stop(self, reason, now):
        """Quickshell could not load: mark every started, unfinished row."""
        if self.ended is not None and not self.is_failed:
            return
        self.reason = self.reason or reason
        for key in self.began:
            if self.percent[key] < 100 and key not in self.failed:
                self.failed.add(key)
                self.until[key] = now
        if self.ended is None:
            self.ended = now

    def main_percent(self):
        if self.ready:
            return 100
        return min(99, int(sum(WEIGHTS[k] * self.percent[k] / 100 for k in WEIGHTS)))

    def panel_count(self):
        if "config" not in self.until:
            return None
        return sum(self.percent[r] == 100 and r not in self.failed for r in RAILS)

    def label(self):
        if self.reason:
            return self.reason
        if self.failed:
            return " + ".join(TITLES[r] for r in RAILS if r in self.failed) + " failed to load"
        if self.ready:
            return "Top Bar + Bottom Dock ready"
        if "config" in self.until:
            top, dock = (self.percent[r] == 100 for r in RAILS)
            if top:
                return "Top Bar ready // Loading Bottom Dock"
            if dock:
                return "Bottom Dock ready // Loading Top Bar"
            return "Loading Top Bar + Bottom Dock"
        if "spawn" in self.until:
            return "Quickshell // Loading configuration"
        return self.waiting or "Starting Quickshell"

    def elapsed(self, now):
        return ((self.ended if self.ended is not None else now) - self.start) / 1e9

    def rows(self, now):
        """(title, boundary, status, seconds, fraction, failed) per task."""
        stop = self.ended if self.ended is not None else now
        for key, title, boundary in TASKS:
            began = self.began.get(key)
            if began is None:
                yield (title, boundary, "NOT STARTED" if self.ended is not None else "WAITING",
                       None, 0, False)
                continue
            seconds = (self.until.get(key, stop) - began) / 1e9
            failed = key in self.failed
            percent = self.percent[key]
            status = "FAILED" if failed else f"{percent}%"
            yield title, boundary, status, seconds, percent / 100, failed


def parse_state(text):
    parts = text.split(" ")
    if len(parts) not in (4, 5):
        return None
    match = STATE.fullmatch(" ".join(parts[:4]))
    if not match:
        return None
    configured, *rails = match.groups()
    state = (configured == "1", *(v if v == "F" else int(v) for v in rails))
    if len(parts) == 4:
        return state
    observations = milestones.decode(parts[4])
    return state + (observations,) if observations is not None else None


def notify(values):
    """Run only as the instrumented Quickshell child process's one-shot helper."""
    body = "STATE " + " ".join(values)
    if parse_state(body) is None:
        return 2
    try:
        payload = (body + " " + os.environ[TOKEN]).encode("ascii")
        endpoint = os.environ[ENDPOINT]
    except (KeyError, UnicodeError):
        return GONE
    with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as conn:
        conn.settimeout(2)
        try:
            conn.connect(endpoint)
        except (FileNotFoundError, ConnectionRefusedError):
            return GONE
        conn.sendall(payload)
        return SENT if conn.recv(8) == b"OK" else RETRY


def parent_pid(pid):
    # /proc status comm can contain parentheses, unlike the stat grammar.
    for line in Path(f"/proc/{pid}/status").read_text().splitlines():
        if line.startswith("PPid:"):
            return int(line.split()[1])
    return None


def verified_state(listener, token, target):
    """One snapshot from this launch's current direct child.

    None: nothing pending. False: rejected. Otherwise the parsed snapshot.
    """
    try:
        conn, _ = listener.accept()
    except (BlockingIOError, InterruptedError):
        return None
    except OSError:
        return False
    with conn:
        conn.settimeout(0.25)
        try:
            payload, _, flags, _ = conn.recvmsg(milestones.MAX_PAYLOAD + 160)
            if flags & socket.MSG_TRUNC:
                return False
            if target.poll() is not None:
                return False
            pid, uid, _ = struct.unpack("3i", conn.getsockopt(
                socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i")))
            if not (uid == os.getuid()
                    and parent_pid(pid) == target.pid
                    and os.readlink(f"/proc/{pid}/ns/pid") == os.readlink(f"/proc/{target.pid}/ns/pid")):
                return False
            body, _, sent = payload.rpartition(b" ")
            if not secrets.compare_digest(sent, token.encode("ascii")):
                return False
            state = parse_state(body.decode("ascii"))
            if state is None:
                return False
            conn.sendall(b"OK")
            return state
        except (ValueError, OSError, UnicodeError):
            return False


def alive(pid):
    try:
        status = Path(f"/proc/{pid}/status").read_text()
    except OSError:
        return False
    return "\nState:\tZ" not in status


def main():
    if len(sys.argv) in (5, 6) and sys.argv[1] == "--state":
        try:
            return notify(sys.argv[2:])
        except OSError:
            return RETRY
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--path", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    command = shutil.which("quickshell")
    if not command or not (args.path / "shell.qml").is_file():
        parser.error("quickshell and the selected shell.qml are required")
    shell_path = str(args.path.resolve())
    argv = [command, "--no-duplicate", "--no-color", "--path", shell_path]
    base_env = {k: v for k, v in os.environ.items() if not k.startswith(PREFIX)}

    def fallback(reason):
        print("STARTUP OVERLAY UNAVAILABLE: " + reason + " // starting without it", file=sys.stderr)
        os.execve(command, argv, base_env)

    if not base_env.get("WAYLAND_DISPLAY"):
        return fallback("Wayland required")
    bootstrap_stage = "pycairo"
    try:
        import cairo
        bootstrap_stage = "PyGObject"
        import gi
        bootstrap_stage = "GI cairo.Context bridge"
        # Require the actual foreign cairo.Context bridge used by GTK draw
        # handlers before admitting the startup overlay.
        gi.require_foreign("cairo")
        bootstrap_stage = "Gtk/Gdk 3.0 and GtkLayerShell 0.1"
        gi.require_version("Gtk", "3.0")
        gi.require_version("Gdk", "3.0")
        gi.require_version("GtkLayerShell", "0.1")
        from gi.repository import Gtk, Gdk, GtkLayerShell as Layer, GLib
        if not Gtk.init_check()[0] or not Layer.is_supported():
            return fallback("GTK layer shell unsupported")
    except ImportError as error:
        # Report which platform boundary is absent without losing the regular
        # shell fallback. The module name is enough; don't dump paths/env.
        return fallback("GTK bootstrap import unavailable at " + bootstrap_stage + " (" + str(error.name or "dependency") + ")")
    except ValueError as error:
        # GI namespace/version errors carry their toolkit name. Keep the
        # fallback honest and report the exact bounded native failure.
        return fallback("GTK introspection unavailable at " + bootstrap_stage + " (" + str(error)[:180] + ")")
    runtime = base_env.get("XDG_RUNTIME_DIR")
    if not runtime:
        return fallback("private runtime directory unavailable")

    try:
        from startup_overlay_visual import (SIZE, EXPANDED, MARGINS, POCKET, DISCLOSE, CLOSE,
                                            palette, cross_glyph, render)
    except ImportError:
        return fallback("startup appearance files unavailable")
    colors = palette(args.path)
    glyph = cross_glyph(args.path)
    try:
        private_directory = tempfile.TemporaryDirectory(prefix="pa-load-",dir=runtime)
    except OSError:
        return fallback("private runtime directory unavailable")
    with private_directory as directory:
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as listener:
            endpoint = str(Path(directory) / "r")
            try:
                listener.bind(endpoint)
                listener.listen(8)
                listener.setblocking(False)
            except OSError:
                listener.close()
                private_directory.cleanup()
                return fallback("private readiness socket unavailable")
            launch_env = dict(base_env)
            token = secrets.token_hex(32)
            generation = secrets.token_hex(16)
            launch_env.update({TOKEN:token, ENDPOINT:endpoint, HELPER:str(Path(__file__).resolve()), GENERATION:generation})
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
            report = StartupReport(time.monotonic_ns())
            expanded = False
            close_pressed = False
            dismissed = False
            painted = False
            # GTK drawing and frame presentation are separate from readiness
            # receipts. Never destroy the bootstrap on the same tick that
            # receives the final rail state; the last visible bar may be 55%.
            drawn_state = None
            presented_state = None
            terminal_painted = False
            finished = False
            target = None
            exit_seen = False
            previous = None
            waiting_since = None
            announced = None
            user_closed = False
            report_written = False
            receipt_failed = False

            def announce():
                nonlocal announced
                line = f"{report.main_percent()}% // {report.label()}"
                if line != announced:
                    announced = line
                    print(f"POST APOLLO STARTUP // {line}", flush=True)

            def draw(widget, cr):
                nonlocal drawn_state
                try:
                    now = time.monotonic_ns()
                    render(cr, cairo, colors, report.elapsed(now), report.label(),
                           report.main_percent(), report.panel_count(),
                           tuple(report.rows(now)) if expanded else None,
                           failed=report.is_failed, close_pressed=close_pressed, glyph=glyph,
                           milestone_summary=milestones.summary(report.milestones))
                    drawn_state = (report.main_percent(), report.ended is not None)
                except Exception:
                    traceback.print_exc()
                return False

            def quit_overlay(reason):
                """Close the overlay; Quickshell keeps running in its own session."""
                nonlocal finished
                if finished:
                    return False
                finished = True
                print(f"POST APOLLO STARTUP // {reason}", flush=True)
                try:
                    win.destroy()
                except Exception:
                    traceback.print_exc()
                Gtk.main_quit()
                return False

            def dismiss(reason, manual=False):
                """Hide bootstrap only; authenticated readiness collection continues."""
                nonlocal dismissed, user_closed
                dismissed = True
                user_closed = user_closed or manual
                try:
                    win.hide()
                except Exception:
                    traceback.print_exc()
                print(f"POST APOLLO STARTUP // {reason}; measurement continues", flush=True)
                if manual and report.ended is not None and report_written:
                    return quit_overlay("measured failure receipt retained; user closed")
                return False

            def apply_input_shape():
                window = win.get_window()
                if window:
                    # Default click-through except the controls. The open
                    # menu gets only its card, never the rest of the screen.
                    if expanded:
                        region = cairo.Region(cairo.RectangleInt(*POCKET))
                    else:
                        region = cairo.Region([cairo.RectangleInt(*DISCLOSE), cairo.RectangleInt(*CLOSE)])
                    window.input_shape_combine_region(region, 0, 0)

            def set_expanded(value):
                nonlocal expanded
                expanded = value
                size = EXPANDED if expanded else SIZE
                area.set_size_request(*size)
                win.resize(*size)
                apply_input_shape()
                area.queue_draw()
                return True

            def hit(rect, event):
                x, y, w, h = rect
                return x <= event.x < x+w and y <= event.y < y+h

            def press(widget, event):
                nonlocal close_pressed
                if event.button == 1 and hit(CLOSE, event):
                    close_pressed = True
                    area.queue_draw()
                return False

            def release(widget, event):
                nonlocal close_pressed
                if event.button != 1:
                    return False
                was_pressed, close_pressed = close_pressed, False
                try:
                    if hit(CLOSE, event):
                        dismiss("closed by the user; Quickshell left running", manual=True)
                        return True
                    if was_pressed:
                        area.queue_draw()
                    if hit(DISCLOSE, event):
                        return set_expanded(not expanded)
                except Exception:
                    traceback.print_exc()
                return False

            def previous_instances():
                try:
                    listed = subprocess.run([command, "list", "--path", shell_path, "--json"],
                                            env=base_env, capture_output=True, text=True, timeout=3)
                    return [int(entry["pid"]) for entry in json.loads(listed.stdout)]
                except (OSError, subprocess.SubprocessError, ValueError, KeyError, TypeError):
                    # "No running instances" is plain text, not JSON.
                    return []

            def start_target():
                nonlocal target, previous, waiting_since
                if finished or target is not None or report.ended is not None:
                    return
                now = time.monotonic_ns()
                if previous is None:
                    # exec_always may have only just signalled the previous
                    # shell; --no-duplicate would refuse while it lives.
                    previous = previous_instances()
                    waiting_since = now
                previous = [pid for pid in previous if alive(pid)]
                if previous:
                    report.waiting = "Waiting for the previous Quickshell to exit"
                    if (now - waiting_since) / 1e9 >= PREVIOUS_EXIT_LIMIT_S:
                        report.stop("Quickshell already running // not started", now)
                    return
                try:
                    target = subprocess.Popen(argv, env=launch_env,
                                              start_new_session=True)
                    report.spawned(time.monotonic_ns())
                except OSError:
                    report.stop("Could not start Quickshell", time.monotonic_ns())

            def realize(widget):
                apply_input_shape()
                clock=widget.get_frame_clock()
                def after_paint(frame_clock):
                    nonlocal painted, presented_state, terminal_painted
                    if drawn_state is None or not win.get_mapped():
                        return
                    painted = True
                    if drawn_state != presented_state:
                        presented_state = drawn_state
                        percent, terminal = presented_state
                        print(f"POST APOLLO STARTUP FRAME // {percent}% // terminal={terminal}", flush=True)
                        if terminal:
                            terminal_painted = True
                clock.connect("after-paint",after_paint)
                clock.request_phase(Gdk.FrameClockPhase.PAINT)

            def mapped(widget):
                # GTK's layer-window backend can replace the native surface
                # during map, so set the input shape after map as well.
                GLib.idle_add(apply_input_shape)
                widget.get_frame_clock().request_phase(Gdk.FrameClockPhase.PAINT)
                area.queue_resize()

            def step():
                nonlocal exit_seen, report_written, receipt_failed
                if finished:
                    return False
                now = time.monotonic_ns()
                if target is None:
                    if not painted and not dismissed and (now - report.start) / 1e9 >= FIRST_PAINT_LIMIT_S:
                        # A compositor that never paints must not block startup.
                        print("POST APOLLO STARTUP // overlay did not paint; continuing without it", flush=True)
                        dismiss("overlay did not paint; Quickshell left running")
                    if painted or dismissed:
                        start_target()

                else:
                    for _ in range(8):
                        state = verified_state(listener, token, target)
                        if state is None:
                            break
                        if state:
                            report.snapshot(*state[:3], time.monotonic_ns(),
                                            observations=state[3] if len(state) == 4 else None)
                    status = target.poll()
                    if status is not None and not exit_seen:
                        exit_seen = True
                        if not report.ready:
                            report.stop(f"Quickshell exited ({status}) // load failed", time.monotonic_ns())
                if report.ended is None and (now-report.start)/1e9>=REPORT_LIMIT_S:
                    report.stop("Readiness not verified within 10 minutes", time.monotonic_ns())
                announce()
                if report.ended is not None:
                    # Completion belongs to the real notification manager.
                    # Finish presenting the terminal bootstrap frame BEFORE
                    # handing off the receipt, avoiding a stale partial bar.
                    # The existing paint watchdog only escapes a compositor
                    # that cannot present a frame; this is not a popup timer.
                    if not dismissed and not terminal_painted:
                        area.queue_draw()
                        if (now - report.ended) / 1e9 < FIRST_PAINT_LIMIT_S:
                            return True
                        print("POST APOLLO STARTUP // terminal frame not presented; handing off measured receipt", flush=True)
                    # A failed/dead child cannot display the notification.
                    # Keep its actual terminal red report until explicitly
                    # closed; the next healthy shell imports the stored
                    # receipt without a duplicate popup if already presented.
                    orphan_failure = (report.is_failed and terminal_painted
                                      and (target is None or target.poll() is not None))
                    if not report_written and not receipt_failed:
                        try:
                            from startup_notification_receipts import from_report, write
                            write(from_report(report,generation,user_closed or orphan_failure))
                            report_written=True
                        except (OSError, ValueError, ImportError):
                            # The existing report remains truthful; never imply
                            # durable storage if the private receipt is refused.
                            if not receipt_failed:
                                print("POST APOLLO STARTUP // notification receipt storage refused",file=sys.stderr,flush=True)
                                receipt_failed=True
                            # Leave the measured overlay closable on storage failure.
                            if dismissed:
                                return quit_overlay("notification receipt refused; hidden")
                            area.queue_draw()
                            return True
                    if receipt_failed:
                        if dismissed:return quit_overlay("notification receipt refused; hidden")
                        return True
                    if orphan_failure and not dismissed:
                        print("POST APOLLO STARTUP // failed terminal frame retained; close to dismiss", flush=True)
                        # Stop the collection timer; the GTK Close control
                        # still runs, and a dead shell cannot take custody.
                        return False
                    return quit_overlay("measured terminal receipt handed to Apollo")
                if not dismissed:
                    area.queue_draw()
                return True

            def tick():
                # One failed step must never freeze the bar or the close button.
                try:
                    return step()
                except Exception:
                    traceback.print_exc()
                    return not finished

            # GTK must receive the press to dispatch the matching Wayland
            # release to this drawing area. The input region stays bounded.
            area.add_events(Gdk.EventMask.BUTTON_PRESS_MASK | Gdk.EventMask.BUTTON_RELEASE_MASK)
            area.connect("button-press-event", press)
            area.connect("button-release-event", release)
            area.connect("draw",draw)
            win.connect("realize",realize)
            win.connect("map",mapped)
            GLib.timeout_add(33,tick)
            win.show_all()
            Gtk.main()
            return 1 if report.is_failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
