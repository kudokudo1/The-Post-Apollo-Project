#!/usr/bin/env bash
# Hosted-only, real TimeW/Quickshell on private Sway. No input from a live desktop.
set -euo pipefail
[[ ${CI:-} == true && ${GITHUB_ACTIONS:-} == true ]] || { echo 'Hosted private instance only'; exit 1; }
backend=${1:-software}
[[ $backend == software || $backend == rhi ]]
mode=${2:-passive}
[[ $mode == passive || $mode == notes || $mode == retention ]]
work=$(mktemp -d)
fixture="$PWD/ci-timew-passive-open.qml"
sway_pid=""
trap 'if [ -n "$sway_pid" ]; then kill "$sway_pid" 2>/dev/null || true; fi; rm -f "$fixture"; rm -rf "$work"' EXIT
chmod 755 "$work"
mkdir -p "$work/home" "$work/runtime" "$work/data" "$work/config" "$work/cache" "$work/bin"
chmod 700 "$work/runtime"
printf '%s\n' 'xwayland disable' 'output HEADLESS-1 mode --custom 1024x768' > "$work/sway.conf"
chown -R nobody "$work/home" "$work/runtime"
install -m 755 "$(command -v sway)" "$work/sway-headless"
runuser -u nobody -- env HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman "$work/sway-headless" --config "$work/sway.conf" > "$work/sway.log" 2>&1 &
sway_pid=$!
wayland_socket=""; sway_socket=""
for i in {1..60}; do
    wayland_socket=$(find "$work/runtime" -type s -name 'wayland-*' -print -quit)
    sway_socket=$(find "$work/runtime" -type s -name 'sway-ipc*.sock' -print -quit)
    [[ -z $wayland_socket || -z $sway_socket ]] || break
    sleep .25
done
[[ -n $wayland_socket && -n $sway_socket ]] || { cat "$work/sway.log"; exit 1; }
# Seed the real local database with a synthetic browser name, never a URL/title.
export XDG_DATA_HOME="$work/data"
printf '%s\n' '{"schema_version":1,"kind":"sway-layout-selection-preview","preview_only":true,"captured_at_utc":"2026-12-31T00:00:00+00:00","label":"Synthetic browser","outputs":[{"connector":"HEADLESS-1","rect":{"x":0,"y":0,"width":1024,"height":768}}],"workspaces":[{"name":"1","output":"HEADLESS-1"}],"windows":[{"app_id":"firefox","workspace":"1","floating":false}]}' | /usr/bin/python3 -B -I services/time/MachineCheckpointStore.py save > "$work/saved.json"
if [[ $mode == notes ]]; then
/usr/bin/python3 -B -I - "$PWD" > "$work/saved-second.json" <<'PYMARK'
import sys,json,uuid
from pathlib import Path
sys.path.insert(0,str(Path(sys.argv[1])/"services/time"))
from MachineGeometryV2 import project_geometry
from MachineGeometryStoreV2 import save_pair
r={"x":0,"y":0,"width":1024,"height":768}
leaf={"type":"con","id":101,"app_id":"firefox","rect":r,"percent":1.0,"layout":"none","floating":"auto_off","nodes":[],"floating_nodes":[],"window_rect":None,"deco_rect":None,"geometry":None,"fullscreen_mode":0}
outputs=[{"name":"HEADLESS-1","active":True,"rect":r,"scale":1.0,"transform":"normal"}]
workspaces=[{"name":"1","output":"HEADLESS-1"}]
tree={"type":"root","nodes":[{"type":"output","name":"HEADLESS-1","nodes":[{"type":"workspace","name":"1","layout":"splith","rect":r,"nodes":[leaf],"floating_nodes":[]}]}]}
g=project_geometry(outputs,workspaces,tree,window_keys={101:str(uuid.uuid4())})
v={"schema_version":1,"kind":"sway-layout-selection-preview","preview_only":True,"captured_at_utc":"2026-12-31T00:00:00+00:00","label":"Second synthetic browser","outputs":[{"connector":o["connector"],"rect":o["rect"]} for o in g["outputs"]],"workspaces":[{"name":w["name"],"output":w["output"]} for w in g["workspaces"]],"windows":[{"app_id":w["app_id"],"workspace":w["workspace"],"floating":w["floating"]} for w in g["windows"]]}
print(json.dumps(save_pair(v,g)))
PYMARK
fi
/usr/bin/python3 -c 'import json,sys; assert json.load(open(sys.argv[1]))["status"]=="saved"' "$work/saved.json"
if [[ $mode == retention ]]; then
/usr/bin/python3 -B -I - "$PWD" "$work/saved.json" "$work/retention-ids.json" <<'PYRETENTION'
import json,sys,time
from pathlib import Path
sys.path.insert(0,str(Path(sys.argv[1])/"services/time"))
import MachineCheckpointStore as store
from MachineCheckpointAnnotations import set_annotation
first=json.load(open(sys.argv[2]))["checkpoint"]["id"]
document=store.load(first)["document"]
ids=[first]
for i in range(1,7):
    ids.append(store.save(dict(document,label=f"Synthetic Mark {i}"))["checkpoint"]["id"])
