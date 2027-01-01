#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hifi-discovery-run.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/media/radio_directory_private_pointer.py" "$run/pointer.py"
cp "$root/tests/fixtures/MediaDeckUnloadedRadioNative.qml" "$run/shell.qml"
for path in widgets components assets services modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/scripts/media"
for path in "$root"/scripts/*; do
 [[ ${path##*/} == media ]] || ln -s "$path" "$run/scripts/${path##*/}"
done
for path in "$root"/scripts/media/*; do
 [[ ${path##*/} == hifi_radio_directory.py ]] || ln -s "$path" "$run/scripts/media/${path##*/}"
done
# Real production directory code, only synthetic transport. The private
# network namespace excludes external traffic and host audio.
cp "$root/scripts/media/hifi_radio_directory.py" "$run/scripts/media/hifi_radio_directory_impl.py"
cat > "$run/scripts/media/hifi_radio_directory.py" <<'PYFIX'
import argparse,json,sys
from hifi_radio_directory_impl import search
from headless_mpd import MediaBackendError
p=argparse.ArgumentParser();p.add_argument('--query');p.add_argument('--cursor');a=p.parse_args()
def fetch(params):
    if params.get('name')=='offline':raise MediaBackendError('SOURCE_OFFLINE','Fixture unavailable')
    return [{'lastcheckok':1,'codec':'MP3','stationuuid':'12345678-1234-1234-1234-123456789abc','name':'Fixture Station','url_resolved':'https://radio.example.net/silent-test','countrycode':'US'}]
try: print(json.dumps({'ok':True,'browse':search(a.query,a.cursor,fetch=fetch)}))
except MediaBackendError as e:print(json.dumps({'ok':False,'error':e.reason}));sys.exit(1)
PYFIX
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1700x1300\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1 PA_RADIO_PRIVATE_POINTER=HEADLESS_TEST_ONLY
timeout 40s qs --no-color -p "$run/shell.qml" >"$run/radio.log" 2>&1 & q=$!
for ((i=0;i<150;i++)); do rg -q "RADIO_SEARCH_FOCUS_AT" "$run/radio.log" && break; sleep .1; done
rg -q "RADIO_SEARCH_FOCUS_AT" "$run/radio.log" || { tail -80 "$run/radio.log"; exit 1; }
read _ _ _ x y < <(rg "RADIO_SEARCH_FOCUS_AT" "$run/radio.log" | head -1)
python3 -B "$run/pointer.py" "$x" "$y"
wait "$q" || { tail -80 "$run/radio.log"; exit 1; }
rg "HIFI_UNLOADED_RADIO_NATIVE_PASS" "$run/radio.log"
' native "$run"
