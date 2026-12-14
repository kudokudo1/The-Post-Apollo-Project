"use strict";
// Test-only candidate; no persistent sidecar or live writer.
const fail=reason=>({ok:false,reason,writeReady:false});
const keys=(x,k)=>x && typeof x==="object" && !Array.isArray(x) && Object.keys(x).sort().join(",")===k;
const clone=x=>JSON.parse(JSON.stringify(x));
function project(s,legacy) {
    if(!keys(s,"buckets,document,nextBucketId,placements,revision") ||
        !Number.isSafeInteger(s.revision)||s.revision<0 ||
        !Number.isSafeInteger(s.nextBucketId)||s.nextBucketId<1 ||
        !s.document||s.document.version!==3||!legacy.validate(s.document).ok ||
        !Array.isArray(s.buckets)||s.buckets.length>200 ||
        !Array.isArray(s.placements)) return fail("INVALID_STATE");
    const nodes=new Map(s.document.tasks.map(t=>[t.id,{...t,kind:"task"}]));
    const projects=new Set([null,...s.document.projects.map(p=>p.id)]);
    for(const b of s.buckets) {
        if(!keys(b,"id,projectId,title")||typeof b.id!=="string"||
            !/^b[1-9][0-9]*$/.test(b.id)||!Number.isSafeInteger(Number(b.id.slice(1)))||
            Number(b.id.slice(1))>=s.nextBucketId||nodes.has(b.id)||
            !projects.has(b.projectId)||typeof b.title!=="string"||
            !b.title.trim()||b.title!==b.title.trim()||b.title.length>160)
            return fail("INVALID_BUCKET");
        nodes.set(b.id,{...b,kind:"bucket"});
    }
    if(s.placements.length!==nodes.size) return fail("PLACEMENT_COUNT");
    const placement=new Map(),siblings=new Map();
    const groupKey=(projectId,parentId)=>JSON.stringify([projectId,parentId]);
    for(const p of s.placements) {
        if(!keys(p,"id,parentId,position")||!nodes.has(p.id)||placement.has(p.id)||
            !Number.isSafeInteger(p.position)||p.position<0) return fail("INVALID_PLACEMENT");
        const n=nodes.get(p.id),parent=nodes.get(p.parentId);
        if(p.parentId!==null) {
            if(!parent) return fail("UNKNOWN_PARENT");
            if(parent.projectId!==n.projectId) return fail("CROSS_PROJECT");
            if(n.kind==="bucket"&&parent.kind==="task") return fail("BUCKET_UNDER_TASK");
        }
        placement.set(p.id,p);
        const key=groupKey(n.projectId,p.parentId);
        if(!siblings.has(key)) siblings.set(key,[]);
        siblings.get(key).push(p);
    }
    for(const list of siblings.values()) {
        list.sort((a,b)=>a.position-b.position);
        if(list.some((p,i)=>p.position!==i)) return fail("INVALID_ORDER");
    }
    for(const id of nodes.keys()) {
        let cursor=id,depth=0;const seen=new Set();
        while(cursor!==null) {
            if(seen.has(cursor)) return fail("CYCLE");
            seen.add(cursor);cursor=placement.get(cursor).parentId;
            if(cursor!==null&&++depth>8) return fail("DEPTH_LIMIT");
        }
    }
    const progress=(done,total)=>({done,total,percent:total?done*100/total:null,complete:total>0&&done===total});
    const rows=[];
    function visit(p,depth) {
        const n=nodes.get(p.id),children=siblings.get(groupKey(n.projectId,n.id))||[];
        const row={id:n.id,kind:n.kind,projectId:n.projectId,parentId:p.parentId,position:p.position,depth,progress:null};
        rows.push(row);
        let done=0,total=0;
        if(n.kind==="task"&&!children.length) {total=1;done=n.done?1:0;}
        for(const child of children) {const c=visit(child,depth+1);done+=c.done;total+=c.total;}
        row.progress=progress(done,total);return row.progress;
    }
    let done=0,total=0;const summaries=[];
    for(const pid of projects) {
        let d=0,t=0;
        for(const p of siblings.get(groupKey(pid,null))||[]) {const c=visit(p,0);d+=c.done;t+=c.total;}
        summaries.push({id:pid,...progress(d,t)});done+=d;total+=t;
    }
    return {ok:true,writeReady:false,rows,projects:summaries,overall:progress(done,total)};
}
function move(s,request,legacy) {
    const before=project(s,legacy);if(!before.ok)return before;
    if(!keys(request,"expectedRevision,id,parentId,position")||request.expectedRevision!==s.revision)
        return fail("STALE_OR_INVALID_REQUEST");
    if(s.revision===Number.MAX_SAFE_INTEGER)return fail("REVISION_EXHAUSTED");
    const row=before.rows.find(r=>r.id===request.id);
    if(!row)return fail("UNKNOWN_NODE");
    const parent=before.rows.find(r=>r.id===request.parentId);
    if(request.parentId!==null&&!parent)return fail("UNKNOWN_PARENT");
    if(parent&&parent.projectId!==row.projectId)return fail("CROSS_PROJECT");
    if(parent&&row.kind==="bucket"&&parent.kind==="task")return fail("BUCKET_UNDER_TASK");
    if(parent&&parent.id===row.id)return fail("CYCLE");
    const oldParent=before.rows.find(r=>r.id===row.parentId);
    if(request.parentId!==row.parentId) {
        if(parent&&parent.kind==="task"&&!before.rows.some(r=>r.parentId===parent.id))
            return fail("GROUP_CONVERSION_REVIEW");
        if(oldParent&&oldParent.kind==="task"&&before.rows.filter(r=>r.parentId===oldParent.id).length===1)
            return fail("LAST_CHILD_REVIEW");
    }
    const next=clone(s),target=next.placements.find(p=>p.id===row.id);
    const ids=new Set(before.rows.filter(r=>r.projectId===row.projectId).map(r=>r.id));
    const list=pid=>next.placements.filter(p=>ids.has(p.id)&&p.id!==row.id&&p.parentId===pid).sort((a,b)=>a.position-b.position);
    const dest=list(request.parentId);
    if(!Number.isSafeInteger(request.position)||request.position<0||request.position>dest.length)return fail("INVALID_POSITION");
    if(row.parentId===request.parentId&&row.position===request.position)return fail("NO_CHANGE");
    if(row.parentId!==request.parentId)list(row.parentId).forEach((p,i)=>p.position=i);
    target.parentId=request.parentId;dest.splice(request.position,0,target);dest.forEach((p,i)=>p.position=i);
    next.revision++;
    const after=project(next,legacy);if(!after.ok)return after;
    return {ok:true,writeReady:false,candidate:next,projection:after};
}
module.exports={project,move};
