#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-mixed-reload.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalMixedReloadLifecycleNative.qml" "$run/shell.qml"
mkdir -m700 -p "$run/runtime" "$run/services/hospital" "$run/widgets" "$run/bin" "$run/.local/bin"
for path in components assets scripts modules;do ln -s "$root/$path" "$run/$path";done
# Import actual service and view source. Only protected doctor reader's
# pinned native path is substituted in the test copy; no production change.
for p in "$root"/services/*;do [[ "${p##*/}" == hospital ]]||ln -s "$p" "$run/services/${p##*/}";done
for p in "$root"/services/hospital/*;do [[ "${p##*/}" == HospitalDoctorService.qml ]]||ln -s "$p" "$run/services/hospital/${p##*/}";done
python3 -B - "$root" "$run" <<'PY'
from pathlib import Path
import sys
root,run=map(Path,sys.argv[1:])
source=(root/"services/hospital/HospitalDoctorService.qml").read_text()
old="/usr/libexec/post-apollo/hospital/hospital-room-read"
assert source.count(old)==1
(run/"services/hospital/HospitalDoctorService.qml").write_text(source.replace(old,str(run/"fixture-doctor")))
PY
for p in "$root"/widgets/*;do
 case "${p##*/}" in HospitalRegisteredWorkerView.qml|HospitalRoomContinuityView.qml|HospitalRoomSuccessorView.qml|HospitalWorkforceManagerView.qml) cp "$p" "$run/widgets/";;*) ln -s "$p" "$run/widgets/${p##*/}";;esac
done
cat > "$run/fixture-doctor" <<'MOCK'
#!/bin/bash
[[ "$*" == doctor-directory ]]||exit 99
stage="$(cat "$HOME/manual-stage" 2>/dev/null || true)"
printf '%s doctor-directory\n' "$stage" >> "$HOME/commands"
sleep .4
echo '[{"id":"doctor-fixture","name":"Fixture"}]'
if [[ "$stage" == 0-fail ]];then echo "fixture doctor read error" >&2;fi
MOCK
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" ]]||exit 99
shift
exec /bin/bash -c "$@"
MOCK
cat > "$run/.local/bin/px" <<'MOCK'
#!/bin/bash
set -euo pipefail
# Only fictional read routes are permitted. Do not follow any unexpected
# command to the real CLI, provider, or native protected reader.
stage="$(cat "$HOME/manual-stage" 2>/dev/null || true)"
printf '%s %s\n' "$stage" "$1 $2" >>"$HOME/commands"
sleep .20
case "$1 $2" in
 'hospital rooms') echo '[{"id":"room-fixture","name":"Fixture"}]';;
 'hospital sessions') echo '[]';;
 'hospital room') [[ "$3" == room-fixture ]]||exit 99; echo '{"id":"room-fixture","patientId":"patient-fixture"}';;
 'hospital assignments') if [[ "$stage" == 3-fail ]];then echo '[{"roomId":"foreign"}]';else echo '[]';fi;;
 'hospital messages') echo '[]';;
 'hospital checkpoints') echo '[]';;
 'hospital room-reports') if [[ "$stage" == 1-fail ]];then echo '[{"roomId":"foreign"}]';else echo '[]';fi;;
 'hospital chart-entries') echo '[]';;
 'agent providers') if [[ "$stage" == 3-fail ]];then echo '[{}]';else echo '[{"id":"provider-fixture","name":"Fixture","available":false}]';fi;;
 'agent status') [[ "$3" == session-fixture ]]||exit 99;if [[ "$stage" == 0-fail ]];then echo '{"session":{"id":"foreign","status":"IDLE"}}';else echo '{"session":{"id":"session-fixture","status":"IDLE"}}';fi;;
 'agent session-succeed') [[ "$3" == --help ]]||exit 99;if [[ "$stage" == 2-fail ]];then echo 'incomplete help';exit 0;fi;echo 'px agent session-succeed --room-id --previous-session-id --new-session-id --previous-doctor-id --previous-provider-id --successor-doctor-id --successor-provider-id --assignment-id --repository --branch --working-directory --confirm --json';;
 *) echo "unexpected fixture-only command $1 $2" >&2;exit 99;;
esac
MOCK
chmod 700 "$run/fixture-doctor" "$run/bin/bash" "$run/.local/bin/px"
: >"$run/manual-stage"
bwrap --unshare-net --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" env -i LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-system PATH="$run/bin:/usr/bin" timeout 35s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { tail -100 "$run/log";cat "$run/commands" 2>/dev/null||true;exit 1; }
grep 'HOSPITAL_MIXED_RELOAD_NATIVE_PASS' "$run/log"
# Exact manual batch receipt count, excluding pre-existing automatic reads.
# The worker's existing periodic status read is permitted outside its actual
# short manual read admission; every manually scoped route is counted.
for round in fail ok;do
 for tab in 0 1 2 3;do
   marker="$tab-$round"
   case "$tab" in
     0) expected=6;;
     1) if [[ "$round" == fail ]];then expected=8;else expected=10;fi;;
     2) expected=11;;
     3) expected=5;;
   esac
   actual="$(awk -v target="$marker" '$1==target{n++}END{print n+0}' "$run/commands")"
   [[ "$actual" -eq "$expected" ]] || { cat "$run/commands"; printf 'manual route count %s expected %s got %s\n' "$marker" "$expected" "$actual"; exit 1; }
 done
done
