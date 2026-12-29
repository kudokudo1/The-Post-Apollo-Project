#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_SWATCH_CONTRAST_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-swatch-contrast.XXXXXX)
trap 'rm -rf -- "$d"' EXIT
unshare -Urnp --fork --mount-proc bash -s -- "$d" "$root" <<'ISOLATED'
set -euo pipefail
d=$1 root=$2
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
export HOME="$d" XDG_RUNTIME_DIR="$d" PIPEWIRE_RUNTIME_DIR="$d"
export XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/no-system-bus"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$d/no-session-bus"
export PULSE_SERVER="unix:$d/no-pulse"
export PIPEWIRE_REMOTE="no-pipewire"
unset DISPLAY WAYLAND_DISPLAY
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
mkdir "$d/candidate" "$d/bin"
printf '%s\n' '#!/usr/bin/sh' 'exit 96' > "$d/bin/git"
cp "$d/bin/git" "$d/bin/gh"
chmod +x "$d/bin/git" "$d/bin/gh"
export PATH="$d/bin:$PATH" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
unset GH_TOKEN GITHUB_TOKEN GH_CONFIG_DIR
for entry in widgets components scripts assets services modules; do ln -s "$root/$entry" "$d/candidate/$entry"; done
cp "$root/tests/fixtures/CreationStationContrastSwatchNative.qml" "$d/candidate/shell.qml"
printf 'output HEADLESS-1 mode 1920x1200\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
export SWAYSOCK=$(compgen -G "$d/sway-ipc*.sock" | head -n1)
export QT_QUICK_BACKEND=software PA_SWATCH_CAPTURE="$d"
if ! timeout 18s qs --path "$d/candidate" >"$d/cpu.log" 2>&1; then
    cat "$d/cpu.log" >&2
    exit 1
fi
rg 'SWATCH_CONTRAST_NATIVE_PASS' "$d/cpu.log"
python3 - "$d" <<'PYPIXELS'
from pathlib import Path
import re
import sys
from PIL import Image
root=Path(sys.argv[1])
custom=re.search(r"SWATCH_CUSTOM_HEX (#[0-9A-Fa-f]{6})",(root/"cpu.log").read_text()).group(1)
for name,ink,dark in [
    ("black","#1B0623",True),("dark","#16051F",True),("white","#DCF3FA",False),
    ("custom",custom,True),("imported","#102030",True),("font-ink","#102030",True),
    ("font-halo","#102030",True),("positive","#102030",True),("positive-source","#102030",True)]:
    with Image.open(root/(name+".png")) as source:
        img=source.convert("RGBA")
        x=img.width//2;y=img.height//2
        rgba=tuple(bytes.fromhex(ink[1:]))+(255,)
        assert img.getpixel((x,y))==rgba,(name,"ink center",img.getpixel((x,y)),rgba)
        assert all(img.getpixel(point)==rgba for point in [(x-5,y),(x+5,y),(x,y-5),(x,y+5)]),(name,"four star points")
        for point in [(x-5,y-5),(x+5,y-5),(x-5,y+5),(x+5,y+5)]:
            surround=img.getpixel(point)
            assert surround == (199,208,210,255) if dark else surround[3]==0,(name,"contrast backing",surround)
print("PASS: exact center and four-point silhouette; dark neutral surround, light transparent surround")
PYPIXELS
ISOLATED
