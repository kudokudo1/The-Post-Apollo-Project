"""Ordinary explicit local split tree restore: exact unique workspace members.

Uses bounded same-workspace leaf promotion and split creation, then
directional resize of the immediate next sibling. No marks, focus, shell
fragments or global commands.
Every command is bound to a complete current unique workspace scope, exact
ephemeral group IDs and strict original/target geometry in the ordinary journal.
"""
from __future__ import annotations
import subprocess
import time
import uuid

from MachineCaptureSaveV2 import _frame,_window_keys
from MachineGeometryV2 import project_geometry
from MachineCheckpointStore import load as load_checkpoint
from MachineOrdinaryGeometry import (_display_geometry,_only,session_tag,read_saved,
                                      GeometryRefused,ObservationChanging)
from MachineOrdinaryTiledGeometry import _signature,_workspace
from MachineMoveJournal import MoveJournal,suggested_path,TREE_OPERATION,TREE_MAX_LEAVES,TREE_MAX_NODES,TREE_MAX_DEPTH
from MachineMoveApproval import MoveApprovalGate
from MachineWindowMovePilot import _command_success
from MachineWindowResolver import _id

MAX_COMMANDS=5*TREE_MAX_NODES
MAX_SECONDS=60


def _model(ws,windows,raw=None,keys=None,translate=None):
    by_key={w["window_key"]:w for w in windows}
    counter=[0]
    seen=set()
    def node(part,raw_node,depth,root=False):
        counter[0]+=1
        if counter[0]>TREE_MAX_NODES or depth>TREE_MAX_DEPTH:
            raise GeometryRefused("SPLIT TREE TOO LARGE")
        children=part["children"]
        cid=None
        if raw_node is not None:
            if part["rect"]!=raw_node.get("rect") or len(children)!=len(raw_node.get("nodes",[])):
                raise GeometryRefused("RAW SPLIT TREE CHANGED")
            if not root:
                cid=raw_node.get("id")
                if not _id(cid) or cid in seen or raw_node.get("type")!="con" or raw_node.get("fullscreen_mode",0) not in (0,None):
                    raise GeometryRefused("CURRENT SPLIT CONTAINER IDENTITY NOT UNIQUE")
                seen.add(cid)
        if not root and part["floating_children"]:
            raise GeometryRefused("NESTED FLOATING CHILD IS NOT A TILED SPLIT")
        key=part.get("window_key")
        rect=translate(part["rect"]) if translate else part["rect"]
        if key is not None:
            w=by_key[key]
            if root or children or w["floating"] or w["fullscreen_mode"] or w["rect"]!=part["rect"]:
                raise GeometryRefused("NOT AN ORDINARY TILED LEAF")
            if raw_node is not None and keys.get(cid)!=key:
                raise GeometryRefused("CURRENT LEAF IDENTITY CHANGED")
            app=w["app_id"]
            return {"key":(depth,(app,)),"cid":cid,"app":app,"window_key":key,
                    "layout":None,"rect":rect,"children":[]}
        if part["layout"] not in ("splith","splitv") or not children:
            raise GeometryRefused("TABBED STACKED OR NON-SPLIT TREE NOT SUPPORTED")
        source=raw_node.get("nodes",[]) if raw_node is not None else [None]*len(children)
        kids=[node(child,raw_child,depth+1) for child,raw_child in zip(children,source)]
        apps=tuple(sorted(app for child in kids for app in child["key"][1]))
        if len(set(apps))!=len(apps):
            raise GeometryRefused("DUPLICATE TILED LEAF IDENTITY")
        if not 1<=len(apps)<=TREE_MAX_LEAVES:
            raise GeometryRefused("SPLIT TREE MEMBER COUNT UNSUPPORTED")
        return {"key":(depth,apps),"cid":cid,"app":None,"window_key":None,
                "layout":part["layout"],"rect":rect,"children":kids}
    return node(ws,raw,0,True)


def _walk(node):
    yield node
    for child in node["children"]:yield from _walk(child)


def _index(node):return {n["key"]:n for n in _walk(node)}
def _leaf_order(node):return [n["app"] for n in _walk(node) if n["app"] is not None]
def _order(node):return [c["key"] for c in node["children"]]
def _shape(node):
    if node["app"] is not None:return ("app",node["app"])
    return (node["layout"],tuple(sorted((c["key"],_shape(c)) for c in node["children"])))
