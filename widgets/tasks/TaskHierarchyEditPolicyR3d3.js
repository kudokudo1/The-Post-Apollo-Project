.pragma library

// Request shaping only. No mutation, store access, or authority.
function view(rows, revision, id) {
    if (!Array.isArray(rows) || !Number.isSafeInteger(revision) || revision < 0)
        return null
    const row = rows.find(r => r.id === id)
    if (!row || (row.kind !== "task" && row.kind !== "bucket")) return null
    const children = rows.filter(r => r.parentId === id)
    const parent = rows.find(r => r.id === row.parentId)
    const lastChild = parent && parent.kind === "task"
        && rows.filter(r => r.parentId === parent.id).length === 1
    return {id:row.id, revision:revision, title:String(row.title || row.id),
        projectId:row.projectId, parentId:row.parentId, kind:row.kind,
        childCount:children.length, firstChild:row.kind === "task" && children.length === 0,
        canBucket:row.kind === "bucket" && row.depth < 8,
        canTask:row.depth < 8, canRename:row.kind === "bucket",
        canDelete:children.length === 0 && !lastChild,
        canRenameTask:row.kind === "task", canComplete:row.kind === "task" && children.length === 0,
        done:row.done === true, canDetach:!!lastChild,
        position:row.position, depth:row.depth}
}
// Destination picker exposes stable IDs, not ambiguous titles.
function destinations(rows, context) {
    if (!context) return []
    const descendants = new Set([context.id])
    for (const row of rows)
        if (descendants.has(row.parentId)) descendants.add(row.id)
    const allowed = rows.filter(r => r.projectId === context.projectId && !descendants.has(r.id)
        && (r.kind === "bucket" || (context.kind === "task" && rows.some(c=>c.parentId===r.id))))
    const parent = rows.find(r=>r.id===context.parentId)
    if (parent && parent.kind === "task" && rows.filter(r=>r.parentId===parent.id).length===1)
        return allowed.filter(r=>r.id===context.parentId).map(r=>({id:r.id,title:r.title||r.id}))
    return [{id:null,title:"PROJECT ROOT"}].concat(allowed.map(r=>({id:r.id,title:r.title||r.id})))
}
function build(rows, revision, context, action, title, confirmed, destination, parentDone) {
    const current = context && view(rows,revision,context.id)
    if (!current || JSON.stringify(current) !== JSON.stringify(context))
        return {ok:false,reason:"STALE_CONTEXT"}
    const clean = typeof title === "string" ? title.trim() : ""
    if (["createBucket","create","renameBucket","renameTask"].indexOf(action)>=0
            && (!clean || clean.length>160 || /[\x00-\x1f\x7f]/.test(clean)))
        return {ok:false,reason:"INVALID_TITLE"}
    let request
    if (action === "createBucket" && current.canBucket)
        request={action:action,projectId:current.projectId,parentId:current.id,
            position:current.childCount,title:clean}
    else if (action === "create" && current.canTask) {
        if (current.firstChild && confirmed !== true) return {ok:false,reason:"CONFIRM_FIRST_CHILD"}
        request={action:action,projectId:current.projectId,parentId:current.id,
            position:current.childCount,title:clean,confirmFirstChild:current.firstChild}
    } else if (action === "renameBucket" && current.canRename) {
        if (clean === current.title) return {ok:false,reason:"NO_CHANGE"}
        request={action:action,id:current.id,title:clean}
    } else if (action === "renameTask" && current.canRenameTask) {
        if (clean === current.title) return {ok:false,reason:"NO_CHANGE"}
        request={action:action,id:current.id,title:clean}
    } else if (action === "complete" && current.canComplete) {
        request={action:action,id:current.id,done:!current.done}
    } else if (action === "detachLastSubtask" && current.canDetach) {
        if (confirmed !== true || typeof parentDone !== "boolean")
            return {ok:false,reason:"CONFIRM_PARENT_STATE"}
        request={action:action,id:current.id,confirmed:true,parentDone:parentDone}
    } else if (action === "move" || action === "up" || action === "down") {
        const siblings = rows.filter(r=>r.projectId===current.projectId && r.parentId===current.parentId)
        let parentId=current.parentId, position
        if (action === "move") {
            if (!destinations(rows,current).some(d=>d.id===destination))
                return {ok:false,reason:"INVALID_DESTINATION"}
            parentId=destination
            position=rows.filter(r=>r.projectId===current.projectId && r.parentId===parentId && r.id!==current.id).length
        } else {
            position=current.position+(action==="up"?-1:1)
            if (!Number.isInteger(position)||position<0||position>=siblings.length)
                return {ok:false,reason:"INVALID_POSITION"}
        }
        if (parentId===current.parentId && position===current.position)
            return {ok:false,reason:"NO_CHANGE"}
        request={action:"move",id:current.id,parentId:parentId,position:position}
    } else if (action === "delete" && current.canDelete) {
        if (confirmed !== true) return {ok:false,reason:"CONFIRM_DELETE"}
        request={action:current.kind==="bucket"?"deleteBucket":"delete",id:current.id,confirmed:true}
    } else return {ok:false,reason:"ACTION_UNAVAILABLE"}
    return {ok:true,writeReady:false,revision:revision,request:request}
}
