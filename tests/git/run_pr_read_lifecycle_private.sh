#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/git-pr-read-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/GitPrReadLifecycleNative.qml" "$run/shell.qml"
for path in widgets components services assets scripts; do ln -s "$root/$path" "$run/$path"; done
mkdir -m 700 "$run/runtime" "$run/bin"
# Keep the real provider's shell script and jq, without loading host login startup.
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" ]] || exit 99
shift
exec /bin/bash -c "$@"
MOCK
cat > "$run/bin/gh" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1 $2" == "api graphql" ]] || exit 99
counter="$HOME/count"
n=0; [[ ! -f "$counter" ]] || read -r n <"$counter"; n=$((n+1)); echo "$n" >"$counter"
sleep .3
case "$n" in
  1) echo '{"data":{"repository":{"defaultBranchRef":{"name":"main"},"mergeQueue":null}}}';;
  2) echo '{"data":{"repository":{"pullRequest":{"id":"fixture","number":7,"reviewThreads":{"totalCount":0,"nodes":[]}}}}}'; sleep .1; echo 'late error' >&2;;
  3) echo '{}';;
  4) echo '{"data":{"repository":{"pullRequest":{"id":"fixture","number":7,"reviewThreads":{"totalCount":0,"nodes":[]}}}}}';;
  5) echo '{"errors":[{"message":"fixture"}],"data":{"repository":{"defaultBranchRef":{"name":"main"},"mergeQueue":null}}}';;
  6) echo '{"data":{"repository":{"pullRequest":{"id":"fixture","number":7,"reviewThreads":{"totalCount":0,"nodes":[]}}}}}';;
  *) exit 99;;
esac
MOCK
chmod 700 "$run/bin/"*
env -u WAYLAND_DISPLAY -u SWAYSOCK -u DISPLAY QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" GH_CONFIG_DIR="$run/config" PATH="$run/bin:/usr/bin" timeout 18s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log"; cat "$run/count" 2>/dev/null || true; exit 1; }
grep 'GIT_PR_READ_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count")" -eq 6
