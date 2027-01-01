#!/usr/bin/env python3
"""Actual full Quickshell root in disposable offline Docker only.
No production shell restart, real service login, host sockets, or private data.
Timing output is a strict allowlist, not the underlying shell log.
"""
from __future__ import annotations
import argparse
from collections import Counter
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import tempfile
import time

IDS = {
    "appcontrol-host", "media", "camera", "hospital", "finance-host", "git-host",
    "company-network", "tasks", "forest", "apollo-hub", "network", "cpuplus",
    "weather", "volume", "social", "time", "notifications", "trash", "tomograph",
    "projector", "creation-station", "music-creation-station", "soul", "cherry",
    "credenza", "power", "shell-completed", "event-loop", "top-assigned", "top-mapped",
    "top-frame", "dock-assigned", "dock-mapped", "dock-frame", "rails-ready",
    "finance-prewarm", "git-prewarm",
}
EVENT = re.compile(r"STARTUP_MILESTONE // ([a-z-]{1,28}) // from-first-ms=(\d{1,6})\b")
LIFECYCLE = re.compile(r"WIDGET_LIFECYCLE // shell // (event-loop|rails-rendered) // ms=(\d{1,7})\b")
GTK = re.compile(r"POST APOLLO STARTUP FRAME // (\d{1,3})% // terminal=(True|False)")
# Fixed diagnostic category names only. No paths, provider identities, or raw text.
QML_TYPE = re.compile(r"\bType ([A-Z][A-Za-z0-9_]{0,63}) unavailable\b")
QML_MODULE = re.compile(r'module "([A-Za-z0-9_.]{1,80})" is not installed')
SCENE_LOOP = re.compile(r"(?:Frame rendered with '[A-Za-z-]+' renderloop|frame rendered) in (\d+)ms, polish=(\d+), sync=(\d+), render=(\d+), swap=(\d+), (?:perWindowFrameDelta|frameDelta)=(\d+)")
SOURCE = re.compile(r"(?:/|@)([A-Za-z0-9_]{1,80}\.qml):\d+")


def summarize(log: str, *, variant: str, elapsed_ms: int, exit_code: int, timed_out: bool) -> dict:
    marks = []
    seen = set()
    for key, digits in EVENT.findall(log):
        value = int(digits)
        if key in IDS and key not in seen and 0 <= value <= 600_000:
            seen.add(key)
            marks.append({"id": key, "ms": value})
    timing = {key: int(value) for key, value in LIFECYCLE.findall(log)}
    frames = [{"percent": int(p), "terminal": t == "True"} for p, t in GTK.findall(log) if int(p) <= 100]
    # Bootstrap and coordinator must both witness the terminal frame. No
    # 'worked' result for partial loads, fallback, syntax error or timeout.
    terminal = any(x == {"percent": 100, "terminal": True} for x in frames)
    handed_off = "measured terminal receipt handed to Apollo" in log
    fallback = "STARTUP OVERLAY UNAVAILABLE:" in log
    ready = (not timed_out and exit_code == 0 and terminal and handed_off
             and not fallback and {"event-loop", "top-frame", "dock-frame", "rails-ready"} <= seen
             and "event-loop" in timing and "rails-rendered" in timing)
    timeline = {x["id"]: x["ms"] for x in marks}
    gap = timeline.get("rails-ready", -1) - timeline.get("event-loop", -1) if ready else None
    if ready and (gap is None or gap < 0 or any(x["ms"] > y["ms"] for x, y in zip(marks, marks[1:]))):
        ready = False; gap = None
    scene=[list(map(int,x)) for x in SCENE_LOOP.findall(log)]
    scene_summary={"count":len(scene),"maxFrameMs":max((x[0] for x in scene),default=None),"maxPolishMs":max((x[1] for x in scene),default=None),"maxSyncMs":max((x[2] for x in scene),default=None),"maxRenderMs":max((x[3] for x in scene),default=None)}
    return {
        "variant": variant, "ready": ready, "elapsedMs": elapsed_ms, "exitCode": exit_code,
        "timedOut": timed_out, "overlayFallback": fallback, "actualTerminalFrame": terminal,
        "receiptHandedOff": handed_off, "eventLoopToRailsMs": gap,
        "lifecycle": timing, "milestones": marks, "gtkFrames": frames[-32:],
        "nonBindableWarnings": log.count("depends on non-bindable properties:"),
        "qmlWarningSources": dict(Counter(SOURCE.findall(log)).most_common(12)),
        "unavailableQmlTypes": sorted(set(QML_TYPE.findall(log)))[:16],
        "missingQmlModules": sorted(set(QML_MODULE.findall(log)))[:16],
        "quickshellConfigurationFailed": "Failed to load configuration" in log,
        "sceneTiming":scene_summary,
    }


