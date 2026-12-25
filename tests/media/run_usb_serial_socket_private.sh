#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/usb-serial-socket-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/ApolloSongSerialSocketNative.qml" "$run/shell.qml"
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
timeout 30s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 & q=$!
# Optional render-only artifact from the isolated compositor. No live desktop.
for ((i=0;i<200;i++)); do
 if rg -q "USB_SERIAL_SOCKET_RENDER_READY" "$run/result.log" 2>/dev/null; then
  if command -v grim >/dev/null; then grim -g "400,245 220x175" "$run/preview.png" || true; fi
  break
 fi
 kill -0 "$q" 2>/dev/null || break
 sleep .04
done
for ((i=0;i<200;i++)); do
 if rg -q "USB_SERIAL_SOCKET_MATED_READY" "$run/result.log" 2>/dev/null; then
  if command -v grim >/dev/null; then grim -g "400,245 220x175" "$run/mated.png" || true; fi
  break
 fi
 kill -0 "$q" 2>/dev/null || break
 sleep .04
done
for ((i=0;i<200;i++)); do
 if rg -q "USB_SERIAL_BOTH_MATED_READY" "$run/result.log" 2>/dev/null; then
  if command -v grim >/dev/null; then grim -g "400,245 220x175" "$run/both.png" || true; fi
  break
 fi
 kill -0 "$q" 2>/dev/null || break
 sleep .04
done
wait "$q" || { tail -60 "$run/result.log"; exit 1; }
rg "USB_SERIAL_SOCKET_NATIVE_PASS" "$run/result.log" || { tail -60 "$run/result.log"; exit 1; }
' native "$run"
if [[ -n ${1:-} && -s "$run/preview.png" ]]; then cp "$run/preview.png" "$1"; fi
if [[ -n ${2:-} && -s "$run/mated.png" ]]; then cp "$run/mated.png" "$2"; fi
if [[ -n ${3:-} && -s "$run/both.png" ]]; then cp "$run/both.png" "$3"; fi
