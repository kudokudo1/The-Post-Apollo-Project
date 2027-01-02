#!/bin/bash
set -euo pipefail
ulimit -c 0
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
fixture=""
trap 'if [[ "$fixture" =~ ^/tmp/pa-notes-n3d-[A-Za-z0-9_]+/notes\.db$ ]]; then rm -rf "$(dirname "$fixture")";fi; rm -rf "$work"' EXIT
scene="$work/scene"
mkdir -p "$scene" "$work"/{home,data,config,cache,state,runtime}
chmod 700 "$work/runtime"
# Use only exact checked-out source, never a user library or desktop. The native
# test intentionally damages the disposable manifest and synthetic data.
if [[ "${GITHUB_ACTIONS:-}" == true && "${PA_REPEAT_REQUIRE_LEGACY:-}" == 1 && "$(id -u)" == 0 ]]; then
    # actions/checkout owns the verified worktree as the host runner UID;
    # this disposable Fedora root container may read that exact checkout.
    # A per-command exception only; never alter global Git trust.
    git -c "safe.directory=$root" -C "$root" archive HEAD | tar -x -C "$scene"
else
    git -C "$root" archive HEAD | tar -x -C "$scene"
fi
cp "$scene/tests/fixtures/ReaderRepeatLifecycleNative.qml" "$scene/ci-reader-repeat.qml"
fixture=$(/usr/bin/python3 -I -B "$scene/scripts/notes/record_bridge_fixture.py" --new-fixture)
[[ "$fixture" =~ ^/tmp/pa-notes-n3d-[A-Za-z0-9_]+/notes\.db$ ]]
export PA_REPEAT_RECORD_FIXTURE="$fixture" PA_REPEAT_FIXTURE_ROOT="$work"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export PIPEWIRE_RUNTIME_DIR="$work/runtime" PIPEWIRE_REMOTE=no-pipewire PULSE_SERVER="unix:$work/no-pulse" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 QS_DISABLE_FILE_WATCHER=1
unset DISPLAY WAYLAND_DISPLAY SWAYSOCK DBUS_SESSION_BUS_ADDRESS
cd "$scene"
timeout 90s dbus-run-session quickshell --no-color -p "$scene/ci-reader-repeat.qml" > "$work/native.log" 2>&1 || { tail -70 "$work/native.log";exit 1; }
grep READER_REPEAT_NOTES_NATIVE_PASS "$work/native.log"
grep READER_REPEAT_PAGED_RELATIONS_NATIVE_PASS "$work/native.log"
grep READER_REPEAT_PRISM_NATIVE_PASS "$work/native.log"
if [[ "${PA_REPEAT_REQUIRE_LEGACY:-0}" == 1 ]]; then
    grep READER_REPEAT_TASKS_LEGACY_NATIVE_PASS "$work/native.log"
else
    grep -e READER_REPEAT_TASKS_LEGACY_NATIVE_PASS -e READER_REPEAT_TASKS_PROTECTED_HOLD_PASS "$work/native.log"
fi
! grep -q READER_REPEAT_FAIL "$work/native.log"
