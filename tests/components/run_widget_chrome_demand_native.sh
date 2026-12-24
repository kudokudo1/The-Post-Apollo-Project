#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/widget-chrome-demand.XXXXXXXX)
trap 'rm -rf -- "$run"' EXIT
cp "$root/tests/fixtures/WidgetChromeDemandNative.qml" "$run/shell.qml"
for path in components assets services widgets; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY
timeout 20s qs --no-color -p "$run/shell.qml" >"$run/fixture.log" 2>&1 || { cat "$run/fixture.log"; exit 1; }
if rg -q "WIDGET_CHROME_DEMAND_FAIL" "$run/fixture.log"; then cat "$run/fixture.log"; exit 1; fi
rg "WIDGET_CHROME_DEMAND_PASS" "$run/fixture.log"
' native "$run"
