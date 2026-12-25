#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/usb-observer-replay.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/ApolloSongUsbStorageReplayNative.qml" "$run/shell.qml"
for path in widgets components scripts assets modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/services/media"
for file in "$root"/services/*; do [[ $(basename "$file") == media ]] || ln -s "$file" "$run/services/$(basename "$file")"; done
for file in "$root"/services/media/*; do [[ $(basename "$file") == UsbStorageInventory.py ]] || ln -s "$file" "$run/services/media/$(basename "$file")"; done
cp "$root/tests/fixtures/usb_storage_replay_worker.py" "$run/services/media/UsbStorageInventory.py"
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" PA_USB_REPLAY_REPO="$root"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1200x900\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
timeout 30s qs --no-color -p "$run/shell.qml" >"$run/replay.log" 2>&1 || { tail -60 "$run/replay.log"; exit 1; }
rg "USB_STORAGE_REPLAY_NATIVE_PASS" "$run/replay.log"
' native "$run" "$root"
