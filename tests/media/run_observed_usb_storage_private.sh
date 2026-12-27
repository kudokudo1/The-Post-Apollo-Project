#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/observed-usb-storage-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
fixture=${1:-ApolloSongObservedUsbStorageNative}
case "$fixture" in
  ApolloSongObservedUsbStorageNative) pass=APOLLOSONG_USB_STORAGE_NATIVE_PASS ;;
  ApolloSongObservedUsbStorageLayerNative) pass=USB_STORAGE_LAYER_PASS ;;
  ApolloSongObservedUsbStoragePhysicalNative) pass=USB_STORAGE_PHYSICAL_PASS ;;
  ApolloSongObservedUsbRearNative) pass=USB_STORAGE_REAR_PASS ;;
  ApolloSongStoragePigtailRetirementNative) pass=USB_STORAGE_PIGTAIL_RETIREMENT_PASS ;;
  *) exit 2 ;;
esac
cp "$root/tests/fixtures/$fixture.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
pass=$2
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
timeout 30s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -60 "$run/result.log"; exit 1; }
rg "$pass" "$run/result.log" || { tail -60 "$run/result.log"; exit 1; }
' native "$run" "$pass"
