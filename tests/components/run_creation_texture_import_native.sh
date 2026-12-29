#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_CREATION_TEXTURE_IMPORT_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-creation-texture-import.XXXXXX)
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
for entry in widgets components assets services modules; do ln -s "$root/$entry" "$d/candidate/$entry"; done
mkdir -p "$d/candidate/scripts/hologram"
ln -s "$root/scripts/media" "$d/candidate/scripts/media"
ln -s "$root/scripts/hologram/picture_palette_candidate.py" "$d/candidate/scripts/hologram/picture_palette_candidate.py"
cp "$root/scripts/hologram/creation_texture_picker.py" "$d/candidate/scripts/hologram/creation_texture_picker.py"
# Production helper accepts no override. Automate the real GTK chooser in
# a disposable copy, preserving dialog setup, selection and process transport.
python3 - "$root" "$d" <<'PYFIX'
from pathlib import Path
import sys
from PIL import Image
root,d=map(Path,sys.argv[1:])
valid=d/"selected.png"; invalid=d/"invalid.png"
image=Image.new("RGB",(200,100),"#E04020")
image.paste("#1248E0",(100,0,200,100)); image.save(valid)
invalid.write_bytes(b"invalid")
marker=d/"selection-count"
script=(root/"scripts/hologram/creation_picture_picker.py").read_text()
automation=f"""
    from gi.repository import GLib
    selected={str(invalid)!r} if Path({str(marker)!r}).exists() else {str(valid)!r}
    Path({str(marker)!r}).touch()
    selected_once=False
    def select_fixture():
        nonlocal selected_once
        if not selected_once:
            # Invalid bytes keep a .png name; add an All filter only in
            # this fixture so the decoder, not chooser filtering, refuses.
            if selected=={str(invalid)!r}:
                any_file=Gtk.FileFilter(); any_file.set_name("Fixture"); any_file.add_pattern("*")
                dialog.add_filter(any_file); dialog.set_filter(any_file)
            selected_once=dialog.set_filename(selected)
            return True
        if dialog.get_filename()!=selected:
            return True
        dialog.response(Gtk.ResponseType.OK)
        return False
    GLib.timeout_add(180, select_fixture)
"""
assert "    try:\n        if dialog.run()" in script
script=script.replace("    try:\n        if dialog.run()",automation+"    try:\n        if dialog.run()")
(d/"candidate/scripts/hologram/creation_picture_picker.py").write_text(script)
PYFIX
cp "$root/tests/fixtures/CreationTextureImportNative.qml" "$d/candidate/shell.qml"
printf 'output HEADLESS-1 mode 1920x1200\n' > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
export SWAYSOCK=$(compgen -G "$d/sway-ipc*.sock" | head -n1)
export PA_TEXTURE_IMPORT_CAPTURE="$d"
export PA_TEXTURE_EXPECTED_SHA=$(sha256sum "$d/selected.png" | cut -d" " -f1)
if ! timeout 28s qs --path "$d/candidate" >"$d/cpu.log" 2>&1; then
    cat "$d/cpu.log" >&2
    exit 1
fi
rg 'CREATION_TEXTURE_IMPORT_NATIVE_PASS' "$d/cpu.log"
python3 - "$d" <<'PYPIXELS'
from pathlib import Path
import sys
from PIL import Image
with Image.open(Path(sys.argv[1])/"texture.png") as src:
    data=src.convert("RGBA")
    colors=set(data.getdata())
    assert (224,64,32,255) in colors and (18,72,224,255) in colors, "actual imported image pixels"
print("PASS exact synthetic 2D texture pixels; no 3D reader claim")
PYPIXELS
ISOLATED
