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
# Independent reference: extract only the actual Weather UV central core,
# retain the source path byte-for-byte, normalize to the current icon radius.
python3 - "$root" "$d" <<'PYREF'
from pathlib import Path
import re,sys
repo,work=map(Path,sys.argv[1:])
source=(repo/"BUILD/assets/weather/w1-candidates/sun-uv-moderate.svg").read_text()
path=re.search(r'<path d="([^"]+)" fill="#ffb746"\/>',source).group(1)
(work/"weather-core.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16" width="16" height="16" shape-rendering="geometricPrecision"><path fill="#ffffff" transform="translate(8 8) scale({6/28})" d="{path}"/></svg>')
PYREF
if ! timeout 18s qs --path "$d/candidate" >"$d/cpu.log" 2>&1; then
    cat "$d/cpu.log" >&2
    exit 1
fi
rg 'SWATCH_CONTRAST_NATIVE_PASS' "$d/cpu.log"
if rg -n 'TypeError:.*reveal(Target|Selection)|Property .*(revealTarget|revealSelection).*is not a function' "$d/cpu.log"; then exit 1; fi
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
    ("font-halo","#102030",True),("positive","#102030",True),("positive-source","#102030",True),("format","#102030",True)]:
    with Image.open(root/(name+".png")) as source:
        img=source.convert("RGBA")
        x=img.width//2;y=img.height//2
        rgba=tuple(bytes.fromhex(ink[1:]))+(255,)
        assert img.getpixel((x,y))==rgba,(name,"ink center",img.getpixel((x,y)),rgba)
        assert all(img.getpixel(point)[3]>0 for point in [(x-4,y),(x+4,y),(x,y-4),(x,y+4)]),(name,"four antialiased points")
        for point in [(x-5,y-5),(x+5,y-5),(x-5,y+5),(x+5,y+5)]:
            surround=img.getpixel(point)
            assert surround[3]==0,(name,"no local backing box over owner face",surround)
with Image.open(root/"weather-reference.png") as source:
    expected=source.convert("RGBA").getchannel("A")
    assert expected.getextrema()==(0,255)
    assert any(0<value<255 for value in list(expected.getdata())),"actual smooth curved edges"
for glyph in ("picker-glyph","swatch-glyph"):
    with Image.open(root/(glyph+".png")) as source:
        actual=source.convert("RGBA").getchannel("A")
        assert actual.size==expected.size and actual.tobytes()==expected.tobytes(),(glyph,"pixel exact Weather central alpha")
from PIL import ImageChops
faces=[]
for name,fill in [("dark-face",(199,208,210,255)),("light-face",(27,6,35,255))]:
    with Image.open(root/(name+".png")) as source:
        face=source.convert("RGBA")
        mask=Image.new("L",face.size);mask.putdata([255 if pixel==fill else 0 for pixel in face.getdata()])
        faces.append((face,mask.getbbox()))
        assert face.getpixel((2,face.height//2))==fill and face.getpixel((face.width-3,face.height//2))==fill,(name,"full face extends to both inner edges")
assert faces[0][0].size==faces[1][0].size and faces[0][1]==faces[1][1],("full identical face extents",faces[0][1],faces[1][1])
print("Matched full dark/light chassis fill extents",faces[0][1],"; same Weather star",expected.getbbox())
with Image.open(root/"format-divider.png") as source:
    alpha=source.convert("RGBA").getchannel("A")
    assert alpha.getextrema()[1]>0,"Format pattern rendered"
print("PASS: exact Weather core alpha, selected ink, contrast backing and Format divider")
# Optional test-only enlarged strip from actual native captures.
import os
out=os.environ.get("PA_SWATCH_PREVIEW_OUTPUT")
if out:
    w,h=faces[0][0].size
    strip=Image.new("RGBA",(2*w+12,h+8),(22,5,31,255))
    strip.alpha_composite(faces[0][0],(4,4));strip.alpha_composite(faces[1][0],(w+8,4))
    strip.resize((strip.width*6,strip.height*6),Image.Resampling.NEAREST).save(out)
PYPIXELS
ISOLATED
