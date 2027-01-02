#!/usr/bin/env python3
"""Explicit Save + cold receipt match using synthetic Sway responses, actual store."""
import copy, json, os, tempfile
from test_machine_same_session_windows import Fake, leaf, FIELD, load_geometry
from MachineDurableWindowIdentity import APP, FIELD as DURABLE, load_receipt, IdentityError
from MachineCaptureSaveV2 import capture_and_save, CaptureError
from MachineGeometryStoreV2 import save_pair

def browser():
    f=Fake()
    for i,w in enumerate(f.windows):
        w.update(app_id=APP,shell="xdg_shell",**{DURABLE:hex(i+10)[2:]*32})
    return f

with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d
    f=browser();cid=f.save();target={w[DURABLE]:copy.deepcopy(w["rect"]) for w in f.windows}
    receipt=load_receipt(cid,load_geometry(cid)["geometry"])
    assert len(receipt["rows"])==2 and all(raw not in json.dumps(receipt) for raw in target)
    f.session="b"*64;f.disrupt();f.windows.reverse()
    for i,w in enumerate(f.windows):w.update(id=81+i,**{FIELD:400+i})
    assert f.restore(cid)["geometry_counts"]["verified"]==2
    assert {w[DURABLE]:w["rect"] for w in f.windows}==target
    f.commands.clear();f.disrupt();extra=leaf(99,999,200);extra.update(app_id=APP,shell="xdg_shell",**{DURABLE:"c"*32})
    f.windows.append(extra)
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
    f.windows.pop();f.windows[0][DURABLE]="d"*32
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
    f.windows[0][DURABLE]=f.windows[1][DURABLE]
    assert f.restore(cid)["geometry_counts"]["unavailable"]==2 and not f.commands
    try:f.save()
    except CaptureError:pass
    else:raise AssertionError("duplicate token accepted")
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d
    f=browser()
    def failing_store(a,b,**kw):
        def hook(stage):
            if stage=="after_durable_insert":raise RuntimeError("injected rollback")
        return save_pair(a,b,stage_hook=hook,**kw)
    try:capture_and_save(read_runner=f.read,identity_probe=f.probe,store_adapter=failing_store)
    except RuntimeError:pass
    else:raise AssertionError("rollback not exercised")
    from MachineCheckpointStore import connect
    conn=connect(writable=False)
    assert conn.execute("SELECT count(*) FROM checkpoints").fetchone()[0]==0
    conn.close()
print("TIMEW_DURABLE_WINDOWS_PASS exact cold group, changed con IDs, extra/missing/duplicate refused, atomic rollback")

with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"]=d
    import MachineCheckpointStore as store
    from MachineSameSessionWindowIdentity import load_receipt as load_same
    f=browser();first=f.save();second=f.save()
    first_geometry=load_geometry(first)["geometry"];second_geometry=load_geometry(second)["geometry"]
    receipt=load_receipt(second,second_geometry);same=load_same(second,second_geometry)
    provider_before=copy.deepcopy(f.windows)
    assert store.retention("burn",first,False)["status"]=="burned"
    assert f.windows==provider_before and load_receipt(first,first_geometry) is None and load_same(first,first_geometry) is None
    assert load_geometry(second)["geometry"]==second_geometry and load_receipt(second,second_geometry)==receipt and load_same(second,second_geometry)==same
    # Burn receipt contains the original ID and time alone, no recoverable data.
    with store.connect(writable=False) as conn:
        rows=conn.execute("SELECT * FROM machine_checkpoint_burn_receipts_v1").fetchall()
        assert len(rows)==1 and set(rows[0].keys())=={"checkpoint_id","burned_at_utc"} and rows[0]["checkpoint_id"]==first
    f.disrupt();assert f.restore(second)["geometry_counts"]["verified"]==2
    from MachineSaveBridgeV2 import attach_mark_guarded
    requested={"review":None,"selection":None}
    result={"status":"saved","checkpoint":{"id":first},"verification":{"status":"readback_verified"}}
    calls=[]
    def kitty(request,result):calls.append(result["checkpoint"]["id"]);return result
    assert attach_mark_guarded(requested,result,adapter=kitty)["status"]=="saved_unverified" and calls==[]
    result["checkpoint"]["id"]=second
    with store.checkpoint_lifecycle_lock():
        assert attach_mark_guarded(requested,result,adapter=kitty)["status"]=="saved_unverified" and calls==[]
    assert attach_mark_guarded(requested,result,adapter=kitty)["status"]=="saved" and calls==[second]
print("TIMEW DURABLE BURN PASS selected mark-local projections removed; provider windows and independent Mark exact restore retained")
