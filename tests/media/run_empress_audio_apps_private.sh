#!/usr/bin/env bash
# Real playback nodes and native QML, but a disposable device-free desktop.
set -euo pipefail
repo="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
for width in 360 440; do (
    work="$(mktemp -d /var/tmp/pa-patchbay.XXXXXXXX)"
    trap 'rm -rf -- "$work"' EXIT
    bwrap --die-with-parent --unshare-net --unshare-pid --ro-bind / / \
      --dev /dev --proc /proc --tmpfs /run --tmpfs /tmp --bind "$work" "$work" \
      /usr/bin/bash -s -- "$work" "$repo" "$width" <<'ISOLATED'
set -euo pipefail
work="$1" repo="$2" width="$3"
test ! -e /dev/snd && test ! -e /run/user
export HOME="$work/home" XDG_RUNTIME_DIR="$work" PIPEWIRE_RUNTIME_DIR="$work" PIPEWIRE_REMOTE=pipewire-0
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" PULSE_SERVER="unix:$work/no-pulse"
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software PA_EMPRESS_WIDTH="$width" NO_AT_BRIDGE=1
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK WAYLAND_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir -p "$HOME" "$work/deck"
for part in components widgets services assets modules scripts; do ln -s "$repo/$part" "$work/deck/$part"; done
cp "$repo/tests/media/fixtures/EmpressAudioAppsNative.qml" "$work/deck/shell.qml"
install -m755 /usr/bin/sway /tmp/sway
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1280x1080' > "$work/sway.conf"
exec dbus-run-session -- /usr/bin/bash -s -- "$work" <<'PRIVATE_BUS'
set -euo pipefail
work="$1"
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
    /tmp/sway --config "$work/sway.conf" >"$work/sway.log" 2>&1 &
pipewire >"$work/pw.log" 2>&1 &
for i in {1..80}; do [[ ! -S "$work/pipewire-0" || ! -S "$work/wayland-1" ]] || break; sleep .05; done
test -S "$work/pipewire-0" && test -S "$work/wayland-1"
export WAYLAND_DISPLAY=wayland-1
wireplumber --profile policy >"$work/wp.log" 2>&1 &
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=empress-app-fixture-sink media.class=Audio/Sink object.linger=true audio.position=[FL,FR] }' >/dev/null
python3 - "$HOME/zeros.wav" <<'PY'
import sys, wave
with wave.open(sys.argv[1], "wb") as sample:
    sample.setparams((2,2,48000,0,"NONE","not compressed"))
    sample.writeframes(bytes(48000 * 4 * 26))
PY
pw-cat --playback --target empress-app-fixture-sink --properties '{ node.name=isolated-audio-app-alpha application.name="Same Audio App" }' "$HOME/zeros.wav" >"$work/alpha.log" 2>&1 &
alpha=$!
pw-cat --playback --target empress-app-fixture-sink --properties '{ node.name=isolated-audio-app-beta application.name="Same Audio App" }' "$HOME/zeros.wav" >"$work/beta.log" 2>&1 &
timeout 21s quickshell --no-color -p "$work/deck" >"$work/qs.log" 2>&1 &
witness=$!
for i in {1..120}; do
    if grep -q AUDIO_APPS_DROP_ALPHA "$work/qs.log"; then
        kill "$alpha"; break
    fi
    kill -0 "$witness" 2>/dev/null || break
    sleep .1
done
if ! wait "$witness" || ! grep -q AUDIO_APPS_NATIVE_PASS "$work/qs.log"; then
    tail -35 "$work/qs.log" >&2; exit 1
fi
rg AUDIO_APPS_NATIVE_PASS "$work/qs.log"
PRIVATE_BUS
ISOLATED
); done
