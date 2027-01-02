#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-room-read-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalRoomReadLifecycleNative.qml" "$run/shell.qml"
for path in widgets components services assets scripts;do ln -s "$root/$path" "$run/$path";done
mkdir -m700 -p "$run/runtime" "$run/bin" "$run/.local/bin"
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" ]] || exit 99
shift
exec /bin/bash -c "$@"
MOCK
cat > "$run/.local/bin/px" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1" == hospital && ("$2" == assignments || "$2" == room-reports) ]] || exit 99
counter="$HOME/count-$2"
n=0;[[ ! -f "$counter" ]] || read -r n < "$counter";n=$((n+1));echo "$n">"$counter"
sleep .3
if [[ "$n" == 2 ]];then
 if [[ "$2" == assignments ]];then echo '[]';sleep .1;echo 'late error' >&2;fi
else echo '[]';fi
MOCK
chmod 700 "$run/bin/bash" "$run/.local/bin/px"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" PATH="$run/bin:/usr/bin" timeout 24s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log"; cat "$run"/count-* 2>/dev/null || true; exit 1; }
grep 'HOSPITAL_ROOM_READ_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count-assignments")" -eq 3
test "$(cat "$run/count-room-reports")" -eq 3
