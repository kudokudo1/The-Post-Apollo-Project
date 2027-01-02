#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-room-review-reload.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalRoomReviewReloadNative.qml" "$run/shell.qml"
mkdir -m700 -p "$run/runtime" "$run/services/hospital"
ln -s "$root/components" "$run/components"
ln -s "$root/assets" "$run/assets"
python3 -B - "$root" "$run" <<'PY'
from pathlib import Path
import sys
root,run=map(Path,sys.argv[1:])
source=(root/"services/hospital/HospitalRoomLifecycleService.qml").read_text()
for old,new in [("/usr/libexec/post-apollo/hospital/hospital-room-request","fixture-request"),("/usr/libexec/post-apollo/hospital/hospital-room-read","fixture-read")]:
    assert source.count(old)==1
    source=source.replace(old,str(run/new))
(run/"services/hospital/HospitalRoomLifecycleService.qml").write_text(source)
PY
cat > "$run/fixture-request" <<'MOCK'
#!/bin/bash
[[ "$1" == --check ]] || { echo unexpected >"$HOME/forbidden";exit 99; }
echo '{"schema":"fixture","status":"REFUSED"}'
MOCK
cat > "$run/fixture-read" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1" == review && "$2" == fixture-review ]] || exit 99
n=0;[[ ! -f "$HOME/count" ]]||read -r n<"$HOME/count";n=$((n+1));echo "$n">"$HOME/count"
sleep .3
room="$2";[[ "$n" == 2 ]]&&room=foreign
printf '{"roomId":"%s","digest":"%064d","revision":9,"state":"ACTIVE","blockers":[]}\n' "$room" 0
if [[ "$n" == 1 ]];then sleep .15;echo 'late stderr' >&2;fi
MOCK
chmod 700 "$run/fixture-request" "$run/fixture-read"
bwrap --unshare-net --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" env -i LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-system PATH=/usr/bin timeout 20s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log";cat "$run/count" 2>/dev/null || true;exit 1; }
grep 'HOSPITAL_ROOM_REVIEW_RELOAD_NATIVE_PASS' "$run/log"
test "$(cat "$run/count")" -eq 3
test ! -e "$run/forbidden"
