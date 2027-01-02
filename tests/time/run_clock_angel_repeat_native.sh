#!/usr/bin/env bash
# Hosted-only real Quickshell widgets and owners, private Sway and fixture stores.
set -euo pipefail
[[ ${CI:-} == true && ${GITHUB_ACTIONS:-} == true ]] || exit 2
backend=${1:?}; [[ $backend == software || $backend == rhi ]]
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
work=$(mktemp -d); sway_pid=""
trap 'if [[ -n "$sway_pid" ]]; then kill "$sway_pid" 2>/dev/null || true; fi; rm -rf "$work"' EXIT
chmod 755 "$work"; mkdir -m700 "$work/runtime"; mkdir "$work/home" "$work/source"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1280x900' > "$work/sway.conf"
chown -R nobody "$work/home" "$work/runtime"
install -m755 "$(command -v sway)" "$work/sway-headless"
runuser -u nobody -- env HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman "$work/sway-headless" --config "$work/sway.conf" > "$work/sway.log" 2>&1 &
sway_pid=$!
socket=""
for i in {1..60}; do socket=$(find "$work/runtime" -type s -name 'wayland-*' -print -quit); [[ -z $socket ]] || break; sleep .25; done
[[ -n $socket ]] || { cat "$work/sway.log"; exit 1; }
# Only TimeHostControl.py is substituted in this disposable source overlay.
# Actual TimeSettings, AngelObservationsStore, and all mounted QML are unchanged.
for dir in widgets components assets scripts modules; do ln -s "$root/$dir" "$work/source/$dir"; done
mkdir "$work/source/services" "$work/source/services/time"
for entry in "$root"/services/*; do [[ ${entry##*/} == time ]] || ln -s "$entry" "$work/source/services/${entry##*/}"; done
for entry in "$root"/services/time/*; do [[ ${entry##*/} == TimeHostControl.py ]] || ln -s "$entry" "$work/source/services/time/${entry##*/}"; done
cp "$root/tests/time/clock_host_repeat_fixture.py" "$work/source/services/time/TimeHostControl.py"
for mode in host recoverable already-saved conflict write-failure disk-missing; do
    state="$work/$mode"; mkdir "$state" "$state/data" "$state/config" "$state/cache"
    if [[ $mode == host ]]; then cp "$root/tests/fixtures/ClockHostRepeatNative.qml" "$work/source/shell.qml"; else cp "$root/tests/fixtures/AngelRecoveryRetryNative.qml" "$work/source/shell.qml"; fi
    env HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$state/data" XDG_CONFIG_HOME="$state/config" XDG_CACHE_HOME="$state/cache" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system" XDG_SESSION_ID=pa-synthetic-not-a-real-session PA_CLOCK_HOST_REPEAT=PRIVATE_SYNTHETIC_ONLY PA_CLOCK_REPEAT_ROOT="$work" PA_ANGEL_RECOVERY_TEST="$mode" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND="$backend" LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$socket" DISPLAY= timeout 40s dbus-run-session quickshell --no-color -p "$work/source/shell.qml" > "$state/native.log" 2>&1 || { tail -100 "$state/native.log"; exit 1; }
    if [[ $mode == host ]]; then
        grep 'CLOCK_HOST_REPEAT_NATIVE_PASS' "$state/native.log"
        grep 'CLOCK_CALIBRATION_RESET_NATIVE_PASS' "$state/native.log"
        python3 -B - "$state/data" <<'PY'
import pathlib,sys,json
root=pathlib.Path(sys.argv[1]); files=list(root.rglob("time-settings-v1.json"));assert len(files)==1 and json.loads(files[0].read_text())["displayOffsetMs"]==0
print("CLOCK_CALIBRATION_RESET_PRIVATE_STORE_PASS")
p=pathlib.Path(sys.argv[1])/'host-repeat-fixture.trace';assert p.read_text().splitlines()==['1','2','3','4']
print('CLOCK_HOST_REPEAT_PRIVATE_PROCESS_PASS four exact host status requests')
PY
    else
        grep "ANGEL_RETRY_NATIVE_PASS $mode" "$state/native.log"
        python3 -B - "$state/data" "$mode" <<'PY'
import pathlib,json,sys
root=pathlib.Path(sys.argv[1]);mode=sys.argv[2];files=list(root.rglob('fixture-original-journal.json'));assert len(files)==1
p=files[0].parent;journal=p/'angel-observations-v1.json';draft=p/'angel-note-draft-v1.json';j0=files[0].read_bytes();d0=(p/'fixture-original-draft.json').read_bytes()
if mode=='disk-missing':
    assert not journal.exists() and (p/'fixture-blocked-original-journal.json').read_bytes()==j0 and draft.read_bytes()==d0
elif mode=='write-failure':
    assert journal.is_dir() and (p/'fixture-blocked-original-journal.json').read_bytes()==j0 and draft.read_bytes()==d0
else:
    row=json.loads(journal.read_text())['observations'];assert len(row)==1 and row[0]['id']=='a1'
    if mode=='recoverable': assert row[0]['note']=='Fixture recovered note' and json.loads(draft.read_text())['draft'] is None
    elif mode=='already-saved': assert journal.read_bytes()==j0 and json.loads(draft.read_text())['draft'] is None
    else: assert journal.read_bytes()==j0 and draft.read_bytes()==d0
print('ANGEL_REPEAT_PRIVATE_DB_PASS',mode)
PY
    fi
done
