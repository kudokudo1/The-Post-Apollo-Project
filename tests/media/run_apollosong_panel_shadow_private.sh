#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/apollosong-panel-shadow-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/ApolloSongPanelShadowNative.qml" "$run/shell.qml"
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
export WAYLAND_DISPLAY=wayland-1 PA_SHADOW_OUT="$run"
for setup in 360:200; do
 width=${setup%:*}; margin=${setup#*:}
 PA_CONTEXT_WIDTH=$width PA_CONTEXT_MARGIN=$margin timeout 40s qs --no-color -p "$run/shell.qml" >"$run/$width.log" 2>&1 || { tail -60 "$run/$width.log"; exit 1; }
 rg "PANEL_SHADOW_(PASS|CASTS)" "$run/$width.log"
done
' native "$run"

# Compare actual transparent Canvas pixels: only the overlapped cord band changes.
python3 - "$run" <<'PYPIX'
from PIL import Image
from pathlib import Path
import sys
root=Path(sys.argv[1]); frames={n:Image.open(root/(n+".png")).convert("RGBA") for n in ["unshaded","shaded","moved","module","raised"]}
base=frames["unshaded"]
assert frames["shaded"].getpixel((80,60))[0]<base.getpixel((80,60))[0], "cast did not darken cable"
assert frames["shaded"].getpixel((30,60))==base.getpixel((30,60)), "distant cable changed"
assert frames["shaded"].getpixel((80,50))==base.getpixel((80,50)), "cast was painted outside cable"
assert frames["moved"].getpixel((80,60))==base.getpixel((80,60)), "old position remained shadowed"
assert frames["moved"].getpixel((140,60))[0]<base.getpixel((140,60))[0], "new position not shadowed"
assert frames["module"].getpixel((80,60))[0]<base.getpixel((80,60))[0], "module profile did not darken cable"
assert frames["module"].getpixel((30,60))==base.getpixel((30,60)), "module profile shaded distant cable"
assert frames["raised"].tobytes()==base.tobytes(), "raised cable incorrectly receives lower panel cast"
print("PASS cord shadow Canvas pixels: local overlap, moving cast, restored shade, untouched raised cable")
PYPIX
