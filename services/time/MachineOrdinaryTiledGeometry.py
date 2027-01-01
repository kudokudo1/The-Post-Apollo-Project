"""Ordinary explicit local Restore, only a complete two-leaf tiled split.

No arbitrary tree rebuilding, replacement identities, third tile, tabbed/
stacked layout, command replay, global compositor setting, or C3e/C5 executor.
"""
from __future__ import annotations
import subprocess
import time

from MachineCheckpointStore import load as load_checkpoint
from MachineOrdinaryGeometry import (_snapshot, _display_geometry, _only, session_tag,
                                     read_saved, GeometryRefused, ObservationChanging)
from MachineMoveJournal import MoveJournal, suggested_path, TILED_OPERATION
from MachineMoveApproval import MoveApprovalGate
from MachineWindowMovePilot import _command_success


def _two(ws):
    # Two actual direct leaves, or the same single non-window wrapper holding
    # exactly two direct leaves. Never flatten a nested/mixed tree.
    children=ws["children"]
    path=(ws["layout"],)
    if len(children)==1 and children[0]["window_key"] is None and not children[0]["floating_children"]:
        path+= (children[0]["layout"],)
        children=children[0]["children"]
    if path[-1] not in ("splith","splitv") or len(children)!=2 or any(
            c["window_key"] is None or c["children"] or c["floating_children"] for c in children):
        raise GeometryRefused("NOT A SIMPLE TWO-LEAF SPLIT")
    return path,[c["window_key"] for c in children]


def _workspace(document,name):
    matches=[w for w in document["workspaces"] if w["name"]==name]
    if len(matches)!=1:raise GeometryRefused("WORKSPACE NOT UNIQUE")
    return matches[0]


def _signature(rows,excluded):
    return {cid:(w["app_id"],w["workspace"],w["output"],w["floating"],w["fullscreen_mode"],w["rect"])
            for cid,w in rows.items() if cid not in excluded}


def _plan(checkpoint_id, document, saved, workspace, *,read_runner,probe):
    session=probe()
    live,rows=_snapshot(read_runner)
    if probe()!=session:raise GeometryRefused("SWAY SESSION CHANGED")
    saved_ws=_workspace(saved,workspace);live_ws=_workspace(live,workspace)
    path,saved_keys=_two(saved_ws);current_path,live_keys=_two(live_ws)
    if path!=current_path or saved_ws["output"]!=live_ws["output"]:
        raise GeometryRefused("TILED SPLIT TOPOLOGY OR OUTPUT CHANGED")
    saved_by_key={w["window_key"]:w for w in saved["windows"]}
    live_by_key={w["window_key"]:(cid,w) for cid,w in rows.items()}
    targets=[saved_by_key[key] for key in saved_keys]
    if any(w["floating"] or w["fullscreen_mode"] for w in targets) or len({w["app_id"] for w in targets})!=2:
        raise GeometryRefused("SAVED TILE IDENTITY NOT UNIQUE")
    # Require exact whole workspace membership, including optional floaters.
    saved_members=[(w["app_id"],w["floating"]) for w in saved["windows"] if w["workspace"]==workspace]
    current_members=[(w["app_id"],w["floating"]) for w in live["windows"] if w["workspace"]==workspace]
    if sorted(saved_members)!=sorted(current_members) or len(set(saved_members))!=len(saved_members):
        raise GeometryRefused("OTHER WORKSPACE MEMBERS PRESENT OR MISSING")
    # Uniqueness is global, not only within that workspace.
    if any(len([w for w in document["windows"] if w["app_id"]==a])!=1 for a,_ in saved_members):
        raise GeometryRefused("SAVED APP IDENTITY AMBIGUOUS")
    for app,_ in saved_members:_only(rows,app)
    current_pairs=[live_by_key[key] for key in live_keys]
    if any(w["floating"] or w["fullscreen_mode"] for _,w in current_pairs):
        raise GeometryRefused("CURRENT TILE NOT ORDINARY")
    current_by_app={w["app_id"]:(cid,w) for cid,w in current_pairs}
    if set(current_by_app)!={w["app_id"] for w in targets}:
        raise GeometryRefused("CURRENT TILE IDENTITIES CHANGED")
    connector=saved_ws["output"]
    old_out=next((o for o in saved["outputs"] if o["connector"]==connector),None)
    new_out=next((o for o in live["outputs"] if o["connector"]==connector),None)
    if old_out is None or new_out is None:raise GeometryRefused("TILED OUTPUT UNAVAILABLE")
    # Exact workspace usable area (not whole output only) and scale/rotation.
    if _display_geometry(old_out,new_out,saved_ws["rect"])!=live_ws["rect"]:
        raise GeometryRefused("TILED WORKSPACE USABLE RECT CHANGED")
    placements=[]
    for target in targets:
        cid,w=current_by_app[target["app_id"]]
        placements.append({"con_id":cid,"app_id":target["app_id"],"window_key":target["window_key"],
                           "before_rect":w["rect"],"target_rect":_display_geometry(old_out,new_out,target["rect"])})
    before={"operation":TILED_OPERATION,"checkpoint_id":checkpoint_id,"session_tag":session,
            "app_id":placements[0]["app_id"],"con_id":placements[0]["con_id"],
            "workspace":workspace,"target_workspace":workspace,"target_output":connector,
            "layout":path[-1],"placements":placements}
    order=[w["app_id"] for _,w in current_pairs]
    locked=_signature(rows,{row["con_id"] for row in placements})
    return before,order,path,live_ws["rect"],new_out,locked


