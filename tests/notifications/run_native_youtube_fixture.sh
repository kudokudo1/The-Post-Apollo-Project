#!/usr/bin/env bash
# Disposable native compositor + isolated D-Bus + stub xdg-open. Never attach
# the user's normal Wayland socket or launch an actual browser.
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d /tmp/pa-youtube-private.XXXXXXXX)
mkdir -p "$work"/{home,runtime,data,config,cache,mockbin};chmod 700 "$work/runtime"
fixture=$(mktemp "$PWD/ci-youtube-native.XXXXXXXX.qml")
cp tests/fixtures/NotificationYouTubeDocumentPhysicalNative.qml "$fixture"
cat > "$work/mockbin/xdg-open" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" > "$XDG_RUNTIME_DIR/youtube-open-argv"
EOF
chmod +x "$work/mockbin/xdg-open"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1920x1080' > "$work/sway.conf"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman sway --config "$work/sway.conf" > "$work/sway.log" 2>&1 &
swaypid=$!;ptrpid=""
trap '[ -z "$ptrpid" ] || kill "$ptrpid" 2>/dev/null || true; kill "$swaypid" 2>/dev/null || true; rm -f "$fixture"' EXIT
socket="";for i in {1..60};do socket=$(find "$work/runtime" -type s -name 'wayland-*' -print -quit);[ -z "$socket" ]||break;sleep .25;done
[ -n "$socket" ]||{ cat "$work/sway.log";exit 1; }
touch "$work/log"
env PA_FINANCE_PRIVATE_POINTER=HEADLESS_TEST_ONLY PA_DOCUMENT_POINTER_MIN=3 XDG_RUNTIME_DIR="$work/runtime" WAYLAND_DISPLAY="$socket" python3 -B tests/components/finance_document_physical_pointer.py "$work/log" > "$work/pointer.log" 2>&1 &
ptrpid=$!
set +e
env -u SWAYSOCK PATH="$work/mockbin:$PATH" PA_YOUTUBE_PRIVATE_ROUTE=YES_SYNTHETIC_ONLY HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$socket" DISPLAY= timeout 90s dbus-run-session quickshell --no-color -p "$fixture" > "$work/log" 2>&1
result=$?;if [ "$result" != 0 ];then kill "$ptrpid" 2>/dev/null;fi
cat "$work/pointer.log";wait "$ptrpid";pointer_result=$?;rg 'FINANCE_(PHYSICAL|POINTER)|YOUTUBE_|ERROR:' "$work/log" | tail -25;echo "RESULT $result POINTER $pointer_result";exit $((result||pointer_result))
