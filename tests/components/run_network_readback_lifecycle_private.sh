#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/network-repeat.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/NetworkRepeatLifecycleNative.qml" "$run/shell.qml"
for dir in widgets components scripts assets services modules; do ln -s "$root/$dir" "$run/$dir"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --tmpfs /etc/post-apollo --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export POST_APOLLO_NETWORK_POLL_PAUSED=1
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 QT_QUICK_BACKEND=software
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1920x1080\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
export SWAYSOCK=$(find "$run" -maxdepth 1 -type s -name "sway-ipc*.sock" -print -quit)
timeout 35s qs --no-color -p "$run/shell.qml" >"$run/native.log" 2>&1 || { tail -100 "$run/native.log"; exit 1; }
rg "NETWORK_REPEAT_LIFECYCLE_NATIVE_PASS" "$run/native.log" || { tail -100 "$run/native.log"; exit 1; }
' native "$run" "$root"
