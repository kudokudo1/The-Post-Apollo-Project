#!/usr/bin/env bash
# Explicit disposable native qualification; no live shell reload or checkout.
set -euo pipefail
if [[ "${POST_APOLLO_BASELINE_PILOT:-}" != DISPOSABLE_ONLY ]]; then
    echo "Set POST_APOLLO_BASELINE_PILOT=DISPOSABLE_ONLY for this test only." >&2
    exit 2
fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
qs_bin="$(command -v qs || command -v quickshell)" || {
    echo "Native Quickshell binary required." >&2; exit 2;
}
temp="$(mktemp -d)"
trap 'rm -rf -- "$temp"' EXIT
mkdir -p "$temp/services/system" "$temp/runtime"
chmod 700 "$temp/runtime"
for file in BaselinePilotOwner.qml BaselineObservationReceiver.js SystemObservationHistory.js CircularHistory.js baseline_reader.py baseline_worker.py; do
    cp -- "$root/services/system/$file" "$temp/services/system/$file"
done
cp -- "$root/tests/cpuplus/fixtures/BaselinePilotNative.qml" "$temp/shell.qml"
# Unique configuration and runtime paths. Do not address the running desktop.
echo "BASELINE_NATIVE_STAGE=launch"
"$qs_bin" --version
set +e
env -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$temp/runtime" QT_QPA_PLATFORM=offscreen timeout --kill-after=3s 20s "$qs_bin" -p "$temp/shell.qml" >"$temp/test.log" 2>&1
rc=$?
set -e
cat "$temp/test.log"
printf 'BASELINE_NATIVE_EXIT=%s\n' "$rc"
if [[ "$rc" == 124 || "$rc" == 137 ]]; then
    echo "BASELINE_NATIVE_TIMEOUT=1"
fi
if [[ "$rc" != 0 ]] || grep -q 'BASELINE_NATIVE_FAIL' "$temp/test.log" || ! grep -q 'BASELINE_NATIVE_NORMAL_PASS' "$temp/test.log" || ! grep -q 'BASELINE_NATIVE_STOP_PASS' "$temp/test.log" || ! grep -q 'BASELINE_NATIVE_PASS' "$temp/test.log"; then
    echo "BASELINE_NATIVE_RESULT=FAIL" >&2
    exit 1
fi
echo "BASELINE_NATIVE_RESULT=PASS"
