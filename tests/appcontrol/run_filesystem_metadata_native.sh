#!/usr/bin/env bash
set -euo pipefail
work="$(mktemp -d)"
fixture="$PWD/ci-cpuplus-filesystem-metadata.qml"
sway_pid=""
cleanup() {
    if [ -n "$sway_pid" ]; then kill "$sway_pid" 2>/dev/null || true; fi
    rm -f "$fixture"
    if [ "${PA_KEEP_STORAGE_META_TEST:-0}" = 1 ]; then echo "STORAGE_METADATA_LOG=$work"; else rm -rf "$work"; fi
}
trap cleanup EXIT
chmod 755 "$work"
mkdir -p "$work"/{home,runtime,data,config,cache,empty,state,out}
chmod 700 "$work/runtime"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1920x1080' >"$work/sway.conf"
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
export HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_DATA_DIRS="$work/empty" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$(basename "$socket")" DISPLAY=
unset SWAYSOCK DBUS_SESSION_BUS_ADDRESS
if [ "${1:-rhi}" = software ]; then export QT_QUICK_BACKEND=software; else unset QT_QUICK_BACKEND; export QSG_RHI_BACKEND=opengl; fi
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system" PA_MANIFEST_OUT="$work/out"
cp tests/fixtures/CpuPlusFilesystemMetadataNative.qml "$fixture"
timeout 80s dbus-run-session quickshell --no-color -p "$fixture" |& tee "$work/native.log"
if grep -q STORAGE_METADATA_FAIL "$work/native.log"; then exit 1; fi
grep -q STORAGE_METADATA_NATIVE_PASS "$work/native.log"
python3 - "$work/out/metadata.png" <<'PY'
from PIL import Image
import sys
im = Image.open(sys.argv[1]).convert("RGBA")
w,h = im.size
red=(209,96,65,255)
# Whole border spans the width; inside it, measure the exact flat fill
# and verify the unallocated tail remains transparent, not full red.
candidates=[]
for y in range(2,h-2):
    if im.getpixel((0,y)) == red and im.getpixel((w-1,y)) == red:
        solid=sum(im.getpixel((x,y))==red for x in range(3,w-3))
        if 0.94*(w-6) <= solid <= 0.98*(w-6) and im.getpixel((w-8,y))[3] < 60:
            candidates.append(y)
assert candidates, "missing exact red measured fill and transparent tail"
print("STORAGE_METADATA_PIXEL_PASS")
PY
