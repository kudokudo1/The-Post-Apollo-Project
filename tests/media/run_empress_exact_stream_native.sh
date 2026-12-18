#!/usr/bin/env bash
# Native Hi-Fi rail with a synthetic MPRIS player and two silent, isolated streams.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd)
if [[ ${1:-} != --private-bus || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    echo "Run via dbus-run-session, passing --private-bus." >&2
    exit 2
fi
work=$(mktemp -d /tmp/pa-empress-native.XXXXXX)
chmod 700 "$work"
export XDG_RUNTIME_DIR="$work" HOME="$work/home" XDG_CONFIG_HOME="$work/config"
export XDG_STATE_HOME="$work/state" XDG_CACHE_HOME="$work/cache"
export PIPEWIRE_RUNTIME_DIR="$work" PIPEWIRE_REMOTE=pipewire-0
# The synthetic graph does not need system services or host devices.
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus"
export PULSE_SERVER="unix:$work/no-pulse" QT_QPA_PLATFORM=wayland NO_AT_BRIDGE=1
unset WAYLAND_DISPLAY WAYLAND_SOCKET SWAYSOCK DISPLAY
unset PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME WIREPLUMBER_CONFIG_DIR
mkdir -p "$HOME" "$work/deck"
for part in components widgets services assets modules scripts; do ln -s "$repo/$part" "$work/deck/$part"; done
cp "$repo/tests/media/fixtures/EmpressExactStreamControlsNative.qml" "$work/deck/shell.qml"
pids=()
stage="private compositor, synthetic MPRIS owner and PipeWire startup"
cleanup() {
    local code=$?
    if (( code )); then
        echo "Empress native fixture failed at stage: ${stage:-setup} (exit $code)" >&2
        for log in "$work"/*.log; do
            [[ -f "$log" ]] || continue
            printf '\n--- %s ---\n' "${log##*/}" >&2
            tail -35 "$log" >&2
        done
    fi
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
    for pid in "${pids[@]}"; do wait "$pid" 2>/dev/null || true; done
    rm -rf "$work"
}
trap cleanup EXIT
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1280x1080' > "$work/sway.conf"
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_NO_HARDWARE_CURSORS=1 \
    "${EMPRESS_FIXTURE_SWAY:-sway}" --config "$work/sway.conf" >"$work/sway.log" 2>&1 &
pids+=("$!")
pipewire >"$work/pw.log" 2>&1 &
pw=$!
pids+=("$pw")
python3 "$repo/tests/media/fixtures/EmpressMprisFixture.py" >"$work/fake.log" 2>&1 &
pids+=("$!")
for ((i=0; i<70; ++i)); do
    [[ -S "$work/pipewire-0" && ( -S "$work/wayland-0" || -S "$work/wayland-1" ) ]] &&
        grep -q '^READY$' "$work/fake.log" && break
    sleep .1
done
test -S "$work/pipewire-0"
[[ -S "$work/wayland-0" || -S "$work/wayland-1" ]]
grep -q '^READY$' "$work/fake.log"
python3 - "$work/pipewire-0" "$pw" <<'PY'
import os, socket, struct, sys
with socket.socket(socket.AF_UNIX) as peer:
    peer.connect(sys.argv[1])
    assert struct.unpack("3i", peer.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))[:2] == (int(sys.argv[2]), os.getuid())
PY
# The policy-only WirePlumber profile never discovers host hardware.
stage="silent null sink and streams"
wireplumber --profile policy >"$work/wp.log" 2>&1 &
pids+=("$!")
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=empress-null media.class=Audio/Sink object.linger=true audio.position=[FL,FR] }' >/dev/null
export WAYLAND_DISPLAY=$(basename "$(find "$work" -type s -name 'wayland-*' -print -quit)")
python3 - "$HOME/zeros.wav" <<'PY'
import sys, wave
with wave.open(sys.argv[1], "wb") as sample:
    sample.setnchannels(2)
    sample.setsampwidth(2)
    sample.setframerate(48000)
    sample.writeframes(bytes(48000 * 4 * 40))
PY
client() {
    pw-cat --playback --target empress-null --properties "{node.name = post-apollo-exact-$1}" "$HOME/zeros.wav" >"$work/$1.log" 2>&1 &
    pids+=("$!")
}
client alpha
alpha=${pids[${#pids[@]}-1]}
client beta
timeout 22 quickshell --no-color -p "$work/deck" >"$work/qs.log" 2>&1 &
witness=$!
pids+=("$witness")
await_marker() {
    local name=$1
    stage="awaiting $name"
    for ((i=0; i<190; ++i)); do
        grep -q "INFO qml: $name" "$work/qs.log" && return 0
        kill -0 "$witness" 2>/dev/null || return 1
        sleep .1
    done
    return 1
}
await_marker EMPRESS_UI_WAIT_REMOVE
kill "$alpha"
await_marker EMPRESS_UI_WAIT_REPLACE
client alpha
await_marker EMPRESS_UI_NATIVE_PASS
stage="Quickshell report and forbidden-call check"
wait "$witness"
! grep -q '^MPRIS_SET_FORBIDDEN' "$work/fake.log"
grep -E 'INFO qml: EMPRESS_UI_' "$work/qs.log"
