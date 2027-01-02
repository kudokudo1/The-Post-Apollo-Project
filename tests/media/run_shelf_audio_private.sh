#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/shelf-audio.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/ShelfAudioDiscNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QUICK_BACKEND=software WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
mkdir -p "$run/Music"
for ext in mp3 flac wav ogg oga; do
  case "$ext" in mp3) codec=libmp3lame;; flac) codec=flac;; wav) codec=pcm_s16le;; *) codec=libvorbis;; esac
  ffmpeg -nostdin -v error -f lavfi -i anullsrc=r=48000:cl=stereo -t 0.5 -c:a "$codec" "$run/Music/Silent.$ext"
done
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
timeout 95s qs --no-color -p "$run/shell.qml" >"$run/shelf.log" 2>&1 || { rg "SHELF_AUDIO_|ReferenceError|TypeError" "$run/shelf.log" | tail -40 || true; tail -6 "$run/shelf.log"; exit 1; }
rg "SHELF_AUDIO_NATIVE_PASS" "$run/shelf.log"
' native "$run"
