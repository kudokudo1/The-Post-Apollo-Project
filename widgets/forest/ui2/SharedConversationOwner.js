.import "ConversationViewLease.js" as Lease
.import "SharedConversationProjection.js" as Projection
.import "../../ForestLocalRequestOwner.js" as Request

// Held composition candidate. Only the mounting owner supplies the binding,
// recipient verifier, original host and authoritative current draft revision.
// Client-facing methods do not expose transport or raw request owner.
function createOwner(host, binding, verifyRecipient, currentDraftRevision, development=false) {
    const fixed=Object.freeze(Object.assign({},binding));
    const guard=Lease.createViewLeaseGuard(fixed);
    let projection=Projection.createProjection(undefined,development === true);
    let request=Request.createLocalRequestOwner();
    const clients=new Map();
    let epoch=1; // development re-arms only after known success within the session budget
    let closed=false, started=false;
    let stoppedEpoch=null;
    function verified(view) {
        try { return verifyRecipient(view,fixed)===true; } catch (_) { return false; }
    }
    function subscribe(view) {
        if(closed || !verified(view))return null;
        const sub=guard.subscribe(view,fixed,true);
        if(sub)clients.set(sub,view);
        return sub;
    }
    function live(sub) {
        return !closed && clients.has(sub) && guard.permitsObservation(sub,fixed)
            && verified(clients.get(sub));
    }
    function detach(sub) {
        if(!clients.has(sub))return false;
        clients.delete(sub);return guard.detach(sub);
    }
    function acquire(sub) {return live(sub)?guard.acquireInput(sub,fixed):null;}
    function permits(token) {
        return !!token && live(token.subscription) && guard.permitsInput(token,fixed);
    }
    // Independent current input custody, not operation readiness.
    function verifyLease(sub,token) {
        return !!token && token.subscription===sub && permits(token);
    }
    function verifyDraft(sub,token,revision) {
        if(!verifyLease(sub,token))return false;
        try {return guard.permitsDraft(token,fixed,revision,currentDraftRevision(clients.get(sub)));}
        catch(_){return false;}
    }
    function transfer(token,sub) {
        if(!permits(token))return null;
        if(!live(sub)){guard.revokeInput(token);return null;}
        return guard.transferInput(token,sub,fixed);
    }
    function read(sub,token) {
        if(!live(sub))return null;
        const result=projection.snapshot(), state=request.state();
        return {rows:result.rows,state:state,
            canSubmit:permits(token)&&token.subscription===sub&&state.canSubmit,
            canStop:permits(token)&&token.subscription===sub&&state.canStop};
    }
    function start() {
        if(closed||started)return false;
        started=true;return request.observe(host,epoch,fixed.model,projection);
    }
    function submit(token,draft,revision) {
        if(!permits(token))return false;
        let current;
        try {current=currentDraftRevision(clients.get(token.subscription));}catch(_){return false;}
        if(!guard.permitsDraft(token,fixed,revision,current))return false;
        return request.submit(fixed.model,draft,epoch);
    }
    function stop(token){
        if(!permits(token))return false;
        // An explicit STOP closes this development conversation even when
        // the provider completion wins the race. Preserve that completion,
        // but never arm a new epoch behind a requested stop.
        if(development===true && request.state().canStop)stoppedEpoch=epoch;
        return request.stop();
    }
    function end(token){
        if(!permits(token))return false;
        closed=true;guard.close();clients.clear();request.withdraw();return true;
    }
    // Transport events belong to the mounting owner, not the client facade.
    const transport={
        observed:function(h,e,result){return !closed&&request.observed(h,e,result);},
        submissionFinished:function(h,e,result){return !closed&&request.submissionFinished(h,e,result);},
        attachmentFinished:function(h,e,c,result){return !closed&&request.attachmentFinished(h,e,c,result);},
        cancellationFinished:function(h,e,result){return !closed&&request.cancellationFinished(h,e,result);},
        stopFinished:function(h,e,c,result){return !closed&&request.stopFinished(h,e,c,result);},
        fault:function(h,e,c){return !closed&&request.fault(h,e,c);},
        receive:function(h,e,c,s){
            if(closed||h!==host||!request.receive(e,c,s))return false;
            if(development===true && e===epoch && e<4 && stoppedEpoch!==e && s.status==="DEVELOPMENT_COMPLETE"
                    && request.state().status==="DEVELOPMENT_COMPLETE"){
                const prior=projection.snapshot().rows;
                // Reserve a full-size next input under the B2 total budget.
                const bytes=prior.reduce((n,r)=>n+encodeURIComponent(r.body)
                    .replace(/%[0-9a-fA-F]{2}|[^%]/g,"x").length,0);
                if(bytes>12288)return true;
                const original=request;
                Qt.callLater(function(){
                    if(closed||request!==original||epoch!==e||stoppedEpoch===e)return;
                    projection=Projection.createProjection(prior,true);
                    request=Request.createLocalRequestOwner();
                    epoch=e+1;
                    if(!request.observe(host,epoch,fixed.model,projection))host.end();
                });
            }
            return true;
        }
    };
    return {start:start,transport:transport,client:{subscribe:subscribe,detach:detach,
        acquire:acquire,transfer:transfer,read:read,verifyLease:verifyLease,verifyDraft:verifyDraft,submit:submit,stop:stop,end:end}};
}