def _desc(node):
    if node["app"] is not None:return {"app_id":node["app"]}
    return {"layout":node["layout"],"children":[_desc(c) for c in node["children"]]}
def _ids(node):return {n["key"]:n["cid"] for n in _walk(node) if n["cid"] is not None}
def _rects(node):return {n["key"]:n["rect"] for n in _walk(node)}


def _raw_workspace(tree,name):
    found=[]
    def walk(node):
        if not isinstance(node,dict):raise GeometryRefused("INVALID RAW WORKSPACE TREE")
        if node.get("type")=="workspace" and node.get("name")==name:
            found.append(node);return
        for child in node.get("nodes",[]):walk(child)
    walk(tree)
    if len(found)!=1:raise GeometryRefused("RAW WORKSPACE NOT UNIQUE")
    return found[0]


def _stable(workspace,read_runner):
    # Repeated read-only projection proves the same leaf and internal group
    # IDs without treating a historical capture UUID as a live identity.
    try:
        first=_frame(read_runner)
        keys=_window_keys(first[2],first[1],key_factory=lambda:str(uuid.uuid4()))
        current=project_geometry(*first,window_keys=keys)
        first_root=_model(_workspace(current,workspace),current["windows"],
                          _raw_workspace(first[2],workspace),keys)
        second=_frame(read_runner)
        again=project_geometry(*second,window_keys=keys)
        second_root=_model(_workspace(again,workspace),again["windows"],
                           _raw_workspace(second[2],workspace),keys)
    except GeometryRefused:raise
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        raise ObservationChanging("COMPOSITOR SPLIT OBSERVATION NOT STABLE") from exc
    if current!=again or first_root!=second_root:
        raise ObservationChanging("SPLIT TREE CHANGED DURING OBSERVATION")
    by_key={w["window_key"]:w for w in current["windows"]}
    rows={cid:by_key[key] for cid,key in keys.items()}
    return current,rows,first_root


def _before(checkpoint_id,document,saved,workspace,read_runner,probe):
    session=probe()
    live,rows,root=_stable(workspace,read_runner)
    if probe()!=session:raise GeometryRefused("SWAY SESSION CHANGED")
    target_ws=_workspace(saved,workspace);live_ws=_workspace(live,workspace)
    if live_ws["output"]!=target_ws["output"]:
        raise GeometryRefused("SAVED SPLIT WORKSPACE OUTPUT CHANGED")
    connector=target_ws["output"]
    old_out=next((o for o in saved["outputs"] if o["connector"]==connector),None)
    current_out=next((o for o in live["outputs"] if o["connector"]==connector),None)
    if old_out is None or current_out is None:raise GeometryRefused("SPLIT OUTPUT UNAVAILABLE")
    target=_model(target_ws,saved["windows"],translate=lambda r:_display_geometry(old_out,current_out,r))
    if len(target["key"][1])==2:raise GeometryRefused("USE THE QUALIFIED TWO-TILE OWNER")
    if target["rect"]!=root["rect"]:
        raise GeometryRefused("TILED WORKSPACE USABLE RECT CHANGED")
    saved_members=[(w["app_id"],w["floating"]) for w in saved["windows"] if w["workspace"]==workspace]
    live_members=[(w["app_id"],w["floating"]) for w in live["windows"] if w["workspace"]==workspace]
    if sorted(saved_members)!=sorted(live_members) or len(set(saved_members))!=len(saved_members):
        raise GeometryRefused("OTHER WORKSPACE MEMBERS PRESENT OR MISSING")
    if any(len([w for w in document["windows"] if w["app_id"]==app])!=1 for app,_ in saved_members):
        raise GeometryRefused("SAVED APP IDENTITY AMBIGUOUS")
    for app,_ in saved_members:_only(rows,app)
    if root["key"][1]!=target["key"][1]:
        raise GeometryRefused("CURRENT TILE IDENTITIES CHANGED")
    current_nodes={n["app"]:n for n in _walk(root) if n["app"] is not None};placements=[]
    for n in _walk(target):
        if n["app"] is not None:
            live_node=current_nodes[n["app"]]
            placements.append({"con_id":live_node["cid"],"app_id":n["app"],"window_key":n["window_key"],
                               "before_rect":live_node["rect"],"target_rect":n["rect"]})
    ids={p["con_id"] for p in placements}
    groups=[{"con_id":n["cid"],"depth":n["key"][0],"apps":list(n["key"][1])}
            for n in _walk(root) if n["app"] is None and n["cid"] is not None]
    before={"operation":TREE_OPERATION,"checkpoint_id":checkpoint_id,"session_tag":session,
            "workspace":workspace,"target_workspace":workspace,"target_output":connector,
            "con_id":placements[0]["con_id"],"app_id":placements[0]["app_id"],
            "placements":placements,"before_tree":_desc(root),"target_tree":_desc(target),"groups":groups}
    return before,root,target,current_out,_signature(rows,ids)


