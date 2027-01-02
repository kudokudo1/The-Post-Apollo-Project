#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/git-project-hunk-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/GitProjectHunkLifecycleNative.qml" "$run/shell.qml"
for path in widgets components services assets scripts; do ln -s "$root/$path" "$run/$path"; done
mkdir -m 700 "$run/runtime" "$run/bin" "$run/fixture-repo"
HOME="$run" XDG_CONFIG_HOME="$run/config" GIT_CONFIG_NOSYSTEM=1 git -C "$run/fixture-repo" init -q
printf 'before\n' >"$run/fixture-repo/fixture.txt"
HOME="$run" XDG_CONFIG_HOME="$run/config" GIT_CONFIG_NOSYSTEM=1 git -C "$run/fixture-repo" add fixture.txt
HOME="$run" XDG_CONFIG_HOME="$run/config" GIT_CONFIG_NOSYSTEM=1 git -C "$run/fixture-repo" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
printf 'after\n' >"$run/fixture-repo/fixture.txt"
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" ]] || exit 99
shift
exec /bin/bash -c "$@"
MOCK
cat > "$run/bin/gh" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1" == "project" ]] || exit 99
counter="$HOME/count"
n=0; [[ ! -f "$counter" ]] || read -r n <"$counter"; n=$((n+1)); echo "$n" >"$counter"
sleep .20
case "$2" in
 list) echo '{"projects":[{"id":"fixture","number":7,"title":"Fixture"}]}';;
 view) if [[ "$n" == 5 ]];then echo '{"id":"fixture","number":9,"title":"Wrong"}';else echo '{"id":"fixture","number":7,"title":"Fixture"}';fi;;
 field-list) echo '{"fields":[]}';;
 item-list) echo '{"items":[]}';;
 *) exit 99;;
esac
MOCK
chmod 700 "$run/bin/"*
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" GH_CONFIG_DIR="$run/config" PATH="$run/bin:/usr/bin" timeout 24s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log"; cat "$run/count" 2>/dev/null || true; exit 1; }
grep 'GIT_PROJECT_HUNK_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count")" -eq 10
