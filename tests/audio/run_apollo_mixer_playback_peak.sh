#!/usr/bin/env bash
# Starts only private, hardware-free Wayland and PipeWire test graphs.
set -euo pipefail
[[ ${PA_APOLLO_PEAK_TEST:-} == CI_DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-peak.XXXXXX)
trap 'rm -rf -- "$d"' EXIT
unshare -Urn dbus-run-session -- /usr/bin/bash -s -- "$d" "$root" <<'ISOLATED'
set -euo pipefail
d=$1 root=$2
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
export HOME="$d" XDG_RUNTIME_DIR="$d" PIPEWIRE_RUNTIME_DIR="$d"
export XDG_CONFIG_HOME="$d/config" XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/nonexistent-system-bus"
export PULSE_SERVER="unix:$d/pulse/native"
unset DISPLAY WAYLAND_DISPLAY PIPEWIRE_REMOTE PIPEWIRE_CONFIG_DIR
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
mkdir -p "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d" "$d/native"
cat >"$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/99-synthetic-only.conf" <<'CONF'
wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled } }
CONF
pipewire >"$d/pipewire.log" 2>&1 &
for i in {1..50}; do [[ -S $d/pipewire-0 ]] && break; sleep .05; done
wireplumber >"$d/wireplumber.log" 2>&1 &
pipewire-pulse >"$d/pulse.log" 2>&1 &
for i in {1..50}; do [[ -S $d/pulse/native ]] && break; sleep .05; done
pactl load-module module-null-sink sink_name=pa_synthetic_sink >/dev/null
pactl set-default-sink pa_synthetic_sink
# Refuse to start test playback if any physical audio node was discovered.
pw-dump | python3 -c 'import json,sys; p=[x.get("info",{}).get("props",{}) for x in json.load(sys.stdin)]; assert not any(x.get("device.api") in ("alsa","bluez5") for x in p); assert any(x.get("node.name")=="pa_synthetic_sink" for x in p)'
python3 - "$d/a.raw" "$d/b.raw" <<'PY'
import array, math, sys
for gain, path in zip((0.06, 0.50), sys.argv[1:]):
    per_second = array.array("h", (round(32767*gain*math.sin(2*math.pi*440*i/48000)) for i in range(48000)))
    with open(path, "wb") as f:
        for _ in range(15):
            per_second.tofile(f)
PY
for s in a b; do
    pw-cat -p -a --rate 48000 --channels 1 --format s16 --target pa_synthetic_sink \
        -P "{\"node.name\":\"pa-test-$s\"}" - <"$d/$s.raw" >"$d/player-$s.log" 2>&1 &
done
: > "$d/sway.conf"
sway --unsupported-gpu -c "$d/sway.conf" >"$d/sway.log" 2>&1 &
for i in {1..80}; do compgen -G "$d/wayland-[0-9]" >/dev/null && break; sleep .05; done
export WAYLAND_DISPLAY=$(basename "$(compgen -G "$d/wayland-[0-9]" | head -n1)")
for entry in widgets components scripts assets services; do ln -s "$root/$entry" "$d/native/$entry"; done
cp "$root/tests/fixtures/ApolloMixerPlaybackPeakNative.qml" "$d/native/shell.qml"
# The exact same process must still be alive after close, but all capture nodes
# must be gone. A GUI exit alone would falsely satisfy the cleanup check.
timeout 20s qs --path "$d/native" >"$d/fixture.log" 2>&1 &
fixture=$!
for i in {1..125}; do
    if rg -q 'PEAK_FIXTURE_HIDE' "$d/fixture.log"; then break; fi
    if ! kill -0 "$fixture" 2>/dev/null; then cat "$d/fixture.log" >&2; exit 1; fi
    sleep .08
done
rg 'PEAK_FIXTURE_(ISOLATION|HIDE)' "$d/fixture.log"
rg -q 'PEAK_FIXTURE_ISOLATION' "$d/fixture.log"
rg -q 'PEAK_FIXTURE_HIDE' "$d/fixture.log"
for i in {1..30}; do
    kill -0 "$fixture"
    # Parse full dump, never infer "gone" from a broken pipe or server failure.
    if pw-dump | python3 -c 'import json,sys; v=json.load(sys.stdin); assert v and not any(x.get("info",{}).get("props",{}).get("node.name")=="post-apollo-playback-meter" for x in v)'; then
        echo "PEAK_FIXTURE_HANDLES_GONE_WHILE_OPEN"
        wait "$fixture"
        exit 0
    fi
    sleep .05
done
exit 1
ISOLATED
