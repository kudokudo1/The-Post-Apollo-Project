#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/apollosong-hdmi-switch-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
wayland-scanner client-header "$root/tests/media/hdmi_switch_virtual_pointer.xml" "$run/hdmi-switch-pointer.h"
wayland-scanner private-code "$root/tests/media/hdmi_switch_virtual_pointer.xml" "$run/hdmi-switch-pointer.c"
cc -I"$run" -o "$run/vptr" "$root/tests/media/hdmi_switch_virtual_pointer.c" "$run/hdmi-switch-pointer.c" -lwayland-client
cp "$root/tests/fixtures/ApolloSongHdmiSwitchNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1000x800\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
timeout 30s qs --no-color -p "$run/shell.qml" >"$run/hdmi.log" 2>&1 & q=$!
for ((i=0;i<100;i++)); do rg -q "HDMI_SWITCH_AT" "$run/hdmi.log" && break; sleep .1; done
read _ _ _ x y < <(rg "HDMI_SWITCH_AT" "$run/hdmi.log" | head -1)
"$run/vptr" "$x" "$y"
wait "$q" || { tail -70 "$run/hdmi.log"; exit 1; }
rg "HDMI_SWITCH_(AT|PASS)" "$run/hdmi.log"
' native "$run"
