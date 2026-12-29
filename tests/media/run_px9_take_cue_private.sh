#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px9-take-cue.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/Px9TakeCueMemoryNative.qml" "$run/shell.qml"
for path in widgets components assets services modules; do ln -s "$root/$path" "$run/$path"; done
mkdir -p "$run/scripts/media"
for path in "$root"/scripts/*; do [[ $(basename "$path") == media ]] || ln -s "$path" "$run/scripts/"; done
for path in "$root"/scripts/media/*; do [[ $(basename "$path") == hifi_persistent_player.py ]] || ln -s "$path" "$run/scripts/media/"; done
# Fixture substitutes systemd service discovery ONLY. Its peer is the actual
# production controller/private MPD socket, attested via the normal client.
cat > "$run/scripts/media/hifi_persistent_player.py" <<'PY'
import os,sys,json
from pathlib import Path
from media_controller_cli import send
from media_controller_server import default_socket
if sys.argv[2]=="optical":
    peer=(Path(os.environ["XDG_RUNTIME_DIR"])/"peer").read_text()
    result=send(default_socket().with_name("owned-optical.sock"),"sources",owner_peer=peer)
    assert result["ok"]
    print(json.dumps({"state":"ready","peer":peer}))
else: print(json.dumps({"state":"idle"}))
PY
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
PYTHONPATH="$root/scripts/media" python3 -B "$root/tests/media/px9_cue_owner_fixture.py" "$run" >"$run/owner.log" 2>&1 & owner=$!
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p $owner 2>/dev/null || true" EXIT
for ((i=0;i<120;i++)); do [[ -S "$run/wayland-1" && -f "$run/peer" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1 PA_PX9_TAKE_ROWS="$(cat "$run/rows")"
timeout 75s qs --no-color -p "$run/shell.qml" >"$run/qml.log" 2>&1 || { rg "PX9_TAKE_CUE_|ReferenceError|TypeError|Failed to load|Syntax error|Expected token" "$run/qml.log" | tail -50 || true; tail -12 "$run/qml.log"; cat "$run/owner.log"; exit 1; }
rg "PX9_TAKE_CUE_MEMORY_NATIVE_PASS" "$run/qml.log"
touch "$run/stop"; wait "$owner"; rg "PX9_TAKE_CUE_OWNER_NATIVE_PASS" "$run/owner.log"
' native "$run" "$root"
