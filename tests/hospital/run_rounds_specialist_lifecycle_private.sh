#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-rounds-read-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalRoundsSpecialistsLifecycleNative.qml" "$run/shell.qml"
for path in widgets components assets scripts;do ln -s "$root/$path" "$run/$path";done
mkdir -m700 -p "$run/runtime" "$run/bin" "$run/.local/bin" "$run/services/hospital"
# Copy actual service QML so only our fixture JSON is at its relative registry path.
cp "$root/services/hospital/"{HospitalRoundsService,HospitalAuditService,HospitalSpecialistRegistryService}.qml "$run/services/hospital/"
printf '%s\n' '{"specialists":[{"id":"fixture-a","name":"Fixture A","command":"true"},{"id":"fixture-b","name":"Fixture B","command":"fixture-unavailable"}]}' >"$run/hospital-specialists.json"
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" ]] || exit 99
shift
if [[ "$2" == hospital-specialist-probe ]];then
 n=0;[[ ! -f "$HOME/probe-count" ]]||read -r n<"$HOME/probe-count";n=$((n+1));echo "$n">"$HOME/probe-count"
 sleep .3
 if [[ "$n" == 1 ]];then printf 'fixture-a\tREADY\t/usr/bin/true\n';exit 0;fi
fi
exec /bin/bash -c "$@"
MOCK
cat > "$run/.local/bin/px" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1" == audit && "$2" == fixture/floor* ]] || exit 99
f="$HOME/count-${2##*/}";n=0;[[ ! -f "$f" ]]||read -r n<"$f";n=$((n+1));echo "$n">"$f"
[[ "$2" == fixture/floor0 ]]&&sleep .25||sleep .70
if [[ "$2" == fixture/floor1 && "$n" == 1 ]];then echo '{}';exit 0;fi
printf '{"requested":"%s","repository":"%s","status":"NO_WORKFLOWS","workflows":{"count":0,"items":[]},"runs":{"count":0},"rooms":{"count":0,"items":[]}}\n' "$2" "$2"
MOCK
chmod 700 "$run/bin/bash" "$run/.local/bin/px"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" PATH="$run/bin:/usr/bin" timeout 22s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log";cat "$run"/count-* "$run/probe-count" 2>/dev/null || true;exit 1; }
grep 'HOSPITAL_ROUNDS_SPECIALIST_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count-floor0")" -eq 2
test "$(cat "$run/count-floor1")" -eq 2
test "$(cat "$run/probe-count")" -eq 2
