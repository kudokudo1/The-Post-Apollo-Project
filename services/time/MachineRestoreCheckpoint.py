#!/usr/bin/env python3
"""MACHINE: one user-clicked checkpoint restore, with internal safety checks.

The QML sends only an existing checkpoint UUID. This process loads the saved
document itself and tries each uniquely identifiable window. A missing app may
be started once via an installed desktop entry, never a saved command or shell.
Ambiguous windows, unavailable displays and uncertain moves remain visible as
skipped results. No background execution, automatic retry or forced closes.
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from MachineCheckpointStore import load as load_checkpoint, checkpoint_lifecycle_lock
from MachineWindowResolver import capture_and_resolve
from MachineMoveApproval import MoveApprovalGate
from MachineMoveReviewRead import _candidate_request
from MachineMoveApply import apply_one
from MachineMoveJournal import MoveJournal, suggested_path
from MachineOrdinaryGeometry import restore_floating, read_saved, same_session_group, GeometryRefused
from MachineSameSessionWindowIdentity import session_fingerprint, IdentityError
from MachineOrdinaryTiledGeometry import restore_two_tiles
from MachineOrdinarySplitGeometry import restore_split_tree
from MachineKittyCheckpointBridge import select_checkpoint

MAX_APPS = 40
MAX_LAUNCHES = 12
MAX_SAME_SESSION_WINDOWS = 40
DESKTOP_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,127}\Z")
DENIED_DESKTOP_IDS = frozenset(("quickshell", "sway", "swayfx", "swaypx"))
RESULT_KIND = "machine-one-click-restore-result"


class RestoreError(ValueError):
    pass


def _move(checkpoint_id, document, candidate, *, read_runner, command_runner,
          apply_adapter=apply_one):
    """The RESTORE click is consent. Reuse M1q fresh preflight and journal.

    The exact M1q phrase is computed internally from a fresh, bound review.
    It is not presented as an authentication challenge to the operator.
    """
    request = _candidate_request({
        "checkpoint_id": checkpoint_id, "document": document,
        "candidate": candidate,
    })
    review = MoveApprovalGate().review(document, request,
                                      checkpoint_id=checkpoint_id,
                                      read_runner=read_runner)
    return apply_adapter({
        "checkpoint_id": checkpoint_id,
        "document": document,
        "candidate": candidate,
        "confirmation_text": review["confirmation_text"],
    }, read_runner=read_runner, command_runner=command_runner)


def _start_app(app_id, *, runner):
    # gtk-launch selects an installed .desktop ID; checkpoint contents are
    # NEVER used as a command line, file path, shell fragment or arguments.
    if (not isinstance(app_id, str) or not DESKTOP_ID.fullmatch(app_id)
            or app_id.lower() in DENIED_DESKTOP_IDS):
        return False
    try:
        result = runner(["gtk-launch", app_id],
                        # A launched desktop child can inherit stdout/stderr. Giving
                        # it capture pipes makes communicate() wait for the child
                        # to close the pipes, long after gtk-launch has returned.
                        check=False, stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL, timeout=6, shell=False)
        return result.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def restore_checkpoint(checkpoint_id, *, load_adapter=load_checkpoint,
                       resolve_adapter=capture_and_resolve,
                       move_adapter=_move, launch_adapter=_start_app,
                       read_runner=subprocess.run,
                       command_runner=subprocess.run,
                       launch_runner=subprocess.run,
                       journal_factory=MoveJournal,
                       geometry_reader=read_saved,
                       geometry_adapter=restore_floating,
                       tiled_adapter=restore_two_tiles,
                       split_adapter=restore_split_tree,
                       same_session_group_adapter=same_session_group,
                       identity_probe=session_fingerprint,
                       kitty_select_adapter=None,
                       sleep=time.sleep):
    saved = load_adapter(checkpoint_id)
    if (not isinstance(saved, dict) or saved.get("status") != "loaded"
            or not isinstance(saved.get("checkpoint"), dict)
            or saved["checkpoint"].get("id") != checkpoint_id
            or not isinstance(saved.get("document"), dict)):
        raise RestoreError("SAVED DESKTOP NOT FOUND")
    document = saved["document"]
    apps = {}
    for win in document["windows"]:
        apps.setdefault(win["app_id"], []).append(win)
    if len(apps) > MAX_APPS:
        raise RestoreError("TOO MANY DISTINCT APPS IN CHECKPOINT")

    # An uncertain or interrupted previous action cannot be replayed.
    if journal_factory(suggested_path()).pending():
        return {"kind": RESULT_KIND, "checkpoint_id": checkpoint_id,
                "status": "needs_attention",
                "counts": {"moved": 0, "opened": 0, "in_place": 0,
                           "pending": 0, "skipped": len(apps)},
                "items": [{"app_id": "DESKTOP", "outcome": "skipped",
                           "reason": "A PREVIOUS MOVE NEEDS RECOVERY REVIEW"}],
                "no_automatic_retry": True}

    # Queue the exact user-requested mark before any managed launch. No active
    # terminal is restarted or closed; missing marks are not substituted.
    kitty = kitty_select_adapter(checkpoint_id) if kitty_select_adapter else None
    counts = {"moved": 0, "opened": 0, "in_place": 0,
              "pending": 0, "skipped": 0}
    geometry_counts = {"verified":0,"unavailable":0}
    # Read the canonical paired sidecar for complete saved documents.
    # Legacy-only records still support ordinary workspace restore.
    geometry = None
    if document.get("schema_version")==1:
        try:
            geometry = geometry_reader(checkpoint_id,document)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
            geometry = None
    items = []
    launches = 0
    stopped = False
    same_session_budget=MAX_SAME_SESSION_WINDOWS
    for app_id in sorted(apps):
        if stopped:
            counts["skipped"] += 1
            items.append({"app_id": app_id, "outcome": "skipped",
                          "reason": "RESTORE STOPPED AFTER AN UNCERTAIN MOVE"})
            continue
        if len(apps[app_id]) != 1:
            # Never launch missing duplicate instances, match them by
            # title/order/position or use the app-only ordinary move path.
            # A complete, already mapped floating group can use exact
            # native same-compositor receipts saved by the explicit SAVE.
            group=apps[app_id]
            try:
                if geometry is None or not all(w.get("floating") is True for w in group):
                    raise GeometryRefused("MULTIPLE WINDOWS NEED DISTINCT IDENTITIES")
                if len(group)>same_session_budget:
                    raise GeometryRefused("MULTIPLE WINDOWS; SAME-SESSION RESTORE LIMIT")
                preflight=same_session_group_adapter(checkpoint_id,document,geometry,app_id,
                    read_runner=read_runner,identity_probe=identity_probe)
                keys=preflight["keys"]
                if len(keys)!=len(group) or len(set(keys))!=len(keys):
                    raise GeometryRefused("MULTIPLE WINDOWS; INCOMPLETE SAME-SESSION GROUP")
            except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
                counts["skipped"]+=1
                if geometry is not None and all(w.get("floating") is True for w in group):
                    geometry_counts["unavailable"]+=len(group)
                reason=str(exc) if isinstance(exc,(GeometryRefused,IdentityError)) else "MULTIPLE WINDOWS NEED DISTINCT IDENTITIES"
                items.append({"app_id":app_id,"outcome":"skipped",
                              "reason":reason if "MULTIPLE WINDOWS" in reason else "MULTIPLE WINDOWS // "+reason})
                continue
            same_session_budget-=len(keys)
            group_stopped=False
            for ordinal,key in enumerate(keys,1):
                if group_stopped or stopped:
                    counts["skipped"]+=1;geometry_counts["unavailable"]+=1
                    items.append({"app_id":app_id,"outcome":"skipped",
                        "reason":"SAME-SESSION WINDOW GROUP STOPPED","geometry":"unavailable"})
                    continue
                try:
                    result=geometry_adapter(checkpoint_id,document,geometry,app_id,
                        allow_cold_float=False,read_runner=read_runner,command_runner=command_runner,
                        journal=journal_factory(suggested_path()),sleep=sleep,
                        same_session_key=key,identity_probe=identity_probe,expected_same_session_receipt=preflight["receipt"])
                except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
                    result={"status":"uncertain","reason":"SAME-SESSION WINDOW JOURNAL OR OBSERVATION UNAVAILABLE"}
                if result["status"] in ("verified","already"):
                    outcome="moved" if result["status"]=="verified" else "in_place"
                    counts[outcome]+=1;geometry_counts["verified"]+=1
                    items.append({"app_id":app_id,"outcome":outcome,
                        "reason":f"WINDOW {ordinal}/{len(keys)} // "+result["reason"],"geometry":"verified"})
                else:
                    counts["skipped"]+=1;geometry_counts["unavailable"]+=1
                    group_stopped=True
                    if result["status"]=="uncertain":stopped=True
                    items.append({"app_id":app_id,"outcome":"skipped",
                        "reason":f"WINDOW {ordinal}/{len(keys)} // "+result["reason"],
                        "geometry":"uncertain" if stopped else "unavailable"})
            continue
        try:
            resolution = resolve_adapter(document, runner=read_runner)
            if resolution.get("truncated"):
                raise RestoreError("LIVE WINDOW LIST TOO LARGE")
            matches = [c for c in resolution["candidates"]
                       if c.get("app_id") == app_id]
            if len(matches) != 1:
                raise RestoreError("WINDOW IDENTITY NOT UNIQUE")
            candidate = matches[0]
            outcome = candidate["status"]
            was_opened = False
            if outcome == "manual" and candidate["reason"] == "APP NOT RUNNING":
                if launches >= MAX_LAUNCHES:
                    raise RestoreError("APP OPEN LIMIT REACHED")
                launches += 1
                if not launch_adapter(app_id, runner=launch_runner):
                    raise RestoreError("INSTALLED APP LAUNCHER NOT AVAILABLE")
                was_opened = True
                # One launch per app. Wait only for observation, never relaunch.
                for pause in (0.4, 0.8, 1.2, 2.0, 3.0):
                    sleep(pause)
                    resolution = resolve_adapter(document, runner=read_runner)
                    matches = [c for c in resolution["candidates"]
                               if c.get("app_id") == app_id]
                    if len(matches) == 1 and matches[0].get("reason") != "APP NOT RUNNING":
                        candidate = matches[0]
                        break
                else:
                    counts["pending"] += 1
                    items.append({"app_id": app_id, "outcome": "pending",
                                  "reason": "APP START REQUESTED; WINDOW NOT YET VISIBLE"})
                    continue
                outcome = candidate["status"]
            floating = apps[app_id][0].get("floating") is True
            geometry_reason = ""
            if floating:
                # A cold launch may initially be tiled; only that launched,
                # unique app can be converted to its saved floating state.
                # Existing tiled windows are never converted implicitly.
                if geometry is not None and (outcome in ("already","candidate")
                        or (was_opened and candidate.get("reason")=="WINDOW STATE REQUIRES REVIEW")):
                    result = geometry_adapter(checkpoint_id,document,geometry,app_id,
                        allow_cold_float=was_opened,read_runner=read_runner,
                        command_runner=command_runner,journal=journal_factory(suggested_path()),sleep=sleep)
                    if result["status"] in ("verified","already"):
                        geometry_counts["verified"]+=1
                        category = "opened" if was_opened else "moved" if result["status"]=="verified" else "in_place"
                        counts[category]+=1
                        items.append({"app_id":app_id,"outcome":category,"reason":result["reason"],
                                      "geometry":"verified"})
                        continue
                    if result["status"]=="uncertain":
                        geometry_counts["unavailable"]+=1
                        counts["skipped"]+=1;stopped=True
                        items.append({"app_id":app_id,"outcome":"skipped","reason":result["reason"],
                                      "geometry":"uncertain"})
                        continue
                    geometry_reason = result["reason"]
                else:
                    geometry_reason = "SAVED FLOATING GEOMETRY UNAVAILABLE"
                geometry_counts["unavailable"]+=1
            if outcome == "already":
                counts["opened" if was_opened else "in_place"] += 1
                items.append({"app_id": app_id,
                              "outcome": "opened" if was_opened else "in_place",
                              "reason": ("WORKSPACE AND MONITOR VERIFIED; "+geometry_reason
                                         if floating else "VISIBLE ON SAVED WORKSPACE AND MONITOR; TILED SIZE MANAGED BY SWAY"),
                              "geometry":"unavailable" if floating else "tiling_managed"})
                continue
            if outcome != "candidate":
                raise RestoreError(candidate.get("reason", "WINDOW NOT MATCHED"))
            result = move_adapter(checkpoint_id, document, candidate,
                                  read_runner=read_runner,
                                  command_runner=command_runner)
            if result["status"] == "verified_moved":
                counts["opened" if was_opened else "moved"] += 1
                items.append({"app_id": app_id,
                              "outcome": "opened" if was_opened else "moved",
                              "reason": ("WORKSPACE AND MONITOR VERIFIED; "+geometry_reason
                                         if floating else "WORKSPACE AND MONITOR VERIFIED; TILED SIZE MANAGED BY SWAY"),
                              "geometry":"unavailable" if floating else "tiling_managed"})
            else:
                counts["skipped"] += 1
                stopped = True
                items.append({"app_id": app_id, "outcome": "skipped",
                              "reason": "MOVE UNCERTAIN; NO AUTOMATIC RETRY"})
        except (ValueError, KeyError, TypeError, OSError,
                subprocess.SubprocessError) as error:
            counts["skipped"] += 1
            # Only show stable authored error categories, never Sway IPC,
            # arbitrary native errors, paths, launch output or private titles.
            reason = str(error) if isinstance(error, RestoreError) else "MOVE NOT VERIFIED"
            items.append({"app_id": app_id, "outcome": "skipped", "reason": reason})
            if not isinstance(error, RestoreError):
                stopped = True
    # Once ordinary workspace moves/relaunches settle, restore only a
    # complete topology-matched uniquely identified split. Never resize a
    # single tile when its neighbours might be unrelated. Legacy-only and
    # incompatible/ambiguous layouts remain explicit.
    tiled_counts={"verified":0,"unsupported":0,"uncertain":0}
    ready={i["app_id"]:i for i in items if i["outcome"] in ("opened","moved","in_place")}
    groups={}
    for w in document["windows"]:
        if w.get("floating") is False:
            groups.setdefault(w.get("workspace"),[]).append(w["app_id"])
    for workspace,group in sorted(groups.items()):
        visible=[app for app in group if app in ready]
        if not visible:continue
        if geometry is None or stopped or len(visible)!=len(group) or len(set(group))!=len(group):
            tiled_counts["unsupported"]+=len(visible)
            continue
        try:
            adapter=tiled_adapter if len(group)==2 else split_adapter
            result=adapter(checkpoint_id,document,geometry,workspace,
                read_runner=read_runner,command_runner=command_runner,
                journal=journal_factory(suggested_path()),sleep=sleep)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
            result={"status":"uncertain","reason":"TILED GEOMETRY JOURNAL OR OBSERVATION UNAVAILABLE"}
        if result["status"] in ("verified","already"):
            tiled_counts["verified"]+=len(group)
            for app in group:
                row=ready[app];row["geometry"]="verified_tiled";row["reason"]=result["reason"]
                if result["status"]=="verified" and row["outcome"]=="in_place":
                    counts["in_place"]-=1;counts["moved"]+=1;row["outcome"]="moved"
        else:
            if result["status"]=="uncertain":
                tiled_counts["uncertain"]+=len(group);stopped=True
            else:tiled_counts["unsupported"]+=len(group)
            for app in group:
                ready[app]["geometry"]="uncertain" if stopped else "unsupported_tiling"
                ready[app]["reason"]="WORKSPACE VERIFIED; "+result["reason"]
    status = "complete" if (counts["skipped"] == 0 and counts["pending"] == 0 and geometry_counts["unavailable"] == 0
              and not tiled_counts["uncertain"] and (geometry is None or not tiled_counts["unsupported"])) else "partial"
    return {"kind": RESULT_KIND, "checkpoint_id": checkpoint_id,
            **({"kitty_checkpoint": kitty} if kitty is not None else {}),
            "status": status, "counts": counts, "items": items,
            "geometry_counts":geometry_counts,"tiled_geometry_counts":tiled_counts,
            "no_automatic_retry": True}


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 2 or args[0] != "restore":
        print(json.dumps({"status": "error", "reason": "INVALID RESTORE REQUEST"}))
        return 2
    try:
        with checkpoint_lifecycle_lock():
            result = restore_checkpoint(args[1], kitty_select_adapter=select_checkpoint)
    except (RestoreError, ValueError, KeyError, TypeError, OSError,
            subprocess.SubprocessError):
        result = {"status": "error", "reason": "SAVED DESKTOP CANNOT BE RESTORED"}
    print(json.dumps(result, ensure_ascii=False, separators=(",", ":")))
    return 0 if result["status"] != "error" else 1


if __name__ == "__main__":
    raise SystemExit(main())