def wait_sway(sway: subprocess.Popen, runtime: Path) -> tuple[Path, Path]:
    deadline = time.monotonic()+15
    while time.monotonic() < deadline:
        if sway.poll() is not None:
            raise RuntimeError("Private headless Sway exited before creating sockets")
        displays = [p for p in runtime.glob("wayland-*") if p.is_socket()]
        ipcs = [p for p in runtime.glob("sway-ipc*.sock") if p.is_socket()]
        if len(displays) == len(ipcs) == 1:
            return displays[0], ipcs[0]
        time.sleep(.1)
    raise RuntimeError("Private headless Sway socket deadline")


def retire_only_owned_group(proc: subprocess.Popen | None):
    if proc is not None and proc.poll() is None:
        try:
            os.killpg(proc.pid, signal.SIGTERM)
            proc.wait(timeout=3)
        except (ProcessLookupError, subprocess.TimeoutExpired):
            try: os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError: pass
            proc.wait(timeout=3)



def marker(log: str, name: str):
    values=re.findall(re.escape(name)+r" (\{[^\n]*\})",log)
    if len(values)!=1:return None
    try:return json.loads(values[0])
    except (ValueError,TypeError):return None


def prepare_pointer(scene: Path, base: Path, env: dict) -> Path:
    source=(scene/"tests/startup/virtual_pointer.c").read_text()
    before=' wl_proxy_marshal_flags(p,2,NULL,1,0,ms(),BTN_LEFT,0u);'
    if source.count(before)!=1:raise RuntimeError("Exact virtual pointer release seam changed")
    instrument=' struct timespec wall; clock_gettime(CLOCK_REALTIME,&wall); printf("FULL_GIT_RELEASE_WALL_MS %llu\\n",(unsigned long long)wall.tv_sec*1000ull+wall.tv_nsec/1000000); fflush(stdout);\n'
    pointer_src=base/"pointer.c";pointer_src.write_text(source.replace(before,instrument+before,1))
    pointer=base/"pointer"
    flags=subprocess.check_output(["pkg-config","--cflags","--libs","wayland-client"],env=env,text=True).split()
    compiled=subprocess.run(["cc","-O2","-o",str(pointer),str(pointer_src),*flags],env=env,capture_output=True,text=True,timeout=15)
    if compiled.returncode:
        raise RuntimeError("Private virtual pointer compilation failed (exit %d)" % compiled.returncode)
    return pointer


