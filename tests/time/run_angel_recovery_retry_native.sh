#!/bin/bash
# Real native owner/UI in three independent fictional and isolated stores.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
for mode in recoverable already-saved conflict write-failure disk-missing; do
    run=$(mktemp -d /var/tmp/angel-recovery-retry.XXXXXXXX)
    trap 'rm -rf "$run"' EXIT
    cp "$root/tests/fixtures/AngelRecoveryRetryNative.qml" "$run/shell.qml"
    for path in widgets components scripts assets services modules; do ln -s "$root/$path" "$run/$path"; done
    mkdir -m700 "$run/runtime"
    env -i PATH=/usr/bin:/bin LANG=C.UTF-8 bwrap --unshare-net --unshare-pid --die-with-parent --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --symlink usr/sbin /sbin --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$root" "$root" --bind "$run" "$run" bash -c '
    set -euo pipefail
    run=$1
    export HOME="$run" XDG_RUNTIME_DIR="$run/runtime" XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache"
    export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=/tmp/no-sysbus PIPEWIRE_RUNTIME_DIR=/tmp PIPEWIRE_REMOTE=no-pipewire
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software PA_ANGEL_RECOVERY_TEST="$2"
    timeout 15s qs --no-color -p "$run/shell.qml" >"$run/result.log" 2>&1 || { tail -60 "$run/result.log"; exit 1; }
    rg "ANGEL_RETRY_NATIVE_PASS" "$run/result.log"
    python3 - "$run/data" "$2" <<PY
import json,pathlib,sys
data=pathlib.Path(sys.argv[1]);mode=sys.argv[2]
files=list(data.rglob("fixture-original-journal.json"));assert len(files)==1
p=files[0].parent;journal=p/"angel-observations-v1.json";draft=p/"angel-note-draft-v1.json"
original_journal=(p/"fixture-original-journal.json").read_bytes();original_draft=(p/"fixture-original-draft.json").read_bytes()
if mode=="disk-missing":
    assert not journal.exists() and (p/"fixture-blocked-original-journal.json").read_bytes()==original_journal and draft.read_bytes()==original_draft
    journal=p/"fixture-blocked-original-journal.json"
elif mode=="write-failure":
    assert journal.is_dir() and (p/"fixture-blocked-original-journal.json").read_bytes()==original_journal and draft.read_bytes()==original_draft
    journal=p/"fixture-blocked-original-journal.json"
doc=json.loads(journal.read_text());assert len(doc["observations"])==1 and doc["observations"][0]["id"]=="a1"
if mode=="recoverable":
    assert doc["observations"][0]["note"]=="Fixture recovered note" and json.loads(draft.read_text())["draft"] is None
elif mode=="already-saved":
    assert journal.read_bytes()==original_journal and json.loads(draft.read_text())["draft"] is None
else:
    assert journal.read_bytes()==original_journal and draft.read_bytes()==original_draft
print("ANGEL_RETRY_DURABLE_PRIVATE_PASS",mode)
PY
    ' native "$run" "$mode"
    rm -rf "$run"
done
