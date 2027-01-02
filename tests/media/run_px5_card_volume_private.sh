#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px5-sd-slot-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/Px5SaveCardSlotNative.qml" "$run/shell.qml"
mkdir -p "$run/card-data"
python3 "$root/tests/media/seed_px5_card_fixture.py" "$run/card-data"
python3 "$root/services/media/Px5CardVolume.py" --data-dir "$run/card-data" --offline-confirmed
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 2200x1400\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
export PA_PX5_CARD_FIXTURE_DATA="$run/card-data"
export PA_SD_DESKTOP_POSE_TEST=1
for top in 145 45; do
 PA_SD_SLOT_WIDTH=$([[ $top == 145 ]] && echo 520 || echo 360) PA_SD_SLOT_TOP=$top timeout 30s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -60 "$run/result.log"; exit 1; }
 rg "PX5_SD_SLOT_NATIVE_PASS" "$run/result.log" || { tail -60 "$run/result.log"; exit 1; }
  if [[ "$top" == 45 ]]; then rg "PX5_CARD_VOLUME_RESTART_PASS" "$run/result.log"; rg "PX5_DESKTOP_POSE_COLD_PASS" "$run/result.log"; rg "PX5_DESKTOP_POSE_NO_GRANT_PASS" "$run/result.log"; else rg "PX5_DESKTOP_POSE_SAVED_PASS" "$run/result.log"; fi
done

' native "$run"

python3 "$root/tests/media/seed_px5_card_fixture.py" "$run/card-data" --verify
