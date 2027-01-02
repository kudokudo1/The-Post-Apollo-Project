#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-chart-read-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalChartReadsLifecycleNative.qml" "$run/shell.qml"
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
[[ "$1" == hospital && ("$2" == chart-entries || "$2" == chart-suggestions) && "$3" == --scope ]] || exit 99
kind="$2-$4"
counter="$HOME/count-$kind"; n=0;[[ ! -f "$counter" ]] || read -r n < "$counter";n=$((n+1));echo "$n">"$counter"
[[ "$4" == PATIENT ]] && sleep .25 || sleep .70
if [[ "$kind" == chart-entries-ROOM && "$n" == 2 ]];then echo '{}'
elif [[ "$kind" == chart-suggestions-ROOM && "$n" == 3 ]];then echo '[]';echo 'late stderr' >&2
else echo '[]';fi
MOCK
chmod 700 "$run/bin/bash" "$run/.local/bin/px"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" PATH="$run/bin:/usr/bin" timeout 22s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log";cat "$run"/count-* 2>/dev/null || true;exit 1; }
grep 'HOSPITAL_CHART_READ_LIFECYCLE_PASS' "$run/log"
for scope in ROOM PATIENT;do test "$(cat "$run/count-chart-entries-$scope")" -eq 3;test "$(cat "$run/count-chart-suggestions-$scope")" -eq 5;done
