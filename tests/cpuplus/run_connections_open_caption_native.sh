#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
backend=${1:-software}
work=$(mktemp -d /tmp/pa-connections-caption.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
# Called only inside the CI's disposable, network-disabled container.
[[ ${PA_CONNECTION_OPEN_FIXTURE:-} == CI_NETWORK_DISABLED ]] || exit 64
bash -s -- "$root" "$work" "$backend" <<'ISOLATED'
set -euo pipefail
root=$1 work=$2 backend=$3
trap 'jobs -pr | xargs -r kill; wait || :' EXIT
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run"
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" DBUS_SESSION_BUS_ADDRESS="unix:path=$work/no-session-bus"
export DISPLAY=:99 QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND="$backend" LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl
unset WAYLAND_DISPLAY GH_TOKEN GITHUB_TOKEN POST_APOLLO_FIRMS_MAP_KEY
mkdir -m700 "$HOME" "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$work/candidate"
for entry in widgets components scripts assets services modules; do ln -s "$root/$entry" "$work/candidate/$entry"; done
cp "$root/tests/cpuplus/fixtures/ConnectionsOpenCaptionNative.qml" "$work/candidate/shell.qml"
Xvfb :99 -screen 0 1200x900x24 -nolisten tcp >"$work/xvfb.log" 2>&1 &
sleep .7
timeout 18s qs --no-color --log-rules "qml.debug=true" --path "$work/candidate" >"$work/qs.log" 2>&1 &
pid=$!
await_marker() {
    for i in {1..140}; do
        if rg -q "$1" "$work/qs.log"; then return; fi
        if ! kill -0 "$pid" 2>/dev/null || rg -q CAPTION_FAIL "$work/qs.log"; then break; fi
        sleep .08
    done
    cat "$work/qs.log"; return 1
}
for marker in ID_READY TELEGRAM_READY; do
    await_marker "$marker"
    wid=$(xdotool search --onlyvisible --name CONNECTIONS-CAPTION-FIXTURE | head -1)
    read -r x y <<< "$(rg "$marker" "$work/qs.log" | tail -1 | sed -E 's/.*x=([0-9]+) y=([0-9]+).*/\1 \2/')"
    xdotool mousemove --window "$wid" "$x" "$y"
    sleep .12
    xdotool click 1
done
await_marker CONNECTIONS_OPEN_CAPTION_NATIVE_PASS
wait "$pid"
rg 'READY|CONNECTIONS_OPEN_CAPTION_NATIVE_PASS' "$work/qs.log"
ISOLATED
