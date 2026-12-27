#!/bin/bash
# Presentation-only mounted native witness; no real local stores or connections.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/pa-social-search-test.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/SocialLocalSearchReadinessNative.qml" "$run/shell.qml"
mkdir -p "$run/widgets/messanger"
for path in IdentityCenterLocalRecordsSearch.qml IdentityCenterLocalActionButton.qml; do
    cp "$root/widgets/messanger/$path" "$run/widgets/messanger/$path"
done
for path in components assets; do ln -s "$root/$path" "$run/$path"; done
mkdir -m700 "$run/runtime"
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent \
    --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
    --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 15s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -65 "$run/result.log"; exit 1; }
rg "SOCIAL_LOCAL_SEARCH_READINESS_NATIVE_PASS" "$run/result.log"
' native "$run"
