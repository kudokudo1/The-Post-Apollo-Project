#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hub-audio-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HubAudioRefreshLifecycleNative.qml" "$run/shell.qml"
for path in widgets components services assets scripts; do ln -s "$root/$path" "$run/$path"; done
mkdir -m 700 "$run/runtime" "$run/bin"
cat > "$run/bin/pactl" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$*" == "-f json list sink-inputs" ]] || { echo "unexpected command" >&2; exit 99; }
counter="$HOME/count"
n=0; [[ ! -f "$counter" ]] || read -r n <"$counter"; n=$((n+1)); echo "$n" >"$counter"
row='[{"index":7,"mute":false,"properties":{"application.name":"Synthetic stream"},"volume":{}}]'
case "$n" in
    1) printf '%s\n' "$row"; sleep .25;;
    2) printf '%s\n' "$row"; sleep .25; echo "late stderr" >&2;;
    3) sleep .2;;
    4) printf '[]\n';;
    5) printf '[null]\n';;
    6) printf '%s\n' "$row"; exit 1;;
    7) sleep 6; printf '%s\n' "$row";;
    8) printf '%s\n' "$row";;
    *) echo "unexpected extra read" >&2; exit 99;;
esac
MOCK
chmod 700 "$run/bin/pactl"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" \
    PIPEWIRE_RUNTIME_DIR="$run" PIPEWIRE_REMOTE=no-pipewire PATH="$run/bin:/usr/bin" \
    timeout 23s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log"; cat "$run/count" 2>/dev/null || true; exit 1; }
grep 'HUB_AUDIO_REFRESH_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count")" -eq 8
