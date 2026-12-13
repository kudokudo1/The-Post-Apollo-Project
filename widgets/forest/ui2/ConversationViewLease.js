// UI-only subscription and input custody. No dispatch, history, admission,
// operation epoch or process ownership. Construct once by the future owner.
// Binding must be independently authenticated by that owner.
function createViewLeaseGuard(binding) {
    const keys = ["ownerId","sessionId","treeKey","revision","model"];
    function valid(b) {
        return !!b && Object.keys(b).length === keys.length &&
            keys.every(k=>Object.prototype.hasOwnProperty.call(b,k)) &&
            keys.filter(k=>k!=="revision").every(k=>typeof b[k]==="string" &&
                b[k].length>0 && b[k].length<=256 && !b[k].includes("\u0000") && b[k].trim()===b[k]) &&
            Number.isSafeInteger(b.revision) && b.revision>=0;
    }
    const fixed = valid(binding) ? Object.freeze({...binding}) : null;
    const clients = new Map();
    let serial=0, lease=null, closed=false;
    function matches(b) { return !closed && fixed!==null && valid(b) && keys.every(k=>b[k]===fixed[k]); }
    function next() { return serial < Number.MAX_SAFE_INTEGER ? ++serial : null; }
    function live(sub) { return !closed && clients.has(sub); }
    function subscribe(viewRef, exactBinding, recipientVerified) {
        if (recipientVerified!==true || !matches(exactBinding) || !viewRef ||
                typeof viewRef!=="object" || clients.size>=2 ||
                [...clients.values()].some(v=>v===viewRef)) return null;
        const epoch=next(); if(epoch===null)return null;
        const sub=Object.freeze({epoch}); clients.set(sub,viewRef); return sub;
    }
    function detach(sub) {
        if (!live(sub)) return false;
        if(lease && lease.subscription===sub)lease=null;
        clients.delete(sub); return true;
    }
    function acquireInput(sub, exactBinding) {
        if (!live(sub) || !matches(exactBinding) || lease!==null) return null;
        const epoch=next(); if(epoch===null)return null;
        lease=Object.freeze({epoch,subscription:sub}); return lease;
    }
    function revokeInput(token) {
        if(!token || token!==lease)return false;
        lease=null; return true;
    }
    function transferInput(token, target, exactBinding) {
        if (!token || token!==lease) return null;
        // Even a failed transfer leaves controls held. Never restore old token.
        lease=null;
        return acquireInput(target,exactBinding);
    }
    function permitsInput(token, exactBinding) {
        return !!token && token===lease && live(token.subscription) && matches(exactBinding);
    }
    function permitsDraft(token, exactBinding, capturedRevision, currentRevision) {
        return permitsInput(token,exactBinding) && Number.isSafeInteger(capturedRevision) &&
            capturedRevision>=0 && capturedRevision===currentRevision;
    }
    function close() { closed=true; lease=null; clients.clear(); }
    return {subscribe,detach,acquireInput,revokeInput,transferInput,permitsInput,permitsDraft,close};
}
if(typeof module!=="undefined" && module.exports)module.exports={createViewLeaseGuard};
