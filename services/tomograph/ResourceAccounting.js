// Strict adapter for the owner's demand-only structural accounting contract.
function normalize(result) {
    if (!result || result.ownerId!=="kill-store" || result.resourceId!=="mini-history-bank")
        return {status:"unavailable",usage:null};
    if (result.status==="legacy-unaccounted" || result.status==="not-initialized")
        return {status:result.status,usage:null};
    const u=result.usage;
    if(result.status!=="observed" || !u || u.ownerId!==result.ownerId || u.resourceId!==result.resourceId)
        return {status:"unavailable",usage:null};
    const out={};
    for(const key of ["processRecords","discontinuousRecords","favoriteRecords","numericBuffers","observationBuffers","allocatedSlots","occupiedSlots","retainedObservationObjects"]){
        if(!Number.isSafeInteger(u[key]) || u[key]<0)return {status:"unavailable",usage:null};
        out[key]=u[key];
    }
    if(out.occupiedSlots>out.allocatedSlots || out.retainedObservationObjects>out.allocatedSlots || out.discontinuousRecords>out.processRecords)
        return {status:"unavailable",usage:null};
    out.heapBytes=null;
    return {status:"observed",usage:out};
}
function read(reader) {
    if(typeof reader!=="function")return {status:"unavailable",usage:null};
    try{return normalize(reader());}catch(error){return {status:"unavailable",usage:null};}
}
