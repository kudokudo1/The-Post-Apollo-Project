#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/px7-encoded.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/MediaDeckPx7CdWavNative.qml" "$run/shell.qml"
for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1; root=$2
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
export QT_QUICK_BACKEND=software WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY POST_APOLLO_JAMENDO_CLIENT_ID
# Actual capture worker receives synthetic, non-musical PCM and performs its
# production finalize/identity/format/lease verification. Export only the test
# receipt into the native UI; no live PipeWire or real source file is touched.
PA_PX7_CD_PROOFS=$(PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$root/tests/audio" python3 -B - <<PY
import json
from test_hifi_voice_o_graph_record import test
proofs=[]
for mode, kind in (("data-cdr-wav","px7-data-cdr-recorded"),("mini-cdr-wav","px7-mini-cdr-recorded")):
    events=[]
    assert test("/usr/bin/ffmpeg", mode=mode, receipt_sink=events.append)==(0,"saved")
    e=events[0]
    proofs.append(dict(kind=kind,codec=e["codec"],format=e["format"],uri=e["take"],path=e["path"],identity=e["identity"],seconds=e["seconds"]))
print(json.dumps(proofs))
PY
)
export PA_PX7_CD_PROOFS
printf "xwayland disable\noutput HEADLESS-1 mode --custom 1900x1600\n" >"$run/sway.conf"
install -m 755 /usr/bin/sway /tmp/sway
/tmp/sway -c "$run/sway.conf" >"$run/sway.log" 2>&1 & p=$!
trap "kill $p 2>/dev/null || true" EXIT
for ((i=0;i<100;i++)); do [[ -S "$run/wayland-1" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=wayland-1
timeout 95s qs --no-color -p "$run/shell.qml" >"$run/disc.log" 2>&1 || { rg "PX7_CD_WAV_|Encoded|encodedProbe|ReferenceError|TypeError" "$run/disc.log" | tail -60 || true; tail -6 "$run/disc.log"; exit 1; }
rg "PX7_CD_WAV_NATIVE_PASS" "$run/disc.log"
' native "$run" "$root"
