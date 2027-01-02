#!/bin/bash
# Real local plan helpers and mounted QML, fictional data; no provider or host data.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/pa-finance-plans-test.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/finance/fixtures/HouseholdPlansLocalNative.qml" "$run/shell.qml"
for path in widgets components assets services; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/scripts/finance" "$run/runtime"
chmod 700 "$run/runtime"
for file in household_plan_store.py household_schedule_store.py household_reserve_preference_store.py local_drafts.mjs banking_manual_archive.py banking_manual_store.py; do
    ln -s "$root/scripts/finance/$file" "$run/scripts/finance/$file"
done
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent \
    --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
    --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software PYTHONNOUSERSITE=1
timeout 35s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -65 "$run/result.log"; exit 1; }
rg "FINANCE_PLANS_REAL_LOCAL_NATIVE_PASS" "$run/result.log"
rg "FINANCE_READBACK_LIFECYCLE_NATIVE_PASS" "$run/result.log"
' native "$run"