def git_click(out_path: Path, scene: Path, base: Path, env: dict) -> dict:
    # After actual 100% terminal frame; no injection at all in no-click runs.
    initial=out_path.read_text(errors="replace")
    face=marker(initial,"FULL_GIT_POINTER_FACE")
    if not face or "FULL_GIT_CLICK_FAIL" in initial:
        return {"ready":False,"reason":"Actual cold Git dock face unavailable after rails"}
    try:
        x,y,w,h=(int(face[k]) for k in ("x","y","width","height"))
    except (KeyError,ValueError,TypeError):return {"ready":False,"reason":"Invalid native dock geometry"}
    if not (0<=x<w<=10000 and 0<=y<h<=10000):return {"ready":False,"reason":"Dock outside private output"}
    pointer=base/"pointer"
    if not pointer.is_file():return {"ready":False,"reason":"Private virtual pointer preflight absent"}
    wall_before=time.time_ns();mono_before=time.monotonic_ns()
    completed=subprocess.run([str(pointer),str(x),str(y),str(w),str(h)],env=env,capture_output=True,text=True,timeout=5)
    send=re.search(r"FULL_GIT_RELEASE_WALL_MS (\d+)",completed.stdout)
    if completed.returncode or not send:return {"ready":False,"reason":"Native virtual pointer failed"}
    deadline=time.monotonic()+50
    while time.monotonic()<deadline:
        text=out_path.read_text(errors="replace")
        handler=marker(text,"FULL_GIT_DOCK_HANDLER");controls=marker(text,"FULL_GIT_CONTROLS");data=marker(text,"FULL_GIT_LOCAL_READY")
        if "FULL_GIT_CLICK_FAIL" in text:return {"ready":False,"reason":"Duplicate/noncold Git test event"}
        if handler and controls and data:
            if abs((time.time_ns()-wall_before)-(time.monotonic_ns()-mono_before))>20_000_000:
                return {"ready":False,"reason":"Clock changed; release-to-handler comparison invalid"}
            input_handler=handler["wallMs"]-int(send.group(1))
            controls_delta=controls["elapsedMs"]-handler["elapsedMs"]
            data_delta=data["elapsedMs"]-handler["elapsedMs"]
            if min(input_handler,controls_delta,data_delta)<0:
                return {"ready":False,"reason":"Invalid event ordering"}
            return {"ready":True,"releaseToDockHandlerMs":input_handler,"dockHandlerToActualControlsFrameMs":controls_delta,
                    "dockHandlerToExactLocalFixtureDataMs":data_delta}
        time.sleep(.05)
    return {"ready":False,"reason":"Actual fixture controls/data deadline", "dockHandlerObserved":bool(handler),
            "controlsFrameObserved":bool(controls),"fixtureDataObserved":bool(data)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--variant", required=True, choices=("baseline", "glow-fix"))
    parser.add_argument("--scene", type=Path, default=Path("/scene"))
    parser.add_argument("--click", action="store_true", help="only explicit separately instrumented click trial")
    parser.add_argument("--scene-timing",action="store_true",help="extra diagnostic pass; not comparable with no-probe baselines")
    parser.add_argument("--backend", choices=("software", "rhi"), default="rhi")
    args = parser.parse_args()
    # Explicit CI/container gate, never point this at a normal host checkout.
    if os.environ.get("PA_FULL_STARTUP_DISPOSABLE") != "offline-docker-ci" or not Path("/.dockerenv").exists() or os.geteuid() == 0:
        raise SystemExit("Requires explicitly isolated unprivileged Docker benchmark")
    if (args.scene.resolve() != Path("/scene") or not (args.scene/"shell.qml").is_file()
            or not (os.statvfs(args.scene).f_flag & os.ST_RDONLY)):
        raise SystemExit("Expected exact read-only /scene/shell.qml")
    # Docker --network none should expose only loopback. Refuse on mismatch.
    if {x.name for x in Path("/sys/class/net").iterdir()} != {"lo"}:
        raise SystemExit("External network interface present; refuse benchmark")
    # No host IPC and no inherited credential-bearing environment.
    with tempfile.TemporaryDirectory(prefix="pa-full-startup-", dir="/tmp") as temp:
        base=Path(temp)
        for name in ("home", "runtime", "data", "config", "cache", "state"):
            (base/name).mkdir(mode=0o700)
        runtime=base/"runtime"
        env={
            "PATH":"/usr/local/bin:/usr/bin:/bin", "HOME":str(base/"home"), "USER":"benchmark",
            "LOGNAME":"benchmark", "LANG":"C.UTF-8", "LC_ALL":"C.UTF-8",
            "XDG_RUNTIME_DIR":str(runtime), "XDG_DATA_HOME":str(base/"data"),
            "XDG_CONFIG_HOME":str(base/"config"), "XDG_CACHE_HOME":str(base/"cache"),
            "XDG_STATE_HOME":str(base/"state"), "XDG_CURRENT_DESKTOP":"sway", "XDG_SESSION_TYPE":"wayland",
            "DBUS_SYSTEM_BUS_ADDRESS":f"unix:path={base}/no-system-bus", "DISPLAY":"",
            "WLR_BACKENDS":"headless", "WLR_HEADLESS_OUTPUTS":"1", "WLR_RENDERER":"pixman", "WLR_LIBINPUT_NO_DEVICES":"1",
            "QT_QPA_PLATFORM":"wayland", "QT_QUICK_BACKEND":args.backend, "QSG_RHI_BACKEND":"opengl", "LIBGL_ALWAYS_SOFTWARE":"1",
            "GDK_BACKEND":"wayland", "QML_DISABLE_DISK_CACHE":"1", "QS_DISABLE_FILE_WATCHER":"1",
            "POST_APOLLO_AUTO_WIDGET_HOTKEYS":"0", "POST_APOLLO_PREWARM_WIDGETS":"",
            "POST_APOLLO_STARTUP_COLD_WIDGETS":"appcontrol,git,finance",
            "POST_APOLLO_SUBPROCESS_LAG_PROBE":"1", "GTK_USE_PORTAL":"0", "QT_USE_PORTAL":"0",
        }
        # dbus-run-session created a private bus inside this disposable
        # container. No other environment state is inherited.
        bus=os.environ.get("DBUS_SESSION_BUS_ADDRESS", "")
        if not bus.startswith("unix:"):
            raise SystemExit("Missing private session bus")
        env["DBUS_SESSION_BUS_ADDRESS"]=bus
        if args.scene_timing:
            env["QSG_RENDER_TIMING"]="1"
            env["QT_LOGGING_RULES"]="qt.scenegraph.time.renderloop.debug=true;qt.scenegraph.time.renderer.debug=true"
        # Preflight the exact same runtime profile, before spending time
        # compiling the full QML root. Never fall back to a privileged Sway.
        sway_binary="/usr/local/bin/pa-benchmark-sway"
        try:
            witness=subprocess.run([sway_binary,"--version"],env=env,capture_output=True,text=True,timeout=5)
            if witness.returncode:
                raise RuntimeError("Private Sway executable preflight failed")
            if args.click:
                prepare_pointer(args.scene,base,env)
        except (OSError, subprocess.SubprocessError, RuntimeError) as error:
            print("FULL_STARTUP_RESULT "+json.dumps({"variant":args.variant,"ready":False,
                  "backend":args.backend,"preflightFailed":True,"reason":type(error).__name__,
                  "errno":getattr(error,"errno",None)}),flush=True)
            return 1
        print("FULL_NATIVE_PREFLIGHT_OK",flush=True)
        if args.click:
            fixture=base/"home"/".config"/"quickshell";fixture.mkdir(parents=True)
            for cmd in (["git","init","-q","-b","main",str(fixture)],
                        ["git","-C",str(fixture),"config","user.name","Synthetic Startup Fixture"],
                        ["git","-C",str(fixture),"config","user.email","fixture@example.invalid"]):
                subprocess.run(cmd,env=env,check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            for n in (1,2):
                (fixture/"fixture.txt").write_text(f"Fixture {n}\n")
                subprocess.run(["git","-C",str(fixture),"add","fixture.txt"],env=env,check=True)
                subprocess.run(["git","-C",str(fixture),"commit","-qm",f"Synthetic fixture {n}"],env=env,check=True)
            env["PA_FULL_GIT_FIXTURE_ROOT"]=str(fixture)
            env["POST_APOLLO_GIT_LIFECYCLE_TRACE"]="1"
            if not (args.scene/"shell.qml").read_text().count("FULL_GIT_POINTER_FACE")==1:
                raise SystemExit("Click trial requires the explicit disposable source-copy hook")
        conf=base/"sway.conf"
        conf.write_text("xwayland disable\noutput HEADLESS-1 mode --custom 1920x1080\n")
        sway=None; wrapper=None
        try:
            with (base/"sway.log").open("w") as sway_log:
                try:
                    sway=subprocess.Popen([sway_binary, "--config", str(conf)], env=env,
                                          stdout=sway_log, stderr=subprocess.STDOUT, start_new_session=True)
                    display, ipc=wait_sway(sway, runtime)
                except (OSError, RuntimeError) as error:
                    print("FULL_STARTUP_RESULT "+json.dumps({"variant":args.variant,"ready":False,
                          "backend":args.backend,"preflightFailed":False,"swaySocketReady":False,
                          "reason":type(error).__name__,"errno":getattr(error,"errno",None)}),flush=True)
                    return 1
                print("FULL_NATIVE_SWAY_SOCKET_READY",flush=True)
                env.update(WAYLAND_DISPLAY=display.name, SWAYSOCK=str(ipc), I3SOCK=str(ipc))
                # Actual startup wrapper, actual entire application root, actual
                # GTK terminal frame and authenticated Quickshell receipt.
                out_path=base/"shell.log"
                started=time.monotonic_ns(); timed_out=False
                with out_path.open("w") as output:
                    wrapper=subprocess.Popen(["/usr/bin/python3", "-B", str(args.scene/"scripts/startup_overlay.py"),
                                              "--path", str(args.scene)], cwd=args.scene, env=env,
                                             stdout=output, stderr=subprocess.STDOUT, start_new_session=True)
                    try: code=wrapper.wait(timeout=150)
                    except subprocess.TimeoutExpired:
                        timed_out=True; retire_only_owned_group(wrapper); code=124
                elapsed=(time.monotonic_ns()-started)//1_000_000
                # Wrapper intentionally leaves real shell running. Container
                # teardown retires that private PID namespace; no global kill.
                # Refuse a runaway diagnostic log rather than dumping it.
                if out_path.stat().st_size>32*1024*1024:
                    print('FULL_STARTUP_RESULT {"ready":false,"reason":"diagnostic log exceeded private 32MiB bound"}',flush=True)
                    return 1
                log=out_path.read_text(errors="replace")
                result=summarize(log,variant=args.variant,elapsed_ms=elapsed,exit_code=code,timed_out=timed_out)
                result["backend"]=args.backend
                result["sceneTimingEnabled"]=args.scene_timing
                result["fullShellReady"]=result["ready"]
                if args.click and result["ready"]:
                    click=git_click(out_path,args.scene,base,env)
                    result["gitFirstClick"]=click
                    result["ready"]=bool(click.get("ready"))
                print("FULL_STARTUP_RESULT "+json.dumps(result,separators=(",",":")),flush=True)
                return 0 if result["ready"] else 1
        finally:
            retire_only_owned_group(wrapper)
            retire_only_owned_group(sway)

if __name__ == "__main__":
    raise SystemExit(main())
