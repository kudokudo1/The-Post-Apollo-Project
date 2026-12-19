#!/usr/bin/env bash
# Isolated Receiver endpoints. Nothing in this runner provisions desktop audio.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
runtime=$(mktemp -d /var/tmp/pa-patchbay.XXXXXXXX)
trap 'rm -rf -- "$runtime"' EXIT
bwrap --die-with-parent --unshare-net --unshare-pid --ro-bind / / \
  --dev /dev --proc /proc --tmpfs /run --tmpfs /tmp --bind "$runtime" "$runtime" \
  /usr/bin/bash -s -- "$runtime" "$root" <<'OUTER'
set -euo pipefail
runtime="$1" root="$2"
test ! -e /dev/snd && test ! -e /run/user
export HOME="$runtime" XDG_RUNTIME_DIR="$runtime" PIPEWIRE_RUNTIME_DIR="$runtime"
export XDG_CONFIG_HOME="$runtime/conf" XDG_DATA_HOME="$runtime/data" XDG_CACHE_HOME="$runtime/cache"
export PIPEWIRE_REMOTE=pipewire-0 PULSE_SERVER="unix:$runtime/pulse/native"
export PA_PATCHBAY_PRIVATE=1 POST_APOLLO_PX6_SPEAKER_MIX=1
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS
mkdir -p "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d"
printf '%s\n' 'wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled } }' \
  > "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/99-fixture.conf"
exec dbus-run-session -- /usr/bin/bash -s -- "$runtime" "$root" <<'BUS'
set -euo pipefail
runtime="$1" root="$2"
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
pipewire >"$runtime/pw.log" 2>&1 &
for i in {1..80}; do [[ ! -S "$runtime/pipewire-0" ]] || break; sleep .05; done
wireplumber >"$runtime/wp.log" 2>&1 &
pipewire-pulse >"$runtime/pulse.log" 2>&1 &
for i in {1..80}; do [[ ! -S "$runtime/pulse/native" ]] || break; sleep .05; done
test -S "$runtime/pulse/native"
for sink in pa_replay_probe_speaker pa_replay_probe_default; do
    pactl load-module module-null-sink sink_name="$sink" >/dev/null
done
pactl set-default-sink pa_replay_probe_default
mkdir "$runtime/scene"
for dir in widgets components services scripts assets; do ln -s "$root/$dir" "$runtime/scene/$dir"; done
sed 's@import "../../widgets"@import "widgets"@' "$root/tests/media/Px7RecSpeakerNative.qml" \
    > "$runtime/scene/shell.qml"
timeout 24s python3 -B "$root/tests/media/test_px7_rec_speaker_native.py" "$runtime/scene/shell.qml" || {
    tail -35 "$runtime/qs.log" >&2 || :
    exit 1
}
BUS
OUTER
