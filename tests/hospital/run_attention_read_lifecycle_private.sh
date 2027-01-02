#!/bin/bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
run=$(mktemp -d /var/tmp/hospital-attention-read-receipt.XXXXXXXX)
trap 'rm -rf "$run"' EXIT
cp "$root/tests/fixtures/HospitalAttentionLifecycleNative.qml" "$run/shell.qml"
for path in widgets components services assets scripts;do ln -s "$root/$path" "$run/$path";done
mkdir -m700 -p "$run/runtime" "$run/bin"
cat > "$run/bin/bash" <<'MOCK'
#!/bin/bash
[[ "$1" == "-lc" && "$(command -v gh)" == "$HOME/bin/gh" ]] || exit 99
shift
exec /bin/bash -c "$@"
MOCK
cat > "$run/bin/gh" <<'MOCK'
#!/bin/bash
set -euo pipefail
[[ "$1" == api ]] || exit 99
if [[ "$2" == user ]];then
 n=0;[[ ! -f "$HOME/count" ]]||read -r n<"$HOME/count";n=$((n+1));echo "$n">"$HOME/count";echo fixture-viewer;exit 0
fi
[[ "$2" == graphql ]] || exit 99
read -r n<"$HOME/count"
sleep .25
if [[ "$n" == 1 && "$*" == *name=second* ]];then echo '{"data":{"repository":null}}';else echo '{"data":{"repository":{"pullRequests":{"nodes":[]}}}}';fi
MOCK
chmod 700 "$run/bin/"*
bwrap --unshare-net --ro-bind / / --bind "$run" "$run" --dev-bind /dev /dev --proc /proc --  env -i LANG=C.UTF-8 TMPDIR="$run" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/no-bus" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$run/no-system" GH_CONFIG_DIR="$run/config" PATH="$run/bin:/usr/bin" timeout 20s qs --no-color -p "$run/shell.qml" >"$run/log" 2>&1 || { cat "$run/log";cat "$run/count" 2>/dev/null||true;exit 1; }
grep 'HOSPITAL_ATTENTION_LIFECYCLE_PASS' "$run/log"
test "$(cat "$run/count")" -eq 2
