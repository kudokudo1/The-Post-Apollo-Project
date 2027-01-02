#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/credenza-loading.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
mkdir -p "$run/home/Data/A" "$run/home/Data/B"
printf 'synthetic %s\n' A > "$run/home/Data/A/a.txt"
printf 'synthetic %s\n' B > "$run/home/Data/B/b.txt"
mkdir -m700 "$run/runtime"
for path in widgets components scripts assets services; do ln -s "$root/$path" "$run/$path"; done
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1 root=$2
export HOME="$run/home" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
for fixture in CredenzaScanRetryNative CredenzaLoadingOwnersNative; do
  cp "$root/tests/fixtures/$fixture.qml" "$run/shell.qml"
  timeout 30s qs --no-color --log-rules "qml.info=true;qml.warning=true;qml.critical=true" -p "$run/shell.qml" >"$run/$fixture.log" 2>&1 || { tail -80 "$run/$fixture.log"; exit 1; }
  rg "CREDENZA_(SCAN_RETRY_NATIVE|LOADING_OWNER)_PASS" "$run/$fixture.log"
done
' native "$run" "$root"
