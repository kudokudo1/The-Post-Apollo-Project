#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d /tmp/pa-semantic-cold.XXXXXXXX);echo "$work";mkdir -p "$work"/{home,runtime,data,config,cache};chmod 700 "$work/runtime";fixture=$(mktemp "$PWD/ci-semantic-cold.XXXXXXXX.qml");cp tests/fixtures/NotificationSemanticColdNative.qml "$fixture"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1920x1080' > "$work/sway.conf"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman sway --config "$work/sway.conf" > "$work/sway.log" 2>&1 & pid=$!;trap 'kill "$pid" 2>/dev/null || true;rm -f "$fixture"' EXIT
for i in {1..60};do socket=$(find "$work/runtime" -type s -name 'wayland-*' -print -quit);[ -z "$socket" ]||break;sleep .15;done
[ -n "$socket" ]||exit 1
for phase in seed cold;do env -u SWAYSOCK PA_SEMANTIC_PRIVATE=YES_SYNTHETIC_ONLY PA_SEMANTIC_PHASE="$phase" HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$socket" DISPLAY= timeout 40s dbus-run-session quickshell --no-color -p "$fixture" > "$work/$phase.log" 2>&1 || { rg 'SEMANTIC_|ERROR:' "$work/$phase.log"|tail -16;exit 1; };rg 'SEMANTIC_|ERROR:' "$work/$phase.log"|tail -15;done
