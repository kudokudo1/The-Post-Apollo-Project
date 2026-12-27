#!/bin/bash
# Explicit read-only case editor witness. No provider or actual user storage.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/pa-research-m10e.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/finance/fixtures/M10eResearchReadNative.qml" "$run/shell.qml"
for path in widgets components assets services; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/scripts/finance" "$run/runtime"
chmod 700 "$run/runtime"
for file in research_investigation_read_bridge.mjs research_directory_anchor.mjs research_investigation_store.mjs research_investigation_write_intent.mjs research_investigations.mjs; do
    cp "$root/scripts/finance/$file" "$run/scripts/finance/$file"
done
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent \
    --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
    --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1 root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
case_dir="$run/valid/post-apollo/finance/research-investigations"
install -d -m700 "$case_dir" "$run/unsafe" "$run/absent"
install -m600 "$root/tests/finance/fixtures/M9SyntheticInvestigations.json" "$case_dir/investigations.json"
ln -s "$run/valid/post-apollo" "$run/unsafe/post-apollo"
for mode in valid absent unsafe; do
    XDG_DATA_HOME="$run/$mode" PA_RESEARCH_READ_MODE="$mode" timeout 20s qs --no-color -p "$run/shell.qml" >"$run/$mode.log" 2>&1 || { tail -65 "$run/$mode.log"; exit 1; }
    rg "M10E_RESEARCH_NATIVE_PASS $mode" "$run/$mode.log"
done
cmp "$root/tests/finance/fixtures/M9SyntheticInvestigations.json" "$case_dir/investigations.json"
test "$(find "$run/valid" -type f | wc -l)" -eq 1
test -z "$(find "$run/absent" -mindepth 1 -print -quit)"
test "$(find "$run/unsafe" -mindepth 1 | wc -l)" -eq 1
' native "$run" "$root"
