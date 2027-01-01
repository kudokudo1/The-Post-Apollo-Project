#!/usr/bin/env bash
# Invoke only inside an offline disposable network namespace/container.
set -euo pipefail
scene=$(realpath "${1:?synthetic source tree}")
work=${PA_FIXTURE_WORK:-$(mktemp -d /tmp/pa-output-data.XXXXXX)}
runtime=$(mktemp -d /tmp/pa-output-runtime.XXXXXX)
sway_pid=""
cleanup() {
  if [[ -n "$sway_pid" ]]; then kill "$sway_pid" 2>/dev/null || true; wait "$sway_pid" 2>/dev/null || true; fi
  rm -rf "$runtime"
  if [[ -z ${PA_FIXTURE_WORK:-} ]]; then rm -rf "$work"; fi
}
trap cleanup EXIT
ulimit -c 0
mkdir -p "$work"/{home,data,config,cache,state,bin}
chmod 700 "$runtime"
printf '#!/bin/sh\nexit 96\n' > "$work/bin/git"
cp "$work/bin/git" "$work/bin/gh"
chmod +x "$work/bin/git" "$work/bin/gh"
export HOME="$work/home" XDG_RUNTIME_DIR="$runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export PATH="$work/bin:/usr/bin:/bin" PIPEWIRE_RUNTIME_DIR="$runtime" PIPEWIRE_REMOTE=no-pipewire PULSE_SERVER="unix:$work/no-pulse" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system"
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=2 WLR_RENDERER=pixman
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK DBUS_SESSION_BUS_ADDRESS POST_APOLLO_PREWARM_WIDGETS
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1920x1080 pos 0 0' 'output HEADLESS-2 mode --custom 1360x768 pos 1920 0' > "$work/sway.conf"
"${PA_SWAY_BINARY:-/usr/bin/sway}" --config "$work/sway.conf" > "$work/sway.log" 2>&1 &
sway_pid=$!
for _ in {1..60}; do
  socket="$(find "$runtime" -type s -name 'wayland-*' -print -quit)"
  ipc="$(find "$runtime" -type s -name 'sway-ipc*.sock' -print -quit)"
  if [[ -n "$socket" && -n "$ipc" ]]; then break; fi
  sleep .25
done
[[ -n "$socket" && -n "$ipc" ]] || { cat "$work/sway.log";exit 1; }
export WAYLAND_DISPLAY="$socket" SWAYSOCK="$ipc"
cd "$scene"
for expected in HEADLESS-1 HEADLESS-2; do
  if [[ $expected == HEADLESS-1 ]]; then other=HEADLESS-2; else other=HEADLESS-1; fi
  swaymsg -s "$ipc" focus output "$other" >/dev/null
  swaymsg -s "$ipc" -t get_outputs -r | python3 -c 'import json,sys; rows=json.load(sys.stdin); assert len(rows)==2 and [x["name"] for x in rows if x["focused"]]==[sys.argv[1]],rows' "$other"
  export PA_EXPECT_OUTPUT="$expected"
  timeout 100s dbus-run-session qs --no-color -p "$scene/ci-shell-preferred-output.qml" > "$work/$expected.log" 2>&1 || { tail -80 "$work/$expected.log"; exit 1; }
  test "$(grep -c 'PREFERRED_OUTPUT_OWNER ' "$work/$expected.log")" = 5
  grep -q "PREFERRED_OUTPUT_GIT_COLD $expected" "$work/$expected.log"
  grep -q "PREFERRED_OUTPUT_NATIVE_PASS $expected" "$work/$expected.log"
  ! grep -Eq 'PREFERRED_OUTPUT_NATIVE_FAIL|Quickshell has crashed' "$work/$expected.log"
  grep 'PREFERRED_OUTPUT_' "$work/$expected.log"
  python3 - "$work/data" "$other" <<'PY'
import json,sys
from pathlib import Path
p=list(Path(sys.argv[1]).rglob('display-preference-v1.json'))
assert len(p)==1 and json.loads(p[0].read_text())=={'version':1,'output':sys.argv[2]},p
PY
done
