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
        canDelete:children.length === 0 && !lastChild}
}
function build(rows, revision, context, action, title, confirmed) {
    const current = context && view(rows,revision,context.id)
    if (!current || JSON.stringify(current) !== JSON.stringify(context))
        return {ok:false,reason:"STALE_CONTEXT"}
    const clean = typeof title === "string" ? title.trim() : ""
    if (["createBucket","create","renameBucket"].indexOf(action)>=0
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
    } else if (action === "delete" && current.canDelete) {
        if (confirmed !== true) return {ok:false,reason:"CONFIRM_DELETE"}
        request={action:current.kind==="bucket"?"deleteBucket":"delete",id:current.id,confirmed:true}
    } else return {ok:false,reason:"ACTION_UNAVAILABLE"}
    return {ok:true,writeReady:false,revision:revision,request:request}
}
