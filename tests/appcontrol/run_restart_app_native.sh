#!/usr/bin/env bash
set -euo pipefail
work="$(mktemp -d)"
fixture="$PWD/ci-app-restart-native.qml"
sway_pid=""
child_pid=""
cleanup() {
    if [ -n "$child_pid" ]; then
        if jobs -pr | grep -Fxq "$child_pid"; then kill "$child_pid" 2>/dev/null || true; fi
        wait "$child_pid" 2>/dev/null || true
    fi
    if [ -n "$sway_pid" ]; then kill "$sway_pid" 2>/dev/null || true; fi
    rm -f "$fixture"
    if [ "${PA_KEEP_RESTART_TEST:-0}" = 1 ]; then echo "RESTART_NATIVE_LOG=$work"; else rm -rf "$work"; fi
}
trap cleanup EXIT
chmod 755 "$work"
mkdir -p "$work"/{home,runtime,data/applications,config,cache,empty,private,bin}
chmod 700 "$work/runtime"
# Unrelated installed Flatpak/Bottles catalog discovery must not open anything.
printf '%s\n' '#!/bin/sh' 'exit 1' >"$work/bin/flatpak"
chmod 755 "$work/bin/flatpak"
export PATH="$work/bin:$PATH"
cat >"$work/private/child.py" <<'PY'
import pathlib,signal,sys,time
d=pathlib.Path(sys.argv[1])
ready=d/"ready"; exited=d/"exited"; replacement=d/"replacement"
if ready.exists():
    replacement.write_text("after" if exited.exists() else "early")
    sys.exit(0)
def term(*_):
    time.sleep(.3);exited.write_text("yes");sys.exit(0)
signal.signal(signal.SIGTERM,term)
ready.write_text("yes")
while True: time.sleep(.1)
PY
printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=PA Restart Fixture' "Exec=/usr/bin/python3 $work/private/child.py $work/private" 'Terminal=false' >"$work/data/applications/org.example.PARestart.desktop"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1600x1000' >"$work/sway.conf"
if [ "$(id -u)" = 0 ]; then
    chown -R nobody "$work/home" "$work/runtime"
    install -m 755 "$(command -v sway)" "$work/sway-headless"
    runuser -u nobody -- env HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman "$work/sway-headless" --config "$work/sway.conf" >"$work/sway.log" 2>&1 &
else
    env -u SWAYSOCK -u WAYLAND_DISPLAY -u DISPLAY HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman sway --config "$work/sway.conf" >"$work/sway.log" 2>&1 &
fi
sway_pid="$!"
socket=""
for _ in {1..60}; do socket="$(find "$work/runtime" -type s -name 'wayland-*' -print -quit)"; [ -z "$socket" ] || break; sleep .25; done
[ -n "$socket" ] || { cat "$work/sway.log"; exit 1; }
export HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_DATA_DIRS="$work/empty" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$(basename "$socket")" DISPLAY=
unset SWAYSOCK DBUS_SESSION_BUS_ADDRESS
export SWAYSOCK="$(find "$work/runtime" -type s -name 'sway-ipc.*.sock' -print -quit)"
if [ "${1:-rhi}" = software ]; then export QT_QUICK_BACKEND=software; else unset QT_QUICK_BACKEND; export QSG_RHI_BACKEND=opengl; fi
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system" PA_RESTART_DIR="$work/private" XDG_SESSION_ID=pa-synthetic
/usr/bin/python3 "$work/private/child.py" "$work/private" &
child_pid="$!"
for _ in {1..80}; do [ ! -f "$work/private/ready" ] || break; sleep .05; done
test -f "$work/private/ready"
export PA_RESTART_PID="$child_pid"
read -r PA_RESTART_BIRTH PA_RESTART_COMM < <(/usr/bin/python3 -c 'import sys,pathlib; raw=pathlib.Path("/proc/"+sys.argv[1]+"/stat").read_text(); end=raw.rfind(")"); print(raw[end+2:].split()[19],raw[raw.index("(")+1:end])' "$child_pid")
export PA_RESTART_BIRTH PA_RESTART_COMM
cp tests/fixtures/AppControlRestartAppNative.qml "$fixture"
timeout 100s dbus-run-session quickshell --no-color -p "$fixture" |& tee "$work/native.log"
if grep -q APP_RESTART_FAIL "$work/native.log"; then exit 1; fi
grep -q APP_RESTART_NATIVE_PASS "$work/native.log"
test "$(cat "$work/private/replacement")" = after
wait "$child_pid"; child_pid=""
