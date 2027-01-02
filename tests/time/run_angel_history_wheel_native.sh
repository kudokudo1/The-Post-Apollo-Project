#!/bin/bash
# Actual native Angel wheel and rail interactions, seeded fictional journal.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/angel-history-wheel.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/AngelHistoryWheelNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -m700 "$run/runtime"
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 15s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -60 "$run/result.log"; exit 1; }
rg "ANGEL_HISTORY_WHEEL_NATIVE_PASS" "$run/result.log"
python3 - "$run/data" <<PY
import pathlib,sys
files=list(pathlib.Path(sys.argv[1]).rglob("angel-observations-v1.json"));assert len(files)==1
assert files[0].read_bytes()==(files[0].parent/"fixture-original-journal.json").read_bytes()
print("ANGEL_HISTORY_WHEEL_PRIVATE_UNCHANGED_PASS")
PY
' native "$run"
