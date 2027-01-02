#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/git-workflow-inspector-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/GitWorkflowInspectorLifecycleNative.qml" "$run/shell.qml"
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
[[ "$2" == fixture/repo ]] || exit 99
counter="$HOME/count-$1"
n=0;[[ ! -f "$counter" ]] || read -r n < "$counter";n=$((n+1));echo "$n" >"$counter"
sleep .35
case "$1" in
 workflows) echo '[]';;
 runs) if [[ "$n" != 2 ]];then echo '[]';fi;;
 inspect) [[ "$3" == 7 ]] || exit 99;echo '{"databaseId":7,"jobs":[]}';;
 logs) [[ "$3" == 7 ]] || exit 99;echo 'fixture log';if [[ "$n" == 2 ]];then echo 'late log error' >&2;fi;;
 *) exit 99;;
esac
MOCK
chmod 700 "$run/bin/bash" "$run/.local/bin/px"
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" PATH="$run/bin:/usr/bin" timeout 22s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log"; cat "$run"/count-* 2>/dev/null || true; exit 1; }
grep 'GIT_WORKFLOW_INSPECTOR_LIFECYCLE_PASS' "$run/log"
for type in workflows runs inspect logs; do test "$(cat "$run/count-$type")" -eq 3; done
