#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-unknown-outcome.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalRoomUnknownOutcomeNative.qml" "$run/shell.qml"
mkdir -p "$run/services/hospital"
ln -s "$root/components" "$run/components"
ln -s "$root/assets" "$run/assets"
# Test only: copy the actual service, replacing exactly two pinned native
# program paths with disposable fictional executables. No production
# setting, source checkout, native binary, or authority is changed.
python3 -B - "$root" "$run" <<'PY'
from pathlib import Path
import sys
root, run = map(Path, sys.argv[1:])
src = (root / "services/hospital/HospitalRoomLifecycleService.qml").read_text()
for old, new in (
    ("/usr/libexec/post-apollo/hospital/hospital-room-request", "fixture-request"),
    ("/usr/libexec/post-apollo/hospital/hospital-room-read", "fixture-read"),
):
    assert src.count(old) == 1
    src = src.replace(old, str(run / new))
(run / "services/hospital/HospitalRoomLifecycleService.qml").write_text(src)
PY
cat > "$run/fixture-request" <<'SH'
#!/bin/bash
if [[ "$1" == --check ]]; then
    printf '%s\n' '{"schema":"postapollo.hospital.native-client.v1","status":"INSTALLED"}'
    exit 0
fi
[[ "$1" == RESTORE ]] || exit 4
printf '%s\n' "$2" >> "$HOME/dispatch.log"
room=$2
action=$1
preserved=true
case "$room" in
    fixture-nonzero) exit 7 ;;
    fixture-crash) kill -TERM $$ ;;
    fixture-malformed) printf 'broken-json\n'; exit 0 ;;
    fixture-wrong-room) room=fixture-unrelated-room ;;
    fixture-wrong-action) action=TRASH ;;
    fixture-preservation) preserved=false ;;
    fixture-terminal) ;;
    *) exit 4 ;;
esac
printf '{"schema":"postapollo.connections.hospital-native-issuer-response.v1","status":"COMMITTED","action":"%s","roomId":"%s","revision":7,"originalPreserved":%s,"burnAllowed":false}\n' "$action" "$room" "$preserved"
SH
cat > "$run/fixture-read" <<'SH'
#!/bin/bash
[[ "$1" == review && "$2" == fixture-refresh-selection ]] || exit 4
printf '{"roomId":"%s","digest":"%064d","revision":9,"state":"ACTIVE","blockers":[]}\n' "$2" 0
SH
chmod +x "$run/fixture-request" "$run/fixture-read"
bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
set -euo pipefail
run=$1
export HOME="$run" XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus
unset WAYLAND_DISPLAY SWAYSOCK DISPLAY
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
timeout 25s qs --no-color -p "$run/shell.qml" >"$run/native.log" 2>&1 || { tail -80 "$run/native.log"; exit 1; }
rg "HOSPITAL_ORIGINAL_OUTCOME_HOLD_NATIVE_PASS" "$run/native.log"
[[ "$(wc -l < "$run/dispatch.log")" == 7 ]]
' native "$run"
