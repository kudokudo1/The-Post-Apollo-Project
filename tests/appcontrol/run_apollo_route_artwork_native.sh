#!/usr/bin/env bash
set -euo pipefail
work="$(mktemp -d)"
fixture="$PWD/ci-apollo-route-artwork-native.qml"
sway_pid=""
cleanup() {
    if [ -n "$sway_pid" ]; then kill "$sway_pid" 2>/dev/null || true; fi
    rm -f "$fixture"
    if [ "${PA_KEEP_APOLLO_TEST:-0}" = 1 ]; then echo "APOLLO_NATIVE_LOG=$work"; else rm -rf "$work"; fi
}
trap cleanup EXIT
chmod 755 "$work"
mkdir -p "$work"/{home,runtime,data/applications,config,cache,empty,private,bin,out,clock}
chmod 700 "$work/runtime"
mkdir "$work/home/pa-canonical-key-fixture"
# Any unintended external launch is a fixture failure; unrelated probes
# return empty and do not open installed applications.
printf '%s\n' '#!/bin/sh' 'exit 1' >"$work/bin/flatpak"
chmod 755 "$work/bin/flatpak"
export PATH="$work/bin:$PATH"
printf '%s\n' '#!/bin/sh' 'touch "$(dirname "$0")/unexpected-launch"' 'exit 1' >"$work/private/ordinary"
cp "$work/private/ordinary" "$work/private/flatpak"
chmod 755 "$work/private/ordinary" "$work/private/flatpak"
printf '%s\n' '<svg xmlns="http://www.w3.org/2000/svg" width="52" height="52"><rect width="52" height="52" fill="#ff0000"/></svg>' >"$work/private/icon.svg"
desktop() { printf '%s\n' '[Desktop Entry]' 'Type=Application' "Name=$2" "Exec=$3" "Icon=$work/private/icon.svg" 'Terminal=false' >"$work/data/applications/$1.desktop"; }
desktop org.gnome.settings "PA Apollo Settings" "$work/private/ordinary"
desktop org.gnome.snapshot "PA Apollo Camera" "$work/private/flatpak run --command=snapshot org.gnome.Snapshot"
desktop us.zoom.Zoom "PA Apollo Zoom" "$work/private/ordinary"
desktop org.example.ExternalCamera "PA External Camera" "$work/private/flatpak run org.example.ExternalCamera"
printf '%s\n' '#!/bin/sh' 'printf "%s\n" "$@" >> "$(dirname "$0")/launch"' >"$work/clock/flatpak"
chmod 755 "$work/clock/flatpak"
desktop org.gnome.clocks "PA Clock" "$work/clock/flatpak run --branch=stable --arch=x86_64 --command=gnome-clocks org.gnome.clocks"
desktop post-apollo-shelf "Post Apollo Shelf" "$work/private/ordinary"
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
for _ in {1..60};do socket="$(find "$work/runtime" -type s -name 'wayland-*' -print -quit)";[ -z "$socket" ]||break;sleep .25;done
[ -n "$socket" ] || { cat "$work/sway.log"; exit 1; }
export HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_DATA_DIRS="$work/empty" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$(basename "$socket")" DISPLAY=
unset SWAYSOCK DBUS_SESSION_BUS_ADDRESS
export SWAYSOCK="$(find "$work/runtime" -type s -name 'sway-ipc.*.sock' -print -quit)"
if [ "${1:-rhi}" = software ]; then export QT_QUICK_BACKEND=software; else unset QT_QUICK_BACKEND; export QSG_RHI_BACKEND=opengl; fi
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system" PA_MANIFEST_OUT="$work/out" XDG_SESSION_ID=pa-synthetic
cp tests/fixtures/AppControlApolloRouteArtworkNative.qml "$fixture"
timeout 100s dbus-run-session quickshell --no-color -p "$fixture" |& tee "$work/native.log"
if grep -q APOLLO_ROUTE_ARTWORK_FAIL "$work/native.log"; then exit 1; fi
grep -q APOLLO_ROUTE_ARTWORK_PASS "$work/native.log"
test ! -e "$work/private/unexpected-launch"
printf '%s\n' run --branch=stable --arch=x86_64 --command=gnome-clocks org.gnome.clocks | cmp - "$work/clock/launch"
/usr/bin/python3 -B - "$work/out" <<'PY'
from pathlib import Path
from PIL import Image
import sys
root=Path(sys.argv[1])
for name in ("settings-detail-board","settings-selector-board"):
    im=Image.open(root/(name+".png")).convert("RGBA")
    assert len(set(im.getdata()))>8, name
    assert any(a>100 and max(r,g,b)-min(r,g,b)>30 for r,g,b,a in im.getdata()),name
for name in ("camera-detail","camera-selector"):
    im=Image.open(root/(name+".png")).convert("RGBA")
    w,h=im.size
    # Genuine hollow lens, not solid star or old theme placeholder.
    assert im.getpixel((w//2,h//2))[3]<70,name
    assert any(a>100 and b>200 and g>200 for r,g,b,a in im.getdata()), name
    assert im.getpixel((0,0))[3]==0,name
for name in ("apollo-launch-star",):
    im=Image.open(root/(name+".png")).convert("RGBA")
    w,h=im.size
    r,g,b,a=im.getpixel((w//2,h//2))
    expected=(237,152,26) if name=="apollo-launch-star" else (220,243,250)
    assert a>200 and all(abs(x-y)<=2 for x,y in zip((r,g,b),expected)),name
    assert all(im.getpixel(p)[3]==0 for p in ((0,0),(w-1,0),(0,h-1),(w-1,h-1))),name
    assert all(im.getpixel(p)[3]>0 for p in ((w//2,h//4),(w//4,h//2),(3*w//4,h//2),(w//2,3*h//4))),name
im=Image.open(root/"appcontrol-open-key.png").convert("RGBA")
w,h=im.size
assert w>h
assert any(a>70 and min(r,g,b)>130 for r,g,b,a in im.getdata())
assert any(a>70 and r>g*1.25 and g>b*1.2 for r,g,b,a in im.getdata())
assert all(im.getpixel(p)[3]==0 for p in ((0,0),(w-1,0),(0,h-1),(w-1,h-1)))
ordinary=Image.open(root/"ordinary-detail-icon.png").convert("RGBA")
assert ordinary.getpixel((2,2))==(255,0,0,255)
print("APOLLO_ROUTE_PIXEL_PASS canonical Settings board, original Launch star, genuine Open key and retained external artwork")
PY