for cid in ids:
    original=store.load(cid)["checkpoint"]["label"]
    set_annotation(cid,display_name="EDIT "+original,note="NOTE "+original,expected_revision=0)
for cid in ids[-2:]:
    assert store.retention("trash",cid,False)["status"]=="trashed"
active=[r["id"] for r in store.listing()["checkpoints"]]
trash=[r["id"] for r in store.retention("list-trash")["checkpoints"]]
assert len(active)==5 and len(trash)==2
Path(sys.argv[3]).write_text(json.dumps({"active":active,"trash":trash}))
PYRETENTION
    export PA_TIMEW_RETENTION_FIXTURE="$work"
fi
export PA_TIMEW_PASSIVE_TRACE="$work/launch.trace"
cat > "$work/bin/gtk-launch" <<'SH'
#!/bin/sh
# No actual launch: the deliberate restore should call this once with firefox.
printf 'gtk-launch %s\n' "$1" >> "$PA_TIMEW_PASSIVE_TRACE"
[ "$#" = 1 ] && [ "$1" = firefox ] || exit 97
sleep 2
exit 1
SH
cat > "$work/bin/blocked-launch" <<'SH'
#!/bin/sh
printf 'unexpected %s\n' "${0##*/}" >> "$PA_TIMEW_PASSIVE_TRACE"
exit 97
SH
cat > "$work/bin/python3" <<'SH'
#!/bin/sh
# Record the entry seam without recording arguments, titles or checkpoint IDs.
case "${3##*/}" in MachineRestoreCheckpoint.py) printf 'restore-helper\n' >> "$PA_TIMEW_PASSIVE_TRACE" ;; esac
# Test-only refusal: run the real read against the private fixture, then
# deliver a failed exit after valid stdout. No write or real user store.
if [ -n "${PA_TIMEW_REPEAT_ROOT:-}" ] && [ -f "$PA_TIMEW_REPEAT_ROOT/repeat-fail-once" ]; then
    test "$XDG_DATA_HOME" = "$PA_TIMEW_REPEAT_ROOT/data" || exit 96
    mode=$(cat "$PA_TIMEW_REPEAT_ROOT/repeat-fail-once")
    if { [ "$mode" = capture ] && [ "${3##*/}" = MachineSaveBridgeV2.py ] && [ "${4:-}" = inspect ]; } ||
       { [ "$mode" = stored ] && [ "${3##*/}" = MachineCheckpointStore.py ] && [ "${4:-}" = list ]; }; then
        rm -- "$PA_TIMEW_REPEAT_ROOT/repeat-fail-once"
        /usr/bin/python3 "$@" || exit 96
        printf '%s\n' "$mode" >> "$PA_TIMEW_REPEAT_ROOT/repeat-fail-receipt"
        sleep .4
        exit 3
    fi