def _axis(node):
    return ("width","x","right",100) if node["layout"]=="splith" else ("height","y","down",80)


def _boundaries(current,target):
    """Exact adjacent boundary transfers with no guessed redistribution.

    For each separator, the prefix difference determines its one signed move.
    Choose transfers whose donor can afford it, so no intermediate sibling is
    forced below the conservative minimum. No action is sent here.
    """
    if current["rect"]!=target["rect"] or _order(current)!=_order(target):
        raise GeometryRefused("PARENT SPLIT RECTANGLE OR ORDER NOT READY")
    size,coord,_,minimum=_axis(current)
    children=current["children"];goals=target["children"]
    if not children:return []
    # Verify same gaps, outer edges and orthogonal geometry. Exact transfer
    # changes only this axis, so incompatible decorations/gaps are refused.
    orth_size,orth_coord=("height","y") if size=="width" else ("width","x")
    for c,t in zip(children,goals):
        if (c["rect"][orth_size],c["rect"][orth_coord])!=(t["rect"][orth_size],t["rect"][orth_coord]):
            raise GeometryRefused("SPLIT CROSS-AXIS GEOMETRY CHANGED")
    def gaps(nodes):
        rects=[n["rect"] for n in nodes]
        return (rects[0][coord],rects[-1][coord]+rects[-1][size],
                [b[coord]-a[coord]-a[size] for a,b in zip(rects,rects[1:])])
    if gaps(children)!=gaps(goals):
        raise GeometryRefused("SPLIT GAPS OR USABLE EDGES CHANGED")
    widths=[c["rect"][size] for c in children];wanted=[c["rect"][size] for c in goals]
    if sum(widths)!=sum(wanted) or any(x<minimum for x in widths+wanted):
        raise GeometryRefused("SPLIT SIZE CONSTRAINT NOT SUPPORTED")
    moves=[];prefix=0
    for i in range(len(widths)-1):
        prefix+=wanted[i]-widths[i]
        if prefix:moves.append((i,prefix))
    schedule=[]
    while moves:
        possible=next(((i,d) for i,d in moves if
                      (widths[i+1]-d>=minimum if d>0 else widths[i]+d>=minimum)),None)
        if possible is None:raise GeometryRefused("SPLIT HAS NO SAFE ADJACENT TRANSFER ORDER")
        i,d=possible;moves.remove(possible);widths[i]+=d;widths[i+1]-=d;schedule.append(possible)
    if widths!=wanted:raise GeometryRefused("INVALID ADJACENT TRANSFER PLAN")
    return schedule


def _rebuild_admitted(root,target):
    # A changed existing hierarchy is flattened only where every internal
    # split has a direct leaf anchor, alternate axes, and at least two children.
    # Thus any promoted leaf is aimed at an observed immediate sibling on
    # the same workspace, never at a monitor edge or a focus-dependent group.
    if root["layout"]!=target["layout"]:
        raise GeometryRefused("WORKSPACE ROOT ORIENTATION CHANGED; MANUAL REVIEW REQUIRED")
    for source in (root,target):
        for node in _walk(source):
            if node["app"] is not None:continue
            if len(node["children"])<2:
                raise GeometryRefused("SINGLETON SPLIT WRAPPERS NOT RECONSTRUCTED")
            if source is root and not any(c["app"] is not None for c in node["children"]):
                raise GeometryRefused("CURRENT SPLIT HAS NO DIRECT LEAF ANCHOR")
            for child in node["children"]:
                if child["children"] and child["layout"]==node["layout"]:
                    raise GeometryRefused("SAME-AXIS SPLIT WRAPPERS NOT RECONSTRUCTED")
                if child["rect"]["width"]<100 or child["rect"]["height"]<80:
                    raise GeometryRefused("SPLIT BELOW SAFE SIZE")


