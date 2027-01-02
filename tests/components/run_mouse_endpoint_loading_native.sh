#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/mouse-endpoint-loading.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
mkdir -p "$run/home/fixture-sys/class/input" "$run/home/fixture-sys/devices/mock/input0/event10" "$run/udev" "$run/bin"
usb="$run/home/fixture-sys/devices/mock"
printf '%s\n' '25a7' > "$usb/idVendor"
printf '%s\n' 'fa07' > "$usb/idProduct"
printf '%s\n' 'Fixture Mouse' > "$usb/product"
printf '%s\n' 'Fixture Mouse' > "$usb/input0/name"
printf '%s\n' '13:10' > "$usb/input0/event10/dev"
printf '%s\n' 'E:ID_INPUT_MOUSE=1' > "$run/udev/c13:10"
ln -s ../../devices/mock/input0/event10 "$run/home/fixture-sys/class/input/event10"
printf '%s\n' '[{"identifier":"9639:64007:Fixture_Mouse","name":"Fixture Mouse","type":"pointer"}]' > "$run/home/fixture-inputs.json"
# Only the existing read-only GET_INPUTS query is emulated. Fail closed on
# anything else; no compositor connection, device capture or write authority.
cat > "$run/bin/swaymsg" <<'SCRIPT'
#!/bin/sh
[ "$#" = 3 ] && [ "$1" = -t ] && [ "$2" = get_inputs ] && [ "$3" = -r ] || exit 90
[ ! -e "$HOME/fail-sway" ] || exit 91
exec /usr/bin/cat "$HOME/fixture-inputs.json"
SCRIPT
chmod +x "$run/bin/swaymsg"
mkdir -m700 "$run/runtime"
for path in widgets components assets services; do ln -s "$root/$path" "$run/$path"; done
cp "$root/tests/fixtures/MouseEndpointLoadingNative.qml" "$run/shell.qml"
env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" --ro-bind "$run/home/fixture-sys" /sys --ro-bind "$run/udev" /run/udev/data bash -c '
set -euo pipefail
run=$1
export PATH="$run/bin:/usr/bin:/bin" HOME="$run/home" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 25s qs --no-color --log-rules "qml.info=true;qml.warning=true;qml.critical=true" -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -80 "$run/result.log"; exit 1; }
rg "MOUSE_ENDPOINT_LOADING_NATIVE_PASS" "$run/result.log"
# No actual profile Save or protected application took place in the fixture.
test -z "$(find "$run/data" -name mouse-button-profiles-v1.json -print 2>/dev/null || true)"
' native "$run"