fi
if [ -n "${PA_TIMEW_RETENTION_FIXTURE:-}" ] && [ "${3##*/}" = MachineCheckpointStore.py ] && [ "${4:-}" = burn ]; then
    # Only the private CI synthetic database. First real Burn invokes the
    # existing cross-store protected-custody refusal; remove only our own
    # synthetic guard marker after that actual backend response.
    test "$XDG_DATA_HOME" = "$PA_TIMEW_RETENTION_FIXTURE/data" || exit 96
    printf '%s\n' "$5" >> "$PA_TIMEW_RETENTION_FIXTURE/burn-attempts"
    if [ ! -e "$PA_TIMEW_RETENTION_FIXTURE/held-first" ]; then
        hold="$XDG_DATA_HOME/post-apollo/machine/v3-exact-local-captures.db"
        test ! -e "$hold" || exit 96
        : > "$PA_TIMEW_RETENTION_FIXTURE/held-first"
        : > "$hold"
        /usr/bin/python3 "$@"; result=$?
        rm -- "$hold"
        exit "$result"
    fi
fi
exec /usr/bin/python3 "$@"
SH
cat > "$work/bin/gio" <<'SH'
#!/bin/sh
if [ "$1" = open ] || [ "$1" = launch ]; then
    printf 'unexpected gio\n' >> "$PA_TIMEW_PASSIVE_TRACE"; exit 97
fi
exec /usr/bin/gio "$@"
SH
chmod 755 "$work/bin/gtk-launch" "$work/bin/blocked-launch" "$work/bin/python3" "$work/bin/gio"
for launcher in firefox firefox-bin xdg-open sensible-browser; do ln -s blocked-launch "$work/bin/$launcher"; done
if [[ $mode == notes ]]; then
    cp tests/fixtures/TimeWStoredNotesNative.qml "$fixture"
elif [[ $mode == retention ]]; then
    cp tests/fixtures/TimeWRetentionNavigationNative.qml "$fixture"
else
    cp tests/fixtures/TimeWPassiveOpenNative.qml "$fixture"
fi
env PA_TIMEW_REPEAT_ROOT="$work" PA_CLOCK_PRIVATE_POINTER=HEADLESS_TEST_ONLY PATH="$work/bin:$PATH" HOME="$work/home" XDG_RUNTIME_DIR="$work/runtime" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system" XDG_SESSION_ID=pa-synthetic-not-a-real-session QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND="$backend" LIBGL_ALWAYS_SOFTWARE=1 WAYLAND_DISPLAY="$wayland_socket" SWAYSOCK="$sway_socket" I3SOCK="$sway_socket" DISPLAY= timeout 55s dbus-run-session quickshell --no-color -p "$fixture" |& tee "$work/native.log"
if [[ $mode == notes ]]; then
    grep -q TIMEW_STORED_NOTES_NATIVE_PASS "$work/native.log"
    [[ ! -s "$work/launch.trace" ]]
    /usr/bin/python3 -B -I - "$PWD" "$work/saved.json" "$work/saved-second.json" <<'PYCHECK'
import sys,json
from pathlib import Path
sys.path.insert(0,str(Path(sys.argv[1])/"services/time"))
from MachineCheckpointStore import connect,listing
first=json.load(open(sys.argv[2]))["checkpoint"]["id"];second=json.load(open(sys.argv[3]))["checkpoint"]["id"]
assert [r["id"] for r in listing()["checkpoints"]]==[first]
with connect(writable=False) as c:
    assert not c.execute("SELECT 1 FROM machine_checkpoint_geometry_v2 WHERE checkpoint_id=?",(second,)).fetchone()
    assert c.execute("SELECT 1 FROM machine_checkpoint_burn_receipts_v1 WHERE checkpoint_id=?",(second,)).fetchone()
print("TIMEW MODERN MARK NATIVE BURN DB PASS")
PYCHECK
    echo TIMEW_STORED_NOTES_NO_EXTERNAL_LAUNCH_PASS
    exit 0
