"""Ordinary explicit local Restore: one unique floating-window placement.

This is NOT V2 protected execution, a historical identity grant, a shell
command API, a browser restore, or an arbitrary compositor capability.
The normal Restore button loads the paired local capture and authorizes
only this one fixed current-window operation with the ordinary move gate.
"""
from __future__ import annotations

import hashlib
import os
import re
from pathlib import Path
import stat
import subprocess
import time
import uuid

from MachineCaptureSaveV2 import _frame, _window_keys
from MachineGeometryV2 import project_geometry
from MachineGeometryStoreV2 import load_geometry, validate_pair
from MachineCheckpointStore import load as load_checkpoint
from MachineMoveApproval import MoveApprovalGate
from MachineMoveJournal import GEOMETRY_OPERATION, MoveJournal, suggested_path
from MachineWindowMovePilot import _command_success
from MachineWindowResolver import _id, NUMBERED_WORKSPACE
from MachineSameSessionWindowIdentity import (
    session_fingerprint,tree_tokens,load_receipt,match,bound_command,IdentityError)


import MachineDurableWindowIdentity as durable

class GeometryRefused(ValueError):
    pass


class ObservationChanging(GeometryRefused):
    """A read-only compositor observation is between configure commits."""



def session_tag():
    # Exact currently inherited same-user socket, never a guessed socket or
    # another session. The inode is checked again around every dispatch.
    value = os.environ.get("SWAYSOCK", "")
    path = Path(value)
    if not value or not path.is_absolute() or path.is_symlink():
        raise GeometryRefused("CURRENT SWAY SESSION UNAVAILABLE")
    info = path.stat()
    if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.geteuid():
        raise GeometryRefused("CURRENT SWAY SESSION UNAVAILABLE")
    return hashlib.sha256(f"{path}\0{info.st_dev}\0{info.st_ino}\0{info.st_uid}".encode()).hexdigest()


def _snapshot(read_runner, *, identity_session=None, durable_receipt=None):
    try:
        first = _frame(read_runner)
        keys = _window_keys(first[2], first[1], key_factory=lambda: str(uuid.uuid4()))
        one = project_geometry(*first, window_keys=keys)
        second=_frame(read_runner)
        again = project_geometry(*second, window_keys=keys)
        tokens=None;local_lifetimes=None
        if identity_session is not None:
            tokens=tree_tokens(first[2],keys,identity_session)
            if tokens!=tree_tokens(second[2],keys,identity_session):
                raise ObservationChanging("WINDOW LIFETIME CHANGED DURING OBSERVATION")
            if durable_receipt is not None:
                d1=durable.tree_tokens(first[2],keys);d2=durable.tree_tokens(second[2],keys)
                if d1!=d2 or not set(d1)<=set(tokens):
                    raise ObservationChanging("DURABLE WINDOW LIFETIME UNAVAILABLE")
                local_lifetimes=tokens
                tokens=d1
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        raise ObservationChanging("COMPOSITOR OBSERVATION NOT STABLE") from exc
    if one != again:
        raise ObservationChanging("DESKTOP CHANGED DURING GEOMETRY OBSERVATION")
    by_key = {row["window_key"]: row for row in one["windows"]}
    rows = {cid:by_key[key] for cid,key in keys.items()}
    if any(not _id(cid) for cid in rows):
        raise GeometryRefused("INVALID LIVE CONTAINER")
    if durable_receipt is not None:
        durable.require_group(durable_receipt,rows,tokens)
        for cid in tokens:rows[cid]["_current_native_lifetime"]=local_lifetimes[cid]
    return (one,rows,tokens) if identity_session is not None else (one,rows)


def _only(rows, app, con_id=None):
    matches = [(cid, row) for cid,row in rows.items() if row["app_id"] == app]
    if len(matches) != 1 or (con_id is not None and matches[0][0] != con_id):
        raise GeometryRefused("CURRENT WINDOW IDENTITY NOT UNIQUE")
    return matches[0]


