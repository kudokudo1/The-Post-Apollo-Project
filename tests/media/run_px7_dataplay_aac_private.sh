#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px7-dataplay-aac.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/MediaDeckPx7DataPlayAacNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
export PA_DATAPLAY_AAC_PATH="$run/synthetic.m4a"
ffmpeg -nostdin -v error -f s16le -ar 48000 -ac 2 -i /dev/zero -t 0.2 -c:a aac -profile:a aac_low -b:a 256k -f ipod "$PA_DATAPLAY_AAC_PATH"
export PA_DATAPLAY_AAC_IDENTITY="$(python3 -c "import os,sys; s=os.stat(sys.argv[1]); print(*[s.st_dev,s.st_ino,s.st_size,s.st_mtime_ns,s.st_ctime_ns],sep=chr(58))" "$PA_DATAPLAY_AAC_PATH")"
timeout 50s qs --no-color -p "$run/shell.qml" >"$run/disc.log" 2>&1 || { rg "PX7_DATAPLAY_AAC_|Encoded|encodedProbe|ReferenceError|TypeError" "$run/disc.log" | tail -60 || true; tail -6 "$run/disc.log"; exit 1; }
rg "PX7_DATAPLAY_AAC_NATIVE_PASS" "$run/disc.log"
' native "$run"
