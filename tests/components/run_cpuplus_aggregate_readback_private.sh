#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/cpu-aggregate.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/CpuPlusAggregateReadbackNative.qml" "$run/shell.qml"
for dir in widgets components scripts assets services modules; do ln -s "$root/$dir" "$run/$dir"; done
mkdir -p "$run/fixture"
printf 'MemTotal: 32768000 kB\nMemAvailable: 16384000 kB\nSwapTotal: 0 kB\nSwapFree: 0 kB\n' > "$run/fixture/meminfo"
printf 'Filename Type Size Used Priority\n' > "$run/fixture/swaps"
printf 'some avg10=0.00 avg60=0.00 avg300=0.00 total=0\nfull avg10=0.00 avg60=0.00 avg300=0.00 total=0\n' > "$run/fixture/pressure"
printf '60\n' > "$run/fixture/swappiness"
printf 'cpu 100 0 10 1000 0 0 0 0 0 0\n' > "$run/fixture/stat"
: > "$run/fixture/diskstats"
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --tmpfs /etc/post-apollo --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --ro-bind "$run/fixture/meminfo" /proc/meminfo --ro-bind "$run/fixture/swaps" /proc/swaps --ro-bind "$run/fixture/pressure" /proc/pressure/memory --ro-bind "$run/fixture/swappiness" /proc/sys/vm/swappiness --ro-bind "$run/fixture/stat" /proc/stat --ro-bind "$run/fixture/diskstats" /proc/diskstats --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" XDG_STATE_HOME="$run/state"
export PA_READBACK_FIXTURE_ROOT="$run/fixture"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 QT_QUICK_BACKEND=software
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1200x900@60Hz\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
export SWAYSOCK=$(find "$run" -maxdepth 1 -type s -name "sway-ipc*.sock" -print -quit)
timeout 35s qs --no-color -p "$run/shell.qml" >"$run/native.log" 2>&1 || { tail -100 "$run/native.log"; exit 1; }
rg "CPU_AGGREGATE_READBACK_NATIVE_PASS" "$run/native.log" || { tail -100 "$run/native.log"; exit 1; }
' native "$run" "$root"