def _display_geometry(saved_out, current_out, box):
    if saved_out["scale"] != current_out["scale"] or saved_out["transform"] != current_out["transform"]:
        raise GeometryRefused("MONITOR SCALE OR TRANSFORM CHANGED")
    old = saved_out["rect"]
    now = current_out["rect"]
    target = {"x":now["x"]+box["x"]-old["x"],"y":now["y"]+box["y"]-old["y"],
              "width":box["width"],"height":box["height"]}
    def inside(r, bounds):
        return (r["width"] >= 100 and r["height"] >= 80
            and r["x"] >= bounds["x"] and r["y"] >= bounds["y"]
            and r["x"]+r["width"] <= bounds["x"]+bounds["width"]
            and r["y"]+r["height"] <= bounds["y"]+bounds["height"])
    if not inside(box,old) or not inside(target,now):
        raise GeometryRefused("SAVED RECTANGLE DOES NOT FIT CURRENT MONITOR")
    return target


def read_saved(checkpoint_id, document, *, reader=load_geometry):
    record = reader(checkpoint_id)
    if (record.get("status") != "loaded" or record.get("checkpoint_id") != checkpoint_id
            or record.get("geometry_available") is not True or record.get("read_only") is not True):
        return None
    _, geo = validate_pair(document, record["geometry"])
    return geo


def _same_target(receipt, key, app):
    matches=[r for r in receipt["rows"] if r["window_key"]==key and r["app_id"]==app]
    if len(matches)!=1:raise GeometryRefused("SAVED WINDOW HAS NO SAME-SESSION RECEIPT")
    return matches[0]


def _placement_plan(checkpoint_id,saved,app,target,con_id,live,current,rows,session,*,allow_cold_float):
    if not target["floating"] or target["fullscreen_mode"] or live["fullscreen_mode"]:
        raise GeometryRefused("ONLY NONFULLSCREEN FLOATING WINDOWS HAVE EXACT RECTANGLES")
    if not live["floating"] and not allow_cold_float:
        raise GeometryRefused("EXISTING TILED WINDOW REQUIRES MANUAL REVIEW")
    destination = target["workspace"]
    outputs = {o["connector"]:o for o in current["outputs"]}
    saved_out = next(o for o in saved["outputs"] if o["connector"]==target["output"])
    current_out = outputs.get(target["output"])
    if current_out is None:
        raise GeometryRefused("SAVED MONITOR NOT CONNECTED")
    workspace_out = {w["name"]:w["output"] for w in current["workspaces"]}
    if destination in workspace_out and workspace_out[destination]!=target["output"]:
        raise GeometryRefused("SAVED WORKSPACE ON DIFFERENT MONITOR")
    if live["workspace"] != destination:
        if not NUMBERED_WORKSPACE.fullmatch(destination):
            raise GeometryRefused("ONLY NUMBERED WORKSPACE MOVES SUPPORTED")
        if destination not in workspace_out and live["output"]!=target["output"]:
            raise GeometryRefused("CREATE WORKSPACE ON SAVED MONITOR FIRST")
    if live["output"]!=target["output"] and not re.fullmatch(r"[A-Za-z0-9_.:-]{1,64}",target["output"]):
        raise GeometryRefused("MONITOR NAME REQUIRES MANUAL REVIEW")
    box = _display_geometry(saved_out,current_out,target["rect"])
    before = {"operation":GEOMETRY_OPERATION,"checkpoint_id":checkpoint_id,
              "window_key":target["window_key"],"session_tag":session,
              "app_id":app,"con_id":con_id,"workspace":live["workspace"],
              "target_workspace":destination,"source_output":live["output"],
              "target_output":target["output"],"before_floating":live["floating"],
              "before_rect":live["rect"],"target_rect":box}
    # Refuse any other matching app instance and concurrent window identity/
    # location changes. Tiling neighbours may be reflowed by the compositor
    # during a newly launched window's explicit floating conversion.
    others = {cid:(w["app_id"],w["workspace"],w["output"],w["floating"],w["fullscreen_mode"],
                   w["rect"] if w["floating"] else None) for cid,w in rows.items() if cid!=con_id}
    return before,current_out,others