def _unordered_desc(value):
    if "app_id" in value:return ("app",value["app_id"])
    return (value["layout"],tuple(sorted(_unordered_desc(c) for c in value["children"])))


def _desc_at(value,path):
    for i in path:value=value["children"][i]
    return value


def _find_path(node,key,path=()):
    if node["key"]==key:return path
    for i,child in enumerate(node["children"]):
        found=_find_path(child,key,path+(i,))
        if found is not None:return found
    return None


def restore_split_tree(checkpoint_id,document,saved,workspace,*,read_runner=subprocess.run,
                       command_runner=subprocess.run,journal=None,probe=session_tag,sleep=time.sleep):
    journal=journal if journal is not None else MoveJournal(suggested_path())
    def stored_unchanged():
        current=load_checkpoint(checkpoint_id)
        if current.get("status")!="loaded" or current.get("document")!=document or read_saved(checkpoint_id,document)!=saved:
            raise GeometryRefused("SAVED CHECKPOINT CHANGED")
    try:
        stored_unchanged()
        plan=_before(checkpoint_id,document,saved,workspace,read_runner,probe)
        before,root,target,out,others=plan
        desired=_index(target);wanted_ids=_ids(root);apps=_leaf_order(target)
        rebuilding=_shape(root)!=_shape(target)
        if rebuilding:_rebuild_admitted(root,target)
        if _desc(root)==_desc(target) and _rects(root)==_rects(target):
            return {"status":"already","apps":apps,"reason":"SAVED SPLIT TREE RECTANGLES VERIFIED"}
        if len(apps)==1:
            raise GeometryRefused("SINGLE TILED RECTANGLE MANAGED BY WORKSPACE")
        # Preflight gaps/axes at every node before any swap or resize. The
        # current group may have a different width/height due to its parent,
        # but its local gap geometry must match the saved group.
        for key,c in (() if rebuilding else _index(root).items()):
            goal=_index(target)[key]
            if not c["children"]:continue
            size,coord,_,minimum=_axis(c)
            ortho_size,ortho_coord=("height","y") if size=="width" else ("width","x")
            def local_signature(node):
                kids=[x["rect"] for x in node["children"]];p=node["rect"]
                return (kids[0][coord]-p[coord],p[coord]+p[size]-kids[-1][coord]-kids[-1][size],
                    [b[coord]-a[coord]-a[size] for a,b in zip(kids,kids[1:])],
                    sorted((r[ortho_coord]-p[ortho_coord],p[ortho_size]-r[ortho_size]) for r in kids))
            if local_signature(c)!=local_signature(goal):
                raise GeometryRefused("SPLIT TREE GAPS OR CROSS-AXIS INSETS CHANGED")
        gate=MoveApprovalGate()
        review=gate.review_local_geometry(checkpoint_id,document,before)
        grant=gate.approve_local_geometry(checkpoint_id,document,before,
            review_id=review["review_id"],confirmation_text=review["confirmation_text"])
        # Fresh live keys are observation-local UUIDs: compare shape, rects,
        # actual numeric IDs and exact durable scope, not those random UUIDs.
        again=_before(checkpoint_id,document,saved,workspace,read_runner,probe)
        if (again[0]!=before or _ids(again[1])!=wanted_ids or _desc(again[1])!=_desc(root)
                or _rects(again[1])!=_rects(root) or again[3]!=out or again[4]!=others):
            raise GeometryRefused("SPLIT TREE CHANGED BEFORE RESTORE")
        stored_unchanged()
        gate.consume_local_geometry(checkpoint_id,document,before,approval_token=grant["approval_token"])
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        return {"status":"unavailable","reason":str(exc) if isinstance(exc,GeometryRefused) else "SPLIT TREE UNAVAILABLE"}

    op=journal.begin(before);journal.mark_dispatching(op)
    dispatched=0;stage="preflight";deadline=time.monotonic()+MAX_SECONDS
    tiled_ids={p["con_id"] for p in before["placements"]}
    leaf_ids={p["app_id"]:p["con_id"] for p in before["placements"]}
    def observe():
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        frame,rows,now=_stable(workspace,read_runner)
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        ws=_workspace(frame,workspace)
        observed_out=next((o for o in frame["outputs"] if o["connector"]==before["target_output"]),None)
        if (ws["output"]!=before["target_output"] or observed_out!=out or now["rect"]!=target["rect"]
                or {n["app"]:n["cid"] for n in _walk(now) if n["app"] is not None}!=leaf_ids
                or (not rebuilding and (_shape(now)!=_shape(target) or _ids(now)!=wanted_ids))
                or _signature(rows,tiled_ids)!=others):
            raise GeometryRefused("SPLIT TREE MONITOR OR OTHER WINDOW CHANGED")
        for row in before["placements"]:_only(rows,row["app_id"],row["con_id"])
        return now
    def dispatch(command,step,predicate,affected):
        nonlocal root,dispatched,stage
        stage=step
        if time.monotonic()>=deadline or dispatched>=MAX_COMMANDS:
            raise GeometryRefused("SPLIT RESTORE COMMAND BOUND REACHED")
        fresh=observe()
        if _desc(fresh)!=_desc(root) or _rects(fresh)!=_rects(root):
            raise GeometryRefused("SPLIT RECTANGLES CHANGED BEFORE COMMAND")
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        unchanged={key:r for key,r in _rects(root).items() if key not in affected}
        dispatched+=1
        reply=command_runner(["swaymsg","-r","-t","command",command],
                             check=False,capture_output=True,timeout=3,shell=False)
        if not _command_success(reply):raise GeometryRefused("COMPOSITOR COMMAND NOT VERIFIED")
        for delay in (0,.06,.12,.22,.40,.60):
            if delay:sleep(delay)
            try:now=observe()
            except ObservationChanging:continue
            if any(_rects(now).get(key)!=r for key,r in unchanged.items()):
                raise GeometryRefused("UNRELATED SPLIT RECTANGLE CHANGED")
            if predicate(now):
                root=now;return
        raise GeometryRefused("SPLIT COMMAND EXACT READBACK UNAVAILABLE")

    def rebuild_dispatch(command,step,expected,*,ordered=False):
        nonlocal root,dispatched,stage
        stage=step
        if time.monotonic()>=deadline or dispatched>=MAX_COMMANDS:
            raise GeometryRefused("SPLIT RESTORE COMMAND BOUND REACHED")
        # All commands have an exact current container ID and act only on
        # members of the one admitted workspace; no directions at an edge.
        fresh=observe()
        if _desc(fresh)!=_desc(root) or _rects(fresh)!=_rects(root) or _ids(fresh)!=_ids(root):
            raise GeometryRefused("SPLIT CHANGED BEFORE RECONSTRUCTION")
        stored_unchanged()
        if probe()!=before["session_tag"]:raise GeometryRefused("SWAY SESSION CHANGED")
        dispatched+=1
        reply=command_runner(["swaymsg","-r","-t","command",command],
                             check=False,capture_output=True,timeout=3,shell=False)
        if not _command_success(reply):raise GeometryRefused("RECONSTRUCTION COMMAND NOT VERIFIED")
        for delay in (0,.06,.12,.22,.40,.60):
            if delay:sleep(delay)
            try:now=observe()
            except ObservationChanging:continue
            if (_desc(now)==expected if ordered else _unordered_desc(_desc(now))==_unordered_desc(expected)):
                root=now;return
        raise GeometryRefused("RECONSTRUCTION EXACT GROUP READBACK UNAVAILABLE")

    def flatten(key):
        # Flatten descendants before promoting their immediate leaves. Each
        # parent has a direct leaf anchor admitted before any write. We may
        # swap a group into an adjacent slot, then use only the known parent
        # axis; its opposite-axis child cannot intercept that directional move.
        for group in list(_index(root)[key]["children"]):
            if group["children"]:flatten(group["key"])
        while True:
            parent=_index(root)[key]
            index=next((i for i,c in enumerate(parent["children"]) if c["children"]),None)
            if index is None:return
            group=parent["children"][index]
            if any(c["children"] for c in group["children"]) or group["layout"]==parent["layout"]:
                raise GeometryRefused("PROMOTION GROUP NOT SIMPLE OPPOSITE AXIS")
            anchor_index=min((i for i,c in enumerate(parent["children"]) if c["app"] is not None),key=lambda i:abs(i-index),default=None)
            if anchor_index is None:raise GeometryRefused("PROMOTION ANCHOR UNAVAILABLE")
            # Place the chosen direct anchor next to the group using an exact
            # same-parent swap if intervening groups separate them.
            if abs(anchor_index-index)>1:
                neighbor_index=index-1 if anchor_index<index else index+1
                a,b=parent["children"][anchor_index],parent["children"][neighbor_index]
                expected=_desc(root);kids=_desc_at(expected,_find_path(root,key))["children"]
                kids[anchor_index],kids[neighbor_index]=kids[neighbor_index],kids[anchor_index]
                rebuild_dispatch(f"[con_id={a['cid']}] swap container with con_id {b['cid']}","promotion-anchor-order",expected,ordered=True)
                continue
            anchor=parent["children"][anchor_index]
            if anchor["app"] is None or abs(anchor_index-index)!=1:
                raise GeometryRefused("PROMOTION NOT ADJACENT")
            if len(group["children"])==1:
                leaf=group["children"][0]
                expected=_desc(root);kids=_desc_at(expected,_find_path(root,key))["children"]
                kids[index]=kids[index]["children"][0]
                rebuild_dispatch(f"[con_id={leaf['cid']}] split n","retire-singleton-split",expected)
                continue
            # Direction points toward the direct anchor, not the screen edge.
            # The Sway promotion inserts beside this exact cousin; the only
            # accepted readback removes one leaf from the old group and adds
            # that same leaf immediately beside the anchor.
            leaf=group["children"][0]
            expected=_desc(root);kids=_desc_at(expected,_find_path(root,key))["children"]
            moved=kids[index]["children"].pop(0)
            left=anchor_index<index
            kids.insert(anchor_index+1 if left else anchor_index,moved)
            direction=("left" if left else "right") if parent["layout"]=="splith" else ("up" if left else "down")
            rebuild_dispatch(f"[con_id={leaf['cid']}] move {direction}","promote-adjacent-leaf",expected,ordered=True)

    def reconstruct(goal):
        # At each level all children begin as individual leaves; bring each
        # desired subgroup into adjacent order, split its first leaf and
        # move subsequent neighbours into the immediately preceding wrapper.
        # Every intermediate tree is checked against the full expected groups.
        key=goal["key"]
        parent=_index(root)[key]
        if parent["layout"]!=goal["layout"]:
            raise GeometryRefused("RECONSTRUCTION ORIENTATION CHANGED")
        # Reorder all leaves to the target depth-first order. Existing
        # same-parent swap is sufficient; no focus or marks.
        for i,app in enumerate(_leaf_order(goal)):
            parent=_index(root)[key];left=parent["children"][i]
            if left["app"]==app:continue
            j=next(j for j,c in enumerate(parent["children"]) if c["app"]==app)
            right=parent["children"][j];expected=_desc(root)
            kids=_desc_at(expected,_find_path(root,key))["children"];kids[i],kids[j]=kids[j],kids[i]
            rebuild_dispatch(f"[con_id={left['cid']}] swap container with con_id {right['cid']}","rebuild-order",expected,ordered=True)
            if _leaf_order(_index(root)[key])[:i+1]!=_leaf_order(goal)[:i+1]:
                raise GeometryRefused("RECONSTRUCTION LEAF ORDER CHANGED")
        for i,child_goal in enumerate(goal["children"]):
            if child_goal["app"] is not None:continue
            parent=_index(root)[key]
            anchor=parent["children"][i]
            if anchor["app"]!=_leaf_order(child_goal)[0] or len(parent["children"])<=1:
                raise GeometryRefused("RECONSTRUCTION ANCHOR NOT ADJACENT")
            expected=_desc(root);kids=_desc_at(expected,_find_path(root,key))["children"]
            kids[i]={"layout":child_goal["layout"],"children":[kids[i]]}
            axis="h" if child_goal["layout"]=="splith" else "v"
            rebuild_dispatch(f"[con_id={anchor['cid']}] split {axis}","create-split",expected)
            for app in _leaf_order(child_goal)[1:]:
                parent=_index(root)[key];group=parent["children"][i];neighbor=parent["children"][i+1]
                if neighbor["app"]!=app or not group["children"]:
                    raise GeometryRefused("RECONSTRUCTION MOVE NOT ADJACENT")
                expected=_desc(root);kids=_desc_at(expected,_find_path(root,key))["children"]
                kids[i]["children"].append(kids.pop(i+1))
                direction="left" if parent["layout"]=="splith" else "up"
                rebuild_dispatch(f"[con_id={neighbor['cid']}] move {direction}","join-adjacent-split",expected)
            reconstruct(child_goal)

    def restore_node(key):
        current=_index(root)[key];goal=desired[key]
        if current["rect"]!=goal["rect"]:raise GeometryRefused("ANCESTOR SPLIT RECTANGLE NOT VERIFIED")
        if not current["children"]:return
        want_order=_order(goal)
        # Same-parent swaps only; group descendants cannot be reassigned.
        for i,wanted in enumerate(want_order):
            current=_index(root)[key];order=_order(current)
            if order[i]==wanted:continue
            j=order.index(wanted);a=current["children"][i];b=current["children"][j]
            expected=list(order);expected[i],expected[j]=expected[j],expected[i]
            a_rect,b_rect=a["rect"],b["rect"]
            affected={n["key"] for n in _walk(a)}|{n["key"] for n in _walk(b)}
            dispatch(f"[con_id={a['cid']}] swap container with con_id {b['cid']}","sibling-swap",
                lambda now:_order(_index(now)[key])==expected and _index(now)[a["key"]]["rect"]==b_rect and _index(now)[b["key"]]["rect"]==a_rect,
                affected)
        current=_index(root)[key]
        size,coord,direction,_=_axis(current)
        steps=_boundaries(current,goal)
        for i,delta in steps:
            current=_index(root)[key];a,b=current["children"][i:i+2]
            ar={**a["rect"],size:a["rect"][size]+delta}
            br={**b["rect"],coord:b["rect"][coord]+delta,size:b["rect"][size]-delta}
            affected={n["key"] for n in _walk(a)}|{n["key"] for n in _walk(b)}
            action="grow" if delta>0 else "shrink"
            dispatch(f"[con_id={a['cid']}] resize {action} {direction} {abs(delta)} px","adjacent-resize",
                lambda now:_order(_index(now)[key])==want_order and _index(now)[a["key"]]["rect"]==ar and _index(now)[b["key"]]["rect"]==br,
                affected)
        for child in goal["children"]:restore_node(child["key"])

    try:
        if rebuilding:
            flatten(root["key"])
            reconstruct(target)
            if _shape(root)!=_shape(target):raise GeometryRefused("REBUILT TOPOLOGY NOT VERIFIED")
            wanted_ids=_ids(root);rebuilding=False
        restore_node(target["key"])
        stage="final-readback";final=observe()
        if _desc(final)!=_desc(target) or _rects(final)!=_rects(target):
            raise GeometryRefused("FINAL SPLIT TREE RECTANGLES NOT VERIFIED")
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as exc:
        journal.finish(op,"uncertain_requires_manual_review" if dispatched else "refused_no_confirmed_move",None)
        return {"status":"uncertain" if dispatched else "unavailable","apps":apps,
                "reason":"SPLIT TREE GEOMETRY NOT VERIFIED; NO AUTOMATIC RETRY // "+stage.upper()+" // "+
                (str(exc) if isinstance(exc,GeometryRefused) else "COMPOSITOR OBSERVATION UNAVAILABLE")}
    journal.finish(op,"verified_moved",workspace)
    return {"status":"verified","apps":apps,"reason":"SAVED COMPLETE SPLIT TREE SIZE AND POSITION VERIFIED"}