def restore_two_tiles(checkpoint_id,document,saved,workspace,*,read_runner=subprocess.run,
                      command_runner=subprocess.run,journal=None,probe=session_tag,sleep=time.sleep):
    journal=journal if journal is not None else MoveJournal(suggested_path())
    def stored_unchanged():
        current=load_checkpoint(checkpoint_id)
        if current.get("status")!="loaded" or current.get("document")!=document or read_saved(checkpoint_id,document)!=saved:
            raise GeometryRefused("SAVED CHECKPOINT CHANGED")
    try:
        stored_unchanged()
        plan=_plan(checkpoint_id,document,saved,workspace,read_runner=read_runner,probe=probe)
        before,order,path,work_rect,out,locked=plan
        pair=before["placements"];desired_order=[p["app_id"] for p in pair]
        target={p["app_id"]:p["target_rect"] for p in pair}
        rects={p["app_id"]:p["before_rect"] for p in pair}
        if order==desired_order and rects==target:
            return {"status":"already","apps":desired_order,"reason":"SAVED TWO-TILE RECTANGLES VERIFIED"}
        gate=MoveApprovalGate()
        review=gate.review_local_geometry(checkpoint_id,document,before)
        grant=gate.approve_local_geometry(checkpoint_id,document,before,review_id=review["review_id"],confirmation_text=review["confirmation_text"])
        if _plan(checkpoint_id,document,saved,workspace,read_runner=read_runner,probe=probe)!=plan:
            raise GeometryRefused("TILED WORKSPACE CHANGED BEFORE RESTORE")
        stored_unchanged()
        gate.consume_local_geometry(checkpoint_id,document,before,approval_token=grant["approval_token"])
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        return {"status":"unavailable","reason":str(exc) if isinstance(exc,GeometryRefused) else "TILED GEOMETRY UNAVAILABLE"}
    op=journal.begin(before);journal.mark_dispatching(op)
    dispatched=0;stage="preflight"
    wanted={p["app_id"]:p["con_id"] for p in pair}
    def observe():
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        frame,rows=_snapshot(read_runner)
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        ws=_workspace(frame,workspace);current_path,keys=_two(ws)
        current_out=next((o for o in frame["outputs"] if o["connector"]==before["target_output"]),None)
        if current_path!=path or ws["rect"]!=work_rect or ws["output"]!=before["target_output"] or current_out!=out:
            raise GeometryRefused("TILED WORKSPACE OR MONITOR CHANGED")
        by_key={w["window_key"]:(cid,w) for cid,w in rows.items()}
        pairs=[by_key[k] for k in keys]
        identities={w["app_id"]:cid for cid,w in pairs}
        if (identities!=wanted or any(w["floating"] or w["fullscreen_mode"] for _,w in pairs)
                or _signature(rows,set(wanted.values()))!=locked):
            raise GeometryRefused("TILED PAIR OR OTHER WINDOW CHANGED")
        for app,cid in wanted.items():_only(rows,app,cid)
        return [w["app_id"] for _,w in pairs],{w["app_id"]:w["rect"] for _,w in pairs}
    def dispatch(command,step,predicate):
        nonlocal dispatched,stage
        stage=step
        if observe()!=(order,rects):raise GeometryRefused("TILED RECTANGLE CHANGED BEFORE COMMAND")
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        dispatched+=1
        reply=command_runner(["swaymsg","-r","-t","command",command],check=False,capture_output=True,timeout=3,shell=False)
        if not _command_success(reply):raise GeometryRefused("COMPOSITOR COMMAND NOT VERIFIED")
        for delay in (0,.06,.12,.22,.40,.60):
            if delay:sleep(delay)
            try:observed=observe()
            except ObservationChanging:continue
            if predicate(*observed):return observed
        raise GeometryRefused("TILED RECTANGLE NOT VERIFIED")
    try:
        if order!=desired_order:
            order,rects=dispatch(f"[con_id={pair[0]['con_id']}] swap container with con_id {pair[1]['con_id']}",
                                 "swap",lambda o,r:o==desired_order)
        if rects!=target:
            axis="width" if before["layout"]=="splith" else "height"
            size=pair[0]["target_rect"][axis]
            order,rects=dispatch(f"[con_id={pair[0]['con_id']}] resize set {axis} {size} px",
                                 "resize",lambda o,r:o==desired_order and r==target)
        stage="final-readback"
        if observe()!=(desired_order,target):raise GeometryRefused("FINAL TWO-TILE RECTANGLES NOT VERIFIED")
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        journal.finish(op,"uncertain_requires_manual_review" if dispatched else "refused_no_confirmed_move",None)
        return {"status":"uncertain" if dispatched else "unavailable","apps":desired_order,
                "reason":"TILED GEOMETRY UNCERTAIN; NO AUTOMATIC RETRY // "+stage.upper()+" // "+
                (str(exc) if isinstance(exc,GeometryRefused) else "COMPOSITOR OBSERVATION UNAVAILABLE")}
    journal.finish(op,"verified_moved",workspace)
    return {"status":"verified","apps":desired_order,"reason":"SAVED TWO-TILE SIZE AND POSITION VERIFIED"}