def _plan(checkpoint_id, document, saved, app, *, allow_cold_float, read_runner, probe,
          receipt=None, same_session_key=None):
    session=probe()
    if same_session_key is None:
        current,rows=_snapshot(read_runner)
        matching=[r for r in saved["windows"] if r["app_id"]==app]
        if len(matching)!=1 or len([w for w in document["windows"] if w["app_id"]==app])!=1:
            raise GeometryRefused("SAVED WINDOW IDENTITY NOT UNIQUE")
        target=matching[0]
        con_id,live=_only(rows,app)
    else:
        if receipt is None or (receipt["kind"]!=durable.KIND and receipt["session"]!=session) or allow_cold_float:
            raise GeometryRefused("SAVED COMPOSITOR SESSION NO LONGER PRESENT")
        current,rows,tokens=_snapshot(read_runner,identity_session=session,durable_receipt=receipt if receipt["kind"]==durable.KIND else None)
        target=next((w for w in saved["windows"] if w["window_key"]==same_session_key and w["app_id"]==app),None)
        if target is None:raise GeometryRefused("SAVED WINDOW KEY UNAVAILABLE")
        con_id,live=match(_same_target(receipt,same_session_key,app),rows,tokens)
    if probe()!=session:raise GeometryRefused("SWAY SESSION CHANGED")
    return (*_placement_plan(checkpoint_id,saved,app,target,con_id,live,current,rows,session,
                           allow_cold_float=allow_cold_float),live.get("_current_native_lifetime"))


def same_session_group(checkpoint_id, document, saved, app, *, read_runner=subprocess.run,
                       identity_probe=session_fingerprint):
    """Preflight every duplicate member before issuing ANY command. Extra
    same-app instances cannot substitute for missing tokens and are untouched.
    """
    if saved is None:raise GeometryRefused("MULTIPLE WINDOWS NEED DISTINCT IDENTITIES")
    session=identity_probe()
    # A durable receipt, when present for this exact owner, is stronger and
    # complete-group admission applies even within the original session.
    receipt=durable.load_receipt(checkpoint_id,saved) if app==durable.APP else None
    if receipt is None:receipt=load_receipt(checkpoint_id,saved)
    if receipt is None:raise GeometryRefused("MULTIPLE WINDOWS NEED SAME-SESSION RECEIPTS; SAVE AGAIN")
    if receipt["kind"]!=durable.KIND and session!=receipt["session"]:raise GeometryRefused("SAVED COMPOSITOR SESSION NO LONGER PRESENT")
    targets=[w for w in saved["windows"] if w["app_id"]==app]
    if not 2<=len(targets)<=40 or len(targets)!=sum(w["app_id"]==app for w in document["windows"]):
        raise GeometryRefused("DUPLICATE WINDOW GROUP UNAVAILABLE")
    current,rows,tokens=_snapshot(read_runner,identity_session=session,durable_receipt=receipt if receipt["kind"]==durable.KIND else None)
    if identity_probe()!=session:raise GeometryRefused("SWAY SESSION CHANGED")
    for target in targets:
        entry=_same_target(receipt,target["window_key"],app)
        cid,live=match(entry,rows,tokens)
        _placement_plan(checkpoint_id,saved,app,target,cid,live,current,rows,session,
                        allow_cold_float=False)
    return {"keys":[w["window_key"] for w in targets],"receipt":receipt}


