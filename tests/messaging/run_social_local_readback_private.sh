#!/bin/bash
# Actual local owner processes and mounted QML, disposable empty XDG only.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/pa-social-readback.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/messaging/fixtures/SocialLocalReadbackNative.qml" "$run/shell.qml"
for path in widgets components assets services scripts modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -m700 "$run/runtime"
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent \
 --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp \
 --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software PYTHONNOUSERSITE=1
timeout 25s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -65 "$run/result.log"; exit 1; }
rg "SOCIAL_LOCAL_READBACK_NATIVE_PASS" "$run/result.log"
' native "$run"
