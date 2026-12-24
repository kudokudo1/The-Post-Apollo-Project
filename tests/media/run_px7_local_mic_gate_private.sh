#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px7-mic-gate.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/Px7LocalMicrophoneGateNative.qml" "$run/shell.qml"
for path in widgets components assets services modules; do ln -s "$root/$path" "$run/$path"; done
# Use fixture receipt producers only at the two existing helper paths.
# Other scripts are read-only symlinks; network/devices are isolated.
mkdir -p "$run/scripts/audio"
for path in "$root/scripts/"*; do
    [[ ${path##*/} == audio ]] || ln -s "$path" "$run/scripts/${path##*/}"
done
for path in "$root/scripts/audio/"*; do
    case "${path##*/}" in
        hifi_record_take.py|px7_live_feed.py) cp "$root/tests/media/px7_local_mic_worker_stub.py" "$run/scripts/audio/${path##*/}";;
        *) ln -s "$path" "$run/scripts/audio/${path##*/}";;
    esac
done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
export PA_PX7_MIC_PRIVATE=FIXTURE_ONLY
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1700x1300\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
for variant in 0 1; do
    export POST_APOLLO_PX7_ORB_PREVIEW=$variant
    timeout 45s qs --no-color -p "$run/shell.qml" >"$run/qs.log" 2>&1 || { tail -70 "$run/qs.log"; exit 1; }
    rg "PX7_LOCAL_MIC_GATE_NATIVE_PASS" "$run/qs.log" || { tail -70 "$run/qs.log"; exit 1; }
done
' native "$run"
