#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px5-move-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/MediaDeckPx5CompositionMoveNative.qml" "$run/shell.qml"
cp "$root/tests/media/px5_composition_pointer.py" "$run/virtual.py"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 2200x1800\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
export PA_PX5_PRIVATE_POINTER=HEADLESS_TEST_ONLY
PA_MOVE_TICK=${PA_MOVE_TICK:-67} PA_MOVE_CORDS=${PA_MOVE_CORDS:-0} qs --no-color -p "$run/shell.qml" >"$run/qs.log" 2>&1 & q=$!
trap "kill $q $p 2>/dev/null || true" EXIT
for ((i=0;i<120;i++)); do if rg -q "PX5_MOVE_STATE" "$run/qs.log"; then break; fi; sleep .25; done
rg "PX5_MOVE_STATE" "$run/qs.log" || { tail -35 "$run/qs.log"; exit 1; }
sleep 1
python3 -B "$run/virtual.py" "$run/qs.log" || { tail -30 "$run/qs.log"; exit 1; }
' native "$run"
