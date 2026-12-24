#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/apollosong-post-rail.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
mkdir -m 700 "$run/runtime"
mkdir -p "$run/scripts/media"
cp "$root/tests/fixtures/ApolloSongPostRailStartupNative.qml" "$run/shell.qml"
for path in widgets components services assets modules; do ln -s "$root/$path" "$run/$path"; done
# Same controller/worker Process, only a private worker that observes
# request order and returns empty saved state; no real storage is read.
cat > "$run/scripts/media/apollosong_cord_layouts.py" <<'PY'
import json, sys
packet=json.loads(sys.stdin.readline())
if packet["action"] not in ("list","read-startup"):
    raise SystemExit(2)
print(json.dumps({"ok":True,"names":[],"hasDefault":False}))
PY
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software  HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config"  XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"  DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-sysbus"  PIPEWIRE_RUNTIME_DIR="$run" PIPEWIRE_REMOTE=no-pipewire  timeout 15s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -80 "$run/result.log"; exit 1; }
rg 'APOLLOSONG_POST_RAIL_NATIVE_PASS|WIDGET_LIFECYCLE // (shell|apollosong-cords)' "$run/result.log"
! rg -q "APOLLOSONG_POST_RAIL_NATIVE_FAIL" "$run/result.log"
rg -q "APOLLOSONG_POST_RAIL_NATIVE_PASS" "$run/result.log"