def restore_floating(checkpoint_id, document, saved, app, *, allow_cold_float=False,
                     read_runner=subprocess.run, command_runner=subprocess.run,
                     journal=None, probe=session_tag, sleep=time.sleep,
                     same_session_key=None, identity_probe=session_fingerprint, expected_same_session_receipt=None):
    """One user-click scope. Recheck current ownership, dispatch once, verify.

    Geometry uses actual Sway logical outer container coordinates. The saved
    screen-local offset is translated if the same monitor was repositioned.
    No fit scaling, clamped success, guessed duplicate identities or replay.
    """
    if saved is None:
        return {"status":"unavailable","reason":"NO SAVED GEOMETRY"}
    journal = journal if journal is not None else MoveJournal(suggested_path())
    receipt=None
    if same_session_key is not None:
        # Exact persisted sidecar, not caller-provided token or guessed app.
        probe=identity_probe
        try:
            receipt=(durable.load_receipt(checkpoint_id,saved) if expected_same_session_receipt is not None and expected_same_session_receipt["kind"]==durable.KIND else load_receipt(checkpoint_id,saved))
            if receipt is None or (expected_same_session_receipt is not None and receipt!=expected_same_session_receipt):raise GeometryRefused("SAME-SESSION RECEIPT UNAVAILABLE")
            _same_target(receipt,same_session_key,app)
        except (ValueError,KeyError,TypeError,OSError):
            return {"status":"unavailable","reason":"SAME-SESSION WINDOW RECEIPT UNAVAILABLE"}
    def stored_unchanged():
        current = load_checkpoint(checkpoint_id)
        if (current.get("status")!="loaded" or current.get("checkpoint",{}).get("id")!=checkpoint_id
                or current.get("document")!=document or read_saved(checkpoint_id,document)!=saved):
            raise GeometryRefused("SAVED CHECKPOINT CHANGED")
        if same_session_key is not None and (durable.load_receipt(checkpoint_id,saved) if receipt["kind"]==durable.KIND else load_receipt(checkpoint_id,saved))!=receipt:
            raise GeometryRefused("SAVED SAME-SESSION RECEIPT CHANGED")
    try:
        stored_unchanged()
        before,out,others,current_lifetime = _plan(checkpoint_id,document,saved,app,allow_cold_float=allow_cold_float,
                                  read_runner=read_runner,probe=probe,receipt=receipt,same_session_key=same_session_key)
        if (before["before_floating"] and before["workspace"]==before["target_workspace"]
                and before["source_output"]==before["target_output"] and before["before_rect"]==before["target_rect"]):
            return {"status":"already","reason":(("DURABLE WINDOW // " if receipt["kind"]==durable.KIND else "SAME-SESSION WINDOW // ") if same_session_key is not None else "")+"SAVED FLOATING RECTANGLE VERIFIED"}
        gate=MoveApprovalGate()
        review=gate.review_local_geometry(checkpoint_id,document,before)
        grant=gate.approve_local_geometry(checkpoint_id,document,before,
                    review_id=review["review_id"],confirmation_text=review["confirmation_text"])
        again=_plan(checkpoint_id,document,saved,app,allow_cold_float=allow_cold_float,
                    read_runner=read_runner,probe=probe,receipt=receipt,same_session_key=same_session_key)
        if again!=(before,out,others,current_lifetime):
            raise GeometryRefused("WINDOW OR MONITOR CHANGED BEFORE RESTORE")
        stored_unchanged()
        gate.consume_local_geometry(checkpoint_id,document,before,approval_token=grant["approval_token"])
    except (GeometryRefused,IdentityError) as exc:
        return {"status":"unavailable","reason":str(exc)}
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
        return {"status":"unavailable","reason":"SAVED GEOMETRY OR CURRENT WINDOW UNAVAILABLE"}
    # Durable reservation shares the existing normal move journal. There is
    # no parallel pending geometry transaction or bypass of an old hold.
    op=journal.begin(before)
    journal.mark_dispatching(op)
    cid=before["con_id"]
    workspace=before["workspace"]
    output=before["source_output"]
    floating=before["before_floating"]
    rect=before["before_rect"]
    target=before["target_rect"]
    prefix=f"[con_id={cid}] "
    dispatched=0
    stage="preflight"

    def observe():
        if same_session_key is not None:stored_unchanged()
        if probe()!=before["session_tag"]:
            raise GeometryRefused("SWAY SESSION CHANGED")
        if same_session_key is None:
            current,rows=_snapshot(read_runner)
            _,w=_only(rows,app,cid)
        else:
            current,rows,tokens=_snapshot(read_runner,identity_session=before["session_tag"],durable_receipt=receipt if receipt["kind"]==durable.KIND else None)
            observed,w=match(_same_target(receipt,same_session_key,app),rows,tokens)
            if observed!=cid or w.get("_current_native_lifetime")!=current_lifetime:
                raise GeometryRefused("CURRENT WINDOW LIFETIME CHANGED")
        if probe()!=before["session_tag"]:
            raise GeometryRefused("SWAY SESSION CHANGED")
        observed_others={other:(r["app_id"],r["workspace"],r["output"],r["floating"],r["fullscreen_mode"],
                          r["rect"] if r["floating"] else None) for other,r in rows.items() if other!=cid}
        outputs={o["connector"]:o for o in current["outputs"]}
        if w["fullscreen_mode"] or observed_others!=others or outputs.get(before["target_output"])!=out:
            raise GeometryRefused("OTHER WINDOW OR MONITOR STATE CHANGED")
        mapped={r["name"]:r["output"] for r in current["workspaces"]}
        if before["target_workspace"] in mapped and mapped[before["target_workspace"]]!=before["target_output"]:
            raise GeometryRefused("TARGET WORKSPACE MOVED")
        return w

    def dispatch(command, predicate, step):
        nonlocal dispatched,stage
        stage=step
        w=observe()
        if (w["workspace"]!=workspace or w["output"]!=output
                or w["floating"]!=floating or w["rect"]!=rect):
            raise GeometryRefused("SELECTED WINDOW CHANGED BEFORE COMMAND")
        if probe()!=before["session_tag"]:
            raise GeometryRefused("SWAY SESSION CHANGED")
        dispatched+=1
        if same_session_key is not None and command_runner is subprocess.run:
            # Same checked socket peer carries the fixed command: cannot be
            # dispatched to a replacement compositor in a path-reuse race.
            result=bound_command(prefix+command,before["session_tag"])
        else:
            result=command_runner(["swaymsg","-r","-t","command",prefix+command],
                                  check=False,capture_output=True,timeout=3,shell=False)
        if not _command_success(result):
            raise GeometryRefused("COMPOSITOR COMMAND NOT VERIFIED")
        # Observe only; never resend a command or approximate a rectangle.
        for delay in (0,.06,.12,.22,.40,.60):
            if delay:sleep(delay)
            try:w=observe()
            except ObservationChanging:
                # Sway's configure + client commit and workspace tree
                # publication are asynchronous. Re-read, never resend.
                continue
            except GeometryRefused:raise
            if predicate(w):return w
        raise GeometryRefused("COMPOSITOR RECTANGLE NOT VERIFIED")

    try:
        if not floating:
            w=dispatch("floating enable",lambda w:w["floating"] and w["workspace"]==workspace and w["output"]==output,"float")
            floating,rect=w["floating"],w["rect"]
        # Sway absolute floating placement may move the chosen window to
        # the currently visible workspace on the destination output. Never
        # set its final workspace BEFORE positioning; that can silently undo
        # workspace restoration. Move to the output first (if needed), then
        # resize/place, then one final exact workspace move.
        if output!=before["target_output"]:
            w=dispatch("move container to output "+before["target_output"],
                       lambda w:w["output"]==before["target_output"] and w["floating"],"output")
            workspace,output,rect=w["workspace"],w["output"],w["rect"]
        if (rect["width"],rect["height"])!=(target["width"],target["height"]):
            w=dispatch(f"resize set {target['width']} px {target['height']} px",
                       lambda w:w["workspace"]==workspace and w["output"]==output and w["floating"]
                       and (w["rect"]["width"],w["rect"]["height"])==(target["width"],target["height"]),"resize")
            rect=w["rect"]
        if rect!=target:
            w=dispatch(f"move absolute position {target['x']} px {target['y']} px",
                       lambda w:w["output"]==output and w["floating"] and w["rect"]==target,"position")
            workspace,rect=w["workspace"],w["rect"]
        if workspace!=before["target_workspace"]:
            w=dispatch("move --no-auto-back-and-forth container to workspace "+before["target_workspace"],
                       lambda w:w["workspace"]==before["target_workspace"] and w["output"]==before["target_output"]
                       and w["floating"] and w["rect"]==target,"workspace")
            workspace,output,rect=w["workspace"],w["output"],w["rect"]
        stage="final-readback"
        w=observe()
        if w["rect"]!=target or w["workspace"]!=before["target_workspace"] or w["output"]!=before["target_output"] or not w["floating"]:
            raise GeometryRefused("FINAL RECTANGLE NOT VERIFIED")
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        # Even a refusal with an ambiguous native command outcome must not be
        # retried. An interrupted reservation stays visible until manual review.
        status="uncertain_requires_manual_review" if dispatched else "refused_no_confirmed_move"
        journal.finish(op,status,None)
        detail=str(exc) if isinstance(exc,(GeometryRefused,IdentityError)) else "COMPOSITOR OBSERVATION UNAVAILABLE"
        return {"status":"uncertain" if dispatched else "unavailable",
                "reason":("GEOMETRY UNCERTAIN; NO AUTOMATIC RETRY" if dispatched else "GEOMETRY CHANGED BEFORE DISPATCH")
                         + " // "+stage.upper()+" // "+detail}
    journal.finish(op,"verified_moved",workspace)
    return {"status":"verified","reason":(("DURABLE WINDOW // " if receipt["kind"]==durable.KIND else "SAME-SESSION WINDOW // ") if same_session_key is not None else "")+"SAVED FLOATING SIZE AND MONITOR-RELATIVE POSITION VERIFIED"}
