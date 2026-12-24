#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px7-provisional.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/MediaDeckPx7ProvisionalNative.qml" "$run/shell.qml"
for path in widgets components assets services modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/scripts/audio"
for file in "$root"/scripts/*; do [[ $(basename "$file") == audio ]] || ln -s "$file" "$run/scripts/$(basename "$file")"; done
for file in "$root"/scripts/audio/*; do [[ $(basename "$file") == hifi_record_take.py ]] || ln -s "$file" "$run/scripts/audio/$(basename "$file")"; done
cp "$root/tests/fixtures/px7_provisional_pcm_worker.py" "$run/scripts/audio/hifi_record_take.py"
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" PA_PROVISIONAL_REPO="$root"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
timeout 60s qs --no-color -p "$run/shell.qml" >"$run/disc.log" 2>&1 || { rg "PX7_PROVISIONAL_|Encoded|encodedProbe|ReferenceError|TypeError" "$run/disc.log" | tail -60 || true; tail -6 "$run/disc.log"; exit 1; }
rg "PX7_PROVISIONAL_NATIVE_PASS" "$run/disc.log"
python3 -B "$root/tests/media/verify_px7_provisional_native.py" "$run/disc.log" "$root"
' native "$run" "$root"
