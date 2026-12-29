#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_POSITIVE_CONTOURS_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-positive-contours.XXXXXX)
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
cp "$root/tests/fixtures/CreationStationPositiveContoursNative.qml" "$d/candidate/shell.qml"
printf 'output HEADLESS-1 mode 1920x1200\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
export SWAYSOCK=$(compgen -G "$d/sway-ipc*.sock" | head -n1)
case "${PA_POSITIVE_CONTOURS_BACKEND:-software}" in
  software) export QT_QUICK_BACKEND=software ;;
  default) unset QT_QUICK_BACKEND ;;
  *) exit 64 ;;
esac
export PA_POSITIVE_CONTOURS_CAPTURE="$d"
if ! timeout 30s qs --path "$d/candidate" >"$d/cpu.log" 2>&1; then
    cat "$d/cpu.log" >&2
    exit 1
fi
rg 'POSITIVE_CONTOURS_NATIVE_PASS' "$d/cpu.log"
python3 - "$d" <<'PYPIXELS'
from pathlib import Path
import sys
from PIL import Image
root=Path(sys.argv[1])
def rgba(name):
    with Image.open(root/(name+".png")) as source:return source.convert("RGBA")
for name in ("radius","chamfer","ellipse","polygon","star"):
    img=rgba(name); w,h=img.size
    assert img.getpixel((w//2,h//2))==(224,48,32,255),(name,"positive center")
    assert img.getpixel((1,1))[3]==0,(name,"base rounded corner remains clipped")
    # All contour types have at least one real unfilled pixel inside their bounding box.
    assert any(img.getpixel((x,y))!=(224,48,32,255) and img.getpixel((x,y))[3]==255
        for x in range(2,w-2) for y in range(2,h-2)),(name,"real nonrectangular layer silhouette")
form=rgba("form"); canvas=rgba("canvas");
for name,img in (("Form",form),("Canvas",canvas)):
    w,h=img.size
    assert img.getpixel((w//2,h//2))[3]==0,(name,"negative cuts all layers")
    assert img.getpixel((1,1))[3]==0,(name,"outer clip retained")
    assert any(pixel==(224,48,32,255) for pixel in img.getdata()),(name,"positive remains")
print("PASS actual positive contour pixels, inherited mask, true hole and Form")
PYPIXELS
ISOLATED
