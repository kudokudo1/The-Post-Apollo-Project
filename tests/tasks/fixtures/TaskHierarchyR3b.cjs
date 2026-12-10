"use strict";
const {project}=require("./TaskHierarchyR3a.cjs");
const clone=x=>JSON.parse(JSON.stringify(x));
const fail=reason=>({ok:false,reason,writeReady:false});
const keys=(x,k)=>x && typeof x==="object" && !Array.isArray(x) &&
    Object.keys(x).sort().join(",")===k;
function validate(state,legacy) {
    if(!keys(state,"document,edges,revision") ||
        !Number.isSafeInteger(state.revision) || state.revision<0)
        return fail("INVALID_STATE");
    return project(state.document,state.edges,legacy.validate);
}
// Proposal only: revision is synthetic, not an authenticated source receipt.
// Existing records remain intact. No persistence or automatic group conversion.
function mutate(state,request,legacy) {
    const before=validate(state,legacy);
    if(!before.ok) return before;
    if(!request || request.expectedRevision!==state.revision)
        return fail("STALE_REVISION");
    if(state.revision===Number.MAX_SAFE_INTEGER) return fail("REVISION_EXHAUSTED");
    const next=clone(state), id=request.taskId;
    const row=before.rows.find(r=>r.id===id);
    if(!row) return fail("UNKNOWN_TASK");
    const hasChildren=before.rows.some(r=>r.parentId===id);
    if(request.action==="move") {
        if(!keys(request,"action,expectedRevision,parentId,taskId"))
            return fail("INVALID_REQUEST");
        const parent=request.parentId;
        if(parent!==null && !before.rows.some(r=>r.id===parent))
            return fail("UNKNOWN_PARENT");
        if(row.parentId===parent) return fail("NO_CHANGE");
        if(parent===id) return fail("CYCLE");
        // Group conversion is a distinct decision, not a side effect of move.
        if(parent!==null && !before.rows.some(r=>r.parentId===parent))
            return fail("GROUP_CONVERSION_REVIEW");
        if(row.parentId!==null && before.rows.filter(r=>r.parentId===row.parentId).length===1)
            return fail("LAST_CHILD_REVIEW");
        next.edges=next.edges.filter(e=>e.childId!==id);
        if(parent!==null) next.edges.push({childId:id,parentId:parent});
    } else if(request.action==="delete") {
        if(!keys(request,"action,confirmed,expectedRevision,taskId"))
            return fail("INVALID_REQUEST");
        if(request.confirmed!==true) return fail("CONFIRM_REQUIRED");
        if(hasChildren) return fail("CHILDREN_PRESENT");
        if(row.parentId!==null && before.rows.filter(r=>r.parentId===row.parentId).length===1)
            return fail("LAST_CHILD_REVIEW");
        const deleted=legacy.update(next.document,id,"delete",null,0,true);
        if(!deleted.ok) return fail(deleted.reason);
        next.document=deleted.document;
        next.edges=next.edges.filter(e=>e.childId!==id);
    } else if(request.action==="complete") {
        if(!keys(request,"action,done,expectedRevision,nowMs,taskId"))
            return fail("INVALID_REQUEST");
        if(hasChildren) return fail("DERIVED_GROUP_COMPLETION");
        const changed=legacy.update(next.document,id,"done",request.done,request.nowMs,false);
        if(!changed.ok) return fail(changed.reason);
        next.document=changed.document;
    } else return fail("INVALID_ACTION");
    next.revision++;
    const after=validate(next,legacy);
    if(!after.ok) return after;
    return {ok:true,writeReady:false,candidate:next,projection:after};
}
module.exports={mutate,validate};
