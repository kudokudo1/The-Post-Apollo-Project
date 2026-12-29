#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px9-disc-cue-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/Px9DiscCueMemoryNative.qml" "$run/shell.qml"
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
export WAYLAND_DISPLAY=wayland-1 PA_OPTICAL_CAPTURE="$run" QT_FFMPEG_DECODING_HW_DEVICE_TYPES=,
ffmpeg -hide_banner -loglevel error -f lavfi -i color=c=black:s=160x120:r=24 -t 12 -an -c:v libx264 "$run/fixture.mp4"
export PA_PX9_DVD_ROW=$(PYTHONPATH="$run/scripts/media" python3 -B -c "from hifi_choose_video import exact; import json,sys; print(json.dumps(exact(sys.argv[1])))" "$run/fixture.mp4")
mkdir -p "$run/other"
cp "$run/fixture.mp4" "$run/other/fixture.mp4"
export PA_PX9_DVD_OTHER=$(PYTHONPATH="$run/scripts/media" python3 -B -c "from hifi_choose_video import exact; import json,sys; print(json.dumps(exact(sys.argv[1])))" "$run/other/fixture.mp4")
timeout 60s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { rg "PX9_DISC_CUE_|ReferenceError|TypeError" "$run/result.log" | tail -30; tail -20 "$run/result.log"; exit 1; }
rg "PX9_DISC_CUE_MEMORY_NATIVE_PASS" "$run/result.log"
' native "$run"
