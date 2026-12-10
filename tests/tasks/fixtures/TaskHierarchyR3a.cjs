"use strict";
// R3a: disposable projection only. No production imports or persisted schema.
// Caller supplies the real legacy validator; hierarchy edges are proposed
// in-memory relationships, not a second record store.
function project(doc, edges, validate) {
    const fail = reason => ({ok:false, reason, writeReady:false});
    if (!doc || doc.version !== 3 || typeof validate !== "function" ||
        !validate(doc).ok) return fail("INVALID_BASELINE");
    if (!Array.isArray(edges) || edges.length > doc.tasks.length)
        return fail("INVALID_EDGES");
    const tasks = new Map(doc.tasks.map(t => [t.id,t]));
    const parents = new Map();
    const children = new Map(doc.tasks.map(t => [t.id,[]]));
    for (const edge of edges) {
        if (!edge || Object.keys(edge).sort().join(",") !== "childId,parentId" ||
            !tasks.has(edge.childId) || !tasks.has(edge.parentId))
            return fail("UNKNOWN_OR_INVALID_EDGE");
        if (parents.has(edge.childId)) return fail("MULTIPLE_PARENTS");
        if (edge.childId === edge.parentId) return fail("CYCLE");
        if (tasks.get(edge.childId).projectId !== tasks.get(edge.parentId).projectId)
            return fail("CROSS_PROJECT");
        parents.set(edge.childId,edge.parentId);
        children.get(edge.parentId).push(edge.childId);
    }
    // Validate every path, including components without any root.
    for (const id of tasks.keys()) {
        const seen = new Set([id]);
        let cursor = id, depth = 0;
        while (parents.has(cursor)) {
            cursor = parents.get(cursor);
            if (seen.has(cursor)) return fail("CYCLE");
            seen.add(cursor);
            depth++;
            if (depth > 8) return fail("DEPTH_LIMIT");
        }
    }
    const progress = (done,total) => ({
        done,total,percent:total ? 100*done/total : null,
        complete:total > 0 && done === total
    });
    const rows = [];
    function visit(id,depth) {
        const task = tasks.get(id), descendants = children.get(id);
        const row = {id,parentId:parents.get(id) || null,
            projectId:task.projectId,depth,storedDone:task.done,
            kind:descendants.length ? "group" : "leaf",progress:null};
        rows.push(row);
        let done = 0,total = 0;
        if (!descendants.length) { total=1; done=task.done ? 1 : 0; }
        else for (const child of descendants) {
            const count=visit(child,depth+1);
            done+=count.done; total+=count.total;
        }
        row.progress=progress(done,total);
        return row.progress;
    }
    let done=0,total=0;
    const groups=new Map([null,...doc.projects.map(p=>p.id)]
        .map(id=>[id,{done:0,total:0}]));
    for (const id of tasks.keys()) {
        if (parents.has(id)) continue;
        const count=visit(id,0), group=groups.get(tasks.get(id).projectId);
        group.done+=count.done; group.total+=count.total;
        done+=count.done; total+=count.total;
    }
    return {ok:true,writeReady:false,rows,overall:progress(done,total),
        projects:Array.from(groups,([id,count])=>({id,...progress(count.done,count.total)}))};
}
module.exports={project};