fi
if [[ $mode == retention ]]; then
    grep -q TIMEW_RETENTION_NAVIGATION_NATIVE_PASS "$work/native.log"
    [[ ! -s "$work/launch.trace" ]]
    /usr/bin/python3 -B -I - "$PWD" "$work/retention-ids.json" "$work/burn-attempts" <<'PYRETENTIONCHECK'
import json,sys
from pathlib import Path
sys.path.insert(0,str(Path(sys.argv[1])/"services/time"))
import MachineCheckpointStore as store
from MachineCheckpointAnnotations import get_annotation
ids=json.load(open(sys.argv[2]));a,t=ids["active"],ids["trash"]
attempts=Path(sys.argv[3]).read_text().splitlines()
assert attempts==[a[2],a[2],a[4],t[1],t[0]],attempts
assert [r["id"] for r in store.listing()["checkpoints"]]==[a[0],a[1],a[3]]
assert not store.retention("list-trash")["checkpoints"]
with store.connect(writable=False) as c:
    burned={r["checkpoint_id"] for r in c.execute("SELECT checkpoint_id FROM machine_checkpoint_burn_receipts_v1")}
assert burned=={a[2],a[4],t[1],t[0]}
for cid in [a[0],a[1],a[3]]:
    annotation=get_annotation(cid)
    assert annotation["revision"]==1 and annotation["note"]=="NOTE "+annotation["original_label"]
print("TIMEW_RETENTION_NAVIGATION_DB_PASS exact protected refusal, no adjacent repeat, recovered annotations intact")
PYRETENTIONCHECK
    echo TIMEW_RETENTION_NAVIGATION_NO_EXTERNAL_LAUNCH_PASS
    exit 0
fi
# Explicit positive control proves our real launcher tripwire is armed. All other
# opens would yield an extra line or an unexpected launch entry and fail.
printf '%s\n' 'restore-helper' 'gtk-launch firefox' > "$work/expected.trace"
cmp "$work/expected.trace" "$work/launch.trace"
grep -q TIMEW_PASSIVE_OPEN_PHASE_PASS "$work/native.log"
grep -q TIMEW_PASSIVE_OPEN_NATIVE_PASS "$work/native.log"
grep -q TIMEW_CAPTURE_REPEAT_NATIVE_PASS "$work/native.log"
grep -q TIMEW_STORED_REPEAT_NATIVE_PASS "$work/native.log"
printf '%s\n' capture stored > "$work/expected-repeat-failure"
cmp "$work/expected-repeat-failure" "$work/repeat-fail-receipt"
[[ $(grep -c 'TIMEW_RESTORE_REQUEST // explicit restore control' "$work/native.log") == 1 ]]
[[ $(grep -c 'TIMEW_RESTORE_FINISHED // exit' "$work/native.log") == 1 ]]
# Both labels and exact v2 window counts must survive a fresh process read.
/usr/bin/python3 -B -I - "$PWD" "$work/saved.json" <<'PYSINGLE'
import json,sys
from pathlib import Path
sys.path.insert(0,str(Path(sys.argv[1])/"services/time"))
import MachineCheckpointStore as store
from MachineGeometryStoreV2 import load_geometry
from MachineCheckpointAnnotations import get_annotation
seed=json.load(open(sys.argv[2]))["checkpoint"]["id"]
rows=store.listing()["checkpoints"]
assert len(rows)==3 and rows[2]["id"]==seed,rows
assert rows[0]["label"]=="DESKTOP CHECKPOINT" and rows[0]["counts"]["windows"]==1,rows
assert rows[1]["label"]=="n" and rows[1]["counts"]["windows"]==2,rows
for row in rows[:2]:
    cid=row["id"]
    assert store.load(cid)["document"]["label"]==row["label"]
    assert len(load_geometry(cid)["geometry"]["windows"])==row["counts"]["windows"]
    assert get_annotation(cid)["display_name"]==row["label"]
print("TIMEW_SINGLE_NAMED_FULL_AND_DEFAULT_SELECTED_DB_PASS")
PYSINGLE
echo TIMEW_PASSIVE_EXTERNAL_LAUNCH_WITNESS_PASS
