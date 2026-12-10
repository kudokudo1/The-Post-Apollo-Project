"use strict";
const {project}=require("./TaskBucketsR3b2.cjs");
const fail=reason=>({ok:false,reason,writeReady:false});
const clone=x=>JSON.parse(JSON.stringify(x));
const keys=(x,k)=>x && typeof x==="object" && !Array.isArray(x) && Object.keys(x).sort().join(",")===k;
function mutate(state,request,legacy) {
    const before=project(state,legacy);
    if(!before.ok)return before;
    if(!request||request.expectedRevision!==state.revision)return fail("STALE_REVISION");
    if(state.revision===Number.MAX_SAFE_INTEGER)return fail("REVISION_EXHAUSTED");
    const next=clone(state);
    const row=id=>before.rows.find(r=>r.id===id);
    const children=(projectId,parentId)=>next.placements.filter(p=>p.parentId===parentId&&
        ((row(p.id)||{}).projectId===projectId)).sort((a,b)=>a.position-b.position);
    const insert=(id,projectId,parentId,position)=>{
        const list=children(projectId,parentId);
        if(!Number.isSafeInteger(position)||position<0||position>list.length)return false;
        const item={id,parentId,position};
        list.splice(position,0,item);
        list.forEach((p,i)=>p.position=i);
        next.placements.push(item);
        return true;
    };
    const target=row(request.id);
    const title=value=>typeof value==="string"?legacy.titleInput(value):"";
    if(request.action==="createBucket") {
        if(!keys(request,"action,expectedRevision,parentId,position,projectId,title"))return fail("INVALID_REQUEST");
        if(!before.projects.some(p=>p.id===request.projectId))return fail("UNKNOWN_PROJECT");
        const parent=row(request.parentId);
        if(request.parentId!==null&&(!parent||parent.kind!=="bucket"||parent.projectId!==request.projectId))return fail("INVALID_BUCKET_PARENT");
        const clean=title(request.title);
        if(!clean)return fail("INVALID_TITLE");
        if(next.buckets.length>=200||next.nextBucketId===Number.MAX_SAFE_INTEGER)return fail("BUCKET_CAPACITY");
        const id="b"+next.nextBucketId;
        if(!insert(id,request.projectId,request.parentId,request.position))return fail("INVALID_POSITION");
        next.buckets.push({id,projectId:request.projectId,title:clean});
        next.nextBucketId++;
    } else if(request.action==="renameBucket") {
        if(!keys(request,"action,expectedRevision,id,title"))return fail("INVALID_REQUEST");
        if(!target||target.kind!=="bucket")return fail("UNKNOWN_BUCKET");
        const clean=title(request.title);
        if(!clean)return fail("INVALID_TITLE");
        const bucket=next.buckets.find(b=>b.id===target.id);
        if(bucket.title===clean)return fail("NO_CHANGE");
        bucket.title=clean;
    } else if(request.action==="deleteBucket") {
        if(!keys(request,"action,confirmed,expectedRevision,id"))return fail("INVALID_REQUEST");
        if(!target||target.kind!=="bucket")return fail("UNKNOWN_BUCKET");
        if(request.confirmed!==true)return fail("CONFIRM_REQUIRED");
        if(before.rows.some(r=>r.parentId===target.id))return fail("CHILDREN_PRESENT");
        next.buckets=next.buckets.filter(b=>b.id!==target.id);
        next.placements=next.placements.filter(p=>p.id!==target.id);
        children(target.projectId,target.parentId).forEach((p,i)=>p.position=i);
    } else if(request.action==="addFirstSubtask") {
        if(!keys(request,"action,confirmed,expectedRevision,id,nowMs,title"))return fail("INVALID_REQUEST");
        if(!target||target.kind!=="task")return fail("UNKNOWN_TASK");
        if(request.confirmed!==true)return fail("CONFIRM_REQUIRED");
        if(before.rows.some(r=>r.parentId===target.id))return fail("ALREADY_GROUP");
        const created=legacy.create(next.document,request.title,request.nowMs);
        if(!created.ok)return fail(created.reason);
        next.document=created.document;
        const id=next.document.tasks[next.document.tasks.length-1].id;
        if(target.projectId!==null) {
            const assigned=legacy.assignProject(next.document,id,target.projectId,request.nowMs);
            if(!assigned.ok)return fail(assigned.reason);
            next.document=assigned.document;
        }
        // Preserve original parent record and stored completion. Derived group
        // completion now comes solely from its new, initially open child.
        if(!insert(id,target.projectId,target.id,0))return fail("INVALID_POSITION");
    } else if(request.action==="detachLastSubtask") {
        if(!keys(request,"action,confirmed,expectedRevision,id,nowMs,parentDone"))return fail("INVALID_REQUEST");
        if(!target||target.kind!=="task")return fail("UNKNOWN_TASK");
        if(request.confirmed!==true||typeof request.parentDone!=="boolean")return fail("CONFIRM_REQUIRED");
        const parent=row(target.parentId);
        if(!parent||parent.kind!=="task"||before.rows.filter(r=>r.parentId===parent.id).length!==1)return fail("NOT_LAST_SUBTASK");
        const record=next.document.tasks.find(t=>t.id===parent.id);
        if(!Number.isSafeInteger(request.nowMs)||request.nowMs<record.updatedAtMs)return fail("INVALID_TIME");
        if(record.done!==request.parentDone) {
            const updated=legacy.update(next.document,parent.id,"done",request.parentDone,request.nowMs,false);
            if(!updated.ok)return fail(updated.reason);
            next.document=updated.document;
        }
        // Promote immediately after former parent, not to an arbitrary root.
        next.placements=next.placements.filter(p=>p.id!==target.id);
        if(!insert(target.id,parent.projectId,parent.parentId,parent.position+1))return fail("INVALID_POSITION");
    } else return fail("INVALID_ACTION");
    next.revision++;
    const after=project(next,legacy);
    if(!after.ok)return after;
    return {ok:true,writeReady:false,candidate:next,projection:after};
}
module.exports={mutate};
