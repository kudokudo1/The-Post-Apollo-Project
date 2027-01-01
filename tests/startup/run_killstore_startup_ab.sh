#!/usr/bin/env bash
# Native diagnostic only. Never starts/restarts the user's desktop shell.
# Requires the startup checkpoint coordinator (PR #6380 or its successor),
# Quickshell, headless Sway, and user/PID/mount/network namespaces.
set -euo pipefail
[[ ${POST_APOLLO_STARTUP_AB_DISPOSABLE:-} == 1 ]] || { echo 'Set POST_APOLLO_STARTUP_AB_DISPOSABLE=1 for private synthetic benchmark'; exit 1; }
root=$(cd "$(dirname "$0")/../.." && pwd)
[[ $(awk '/^MemAvailable:/ {print $2}' /proc/meminfo) -ge 4194304 ]] || { echo 'Insufficient memory headroom for isolated benchmark'; exit 1; }
for binary in sway quickshell unshare dbus-run-session nice timeout; do command -v "$binary" >/dev/null; done
# Fail closed rather than collecting the host's real process metadata.
unshare --user --map-root-user --pid --fork --mount-proc --net /usr/bin/true
base=$(mktemp -d /dev/shm/pa-kill-startup-ab.XXXXXX)
pid=""
trap 'if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi; rm -rf -- "$base"' EXIT
mkdir -m700 "$base/runtime"; mkdir -p "$base/scene/services" "$base/scene/assets" "$base/home"
cp -a "$root/components" "$base/scene/"
cp -a "$root/services/kill" "$root/services/favorites" "$root/services/system" "$base/scene/services/"
cp -a "$root/assets/resize" "$root/assets/prism" "$base/scene/assets/"
cp "$root/tests/startup/fixtures/KillStoreStartupAB.qml" "$base/scene/shell.qml"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1280x800' > "$base/sway.conf"
env -u SWAYSOCK -u I3SOCK -u WAYLAND_SOCKET -u DBUS_SESSION_BUS_ADDRESS HOME="$base/home" XDG_CONFIG_HOME="$base/home" XDG_RUNTIME_DIR="$base/runtime" XDG_DATA_HOME="$base/home" XDG_STATE_HOME="$base/home" XDG_CACHE_HOME="$base/home" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$base/no-system" DISPLAY= WAYLAND_DISPLAY= WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 nice -n 10 sway --config "$base/sway.conf" > "$base/sway.log" 2>&1 &
pid=$!
way=""; sock=""
for i in $(seq 1 50); do
  way=$(find "$base/runtime" -maxdepth 1 -type s -name 'wayland-*' -print -quit)
  sock=$(find "$base/runtime" -maxdepth 1 -type s -name 'sway-ipc*.sock' -print -quit)
  [ -z "$way" ] || [ -z "$sock" ] || break; sleep .2
done
[ -n "$way" ] && [ -n "$sock" ]; kill -0 "$pid"
index=0
for mode in early deferred deferred early early deferred deferred early; do
  index=$((index+1)); trial="$base/ab-$index-$mode"; mkdir -p "$trial"/{home,data,config,cache,state}
  # Exactly the actual collector, but only a synthetic PID namespace. No
  # host argv, displayed app names, system bus or production socket.
  env -u DBUS_SESSION_BUS_ADDRESS -u WAYLAND_SOCKET HOME="$trial/home" XDG_DATA_HOME="$trial/data" XDG_CONFIG_HOME="$trial/config" XDG_CACHE_HOME="$trial/cache" XDG_STATE_HOME="$trial/state" XDG_RUNTIME_DIR="$base/runtime" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$trial/no-system" SWAYSOCK="$sock" I3SOCK="$sock" WAYLAND_DISPLAY="$way" DISPLAY= QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 QML_DISABLE_DISK_CACHE=1 QS_DISABLE_FILE_WATCHER=1 GTK_USE_PORTAL=0 QT_USE_PORTAL=0 POST_APOLLO_SUBPROCESS_LAG_PROBE=1 PA_STARTUP_AB="$mode" nice -n 10 timeout 20s unshare --user --map-root-user --pid --fork --mount-proc --net /usr/bin/bash -c '
    for ((i=0;i<256;i++)); do sleep 18 & done
    exec dbus-run-session -- quickshell --no-color -p "$1"
  ' bash "$base/scene/shell.qml" > "$trial/result.log" 2>&1
  rg 'PA_STARTUP_AB_RESULT' "$trial/result.log"
  sleep .25
done
python3 - "$base" <<'PY'
import json,re,sys
from pathlib import Path
from statistics import median
rows=[]
for p in sorted(Path(sys.argv[1]).glob('ab-*/result.log')):
    text=p.read_text(errors='replace')
    r=json.loads(re.search(r'PA_STARTUP_AB_RESULT (\{.*\})',text).group(1))
    r['completionMs']=[int(i) for i in re.findall(r'stage=snapshot-stdout:end .*?elapsedMs=(\d+)',text)]
    rows.append(r)
for mode in ('early','deferred'):
    a=[r for r in rows if r['mode']==mode]
    print(mode,'median', {k:median(r[k] for r in a) for k in ('actualRows','eventLoopMs','topFrameMs','dockFrameMs','railsMs','dockRequestMs','maxPreRailGapMs','prePublications','prePublishMs','longestPrePublishMs','totalPublications','firstPublishMs')}, 'all-callbacks', [v for r in a for v in r['completionMs']])
PY
