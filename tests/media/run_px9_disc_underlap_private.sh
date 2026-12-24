#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px9-underlap-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/Px9DiscUnderlapNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1700x1300\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1 PA_PX9_UNDERLAP_CAPTURE="$run"
timeout 40s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -70 "$run/result.log"; exit 1; }
rg "PX9_UNDERLAP_(POINTS|NATIVE_PASS)" "$run/result.log"
' native "$run"
python3 - "$run" <<'PY2'
import json, pathlib, sys
from PIL import Image
run=pathlib.Path(sys.argv[1])
line=next(line for line in (run/"result.log").read_text().splitlines() if "PX9_UNDERLAP_POINTS" in line)
p=json.loads(line.split("PX9_UNDERLAP_POINTS ",1)[1])
def green(im,x,y):
    r,g,b,*_=im.getpixel((x,y))
    return g>150 and g>r+40 and g>b+30
new=Image.open(run/"full-circle.png").convert("RGBA")
old=Image.open(run/"old-clip.png").convert("RGBA")
for im in (new,old):
    assert im.width>p["gapX"] and im.height>p["y"]
assert green(new,p["gapX"],p["y"]), (p,new.getpixel((p["gapX"],p["y"])))
assert not green(old,p["gapX"],p["y"]), (p,old.getpixel((p["gapX"],p["y"])))
assert not green(new,p["insidePx5"],p["y"]), (p,new.getpixel((p["insidePx5"],p["y"])))
print("PASS alternate rotor paints gap without painting over PX5")
PY2
if [[ -n ${PA_PX9_UNDERLAP_OUT:-} ]]; then cp "$run"/{full-circle,old-clip}.png "$PA_PX9_UNDERLAP_OUT"/; fi
