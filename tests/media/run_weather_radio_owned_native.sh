#!/usr/bin/env bash
set -euo pipefail
[[ ${PA_WEATHER_RADIO_TEST:-} == DISPOSABLE_ONLY ]] || exit 64
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
d=$(mktemp -d /var/tmp/pa-weather-audio-test.XXXXXX)
trap 'rm -rf -- "$d"' EXIT
host_net=$(readlink /proc/self/ns/net)
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 PA_MOUNT_WEATHER_ROUTE="${PA_MOUNT_WEATHER_ROUTE:-0}" PA_WEATHER_ROUTE_TEST_DECK="${PA_WEATHER_ROUTE_TEST_DECK:-0}" PA_WEATHER_TEST_DECK_WIDTH="${PA_WEATHER_TEST_DECK_WIDTH:-520}" /usr/bin/unshare -Urnmp --fork --mount-proc \
    bash -s -- "$d" "$root" "$host_net" <<'FIXTURE'
set -euo pipefail
d=$1 root=$2 host_net=$3
mount --make-rprivate /
if [[ -d /dev/snd ]]; then mount -t tmpfs tmpfs /dev/snd; fi
if [[ -d /run/user ]]; then mount -t tmpfs tmpfs /run/user; fi
if [[ -d /var/home ]]; then mount -t tmpfs tmpfs /var/home; fi
if [[ -d /home && ! -L /home ]]; then mount -t tmpfs tmpfs /home; fi
test "$(readlink /proc/self/ns/net)" != "$host_net"
test ! -d /dev/snd || ! compgen -G '/dev/snd/*' >/dev/null
ip link set lo up
export HOME="$d/home" XDG_RUNTIME_DIR="$d/runtime"
export XDG_CONFIG_HOME="$d/config" XDG_CACHE_HOME="$d/cache" XDG_DATA_HOME="$d/data"
export PIPEWIRE_RUNTIME_DIR="$XDG_RUNTIME_DIR" PIPEWIRE_REMOTE=pipewire-0
export PULSE_SERVER="unix:$d/absent-pulse" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$d/absent-system"
export HOST_NET_NS="$host_net"
mkdir -m 700 "$HOME" "$XDG_RUNTIME_DIR"
mkdir -p "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d"
cat > "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/99-no-hardware.conf" <<'CONF'
wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled } }
CONF
cd "$d"
dbus-run-session -- /usr/bin/python3 -IB "$root/tests/media/weather_radio_owned_native.py" "$root/scripts/media"
FIXTURE
