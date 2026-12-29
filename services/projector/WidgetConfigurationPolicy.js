.pragma library

// Pure proposal contract. No QObjects, storage, IPC, timers, or writes.
// These inputs are not grants; a real enrolled owner must independently
// authenticate the target/session and recheck all fields at its write boundary.
function id(v) { return typeof v==="string" && /^[a-zA-Z0-9][a-zA-Z0-9._:-]{0,95}$/.test(v); }
function revision(v) { return Number.isSafeInteger(v) && v>=0; }
function copy(v) { return JSON.parse(JSON.stringify(v)); }
function exact(a,b) { return JSON.stringify(a)===JSON.stringify(b); }
function domain(d) {
    if(!d || typeof d!=="object") return null;
    if(d.type==="boolean") return {type:"boolean"};
    if(d.type==="enum" && Array.isArray(d.values) && d.values.length>0 && d.values.length<=128 &&
       d.values.every(id) && new Set(d.values).size===d.values.length)
        return {type:"enum",values:d.values.slice().sort()};
    // Integers are exact canonical ticks; no implicit scaling/conversion.
    if(d.type==="integer" && Number.isSafeInteger(d.min) && Number.isSafeInteger(d.max) &&
       Number.isSafeInteger(d.step) && d.min<=d.max && d.step>0 &&
       Number.isSafeInteger(d.max-d.min) && (d.max-d.min)%d.step===0)
        return {type:"integer",min:d.min,max:d.max,step:d.step};
    return null;
}
function validValue(d,v) {
    if(d.type==="boolean") return typeof v==="boolean";
    if(d.type==="enum") return d.values.includes(v);
    return Number.isSafeInteger(v) && v>=d.min && v<=d.max && (v-d.min)%d.step===0;
}
function capability(c,kind) {
    if(!c || !id(c.capabilityId) || !revision(c.capabilityRevision) ||
       !id(c.semanticId) || !revision(c.semanticVersion) || !id(c.unit) ||
       !id(c.adapterId) || c.available!==true || c.preview!==true ||
       c.apply!==true || (kind==="native-app" ? c.scope!=="ordinary-appearance-setting"
           : !["ordinary-surface-setting","ordinary-appearance-setting"].includes(c.scope))) return null;
    const d=domain(c.domain);
    if(!d) return null;
    return {capabilityId:c.capabilityId,capabilityRevision:c.capabilityRevision,
        semanticId:c.semanticId,semanticVersion:c.semanticVersion,unit:c.unit,domain:d,
        adapterId:c.adapterId,scope:c.scope};
}
function surfaceFamily(kind,family) {
    return kind==="widget" ? family==="quickshell-widget"
        : kind==="module" ? family==="quickshell-module"
        : kind==="native-app" && ["lunar-landing","pretty-kitty","gtk3","gtk4"].includes(family);
}
function surfaceKey(t) {return t.surfaceKind+":"+t.surfaceId;}
function target(t) {
    if(!t || !surfaceFamily(t.surfaceKind,t.adapterFamily) || !id(t.surfaceId) || !id(t.lifetime) || !id(t.ownerId) ||
       !revision(t.ownerRevision) || !Array.isArray(t.capabilities) ||
       t.capabilities.length>128) return null;
    if(t.capabilities.some(c=>!c || !id(c.capabilityId)) ||
       new Set(t.capabilities.map(c=>c.capabilityId)).size!==t.capabilities.length) return null;
    const caps=t.capabilities.map(c=>capability(c,t.surfaceKind)).filter(c=>c!==null);
    return {surfaceKind:t.surfaceKind,surfaceId:t.surfaceId,adapterFamily:t.adapterFamily,
            lifetime:t.lifetime,ownerId:t.ownerId,
            ownerRevision:t.ownerRevision,capabilities:caps};
}
function semantic(c) {
    return {semanticId:c.semanticId,semanticVersion:c.semanticVersion,unit:c.unit,domain:c.domain};
}
function matching(t,s) {
    const matches=t.capabilities.filter(c=>exact(semantic(c),s));
    return matches.length===1?matches[0]:null;
}
function begin(sessionId, route, targets) {
    if(!id(sessionId) || !["remote","cord"].includes(route) || !Array.isArray(targets) ||
       !targets.length || targets.length>32) return null;
    const ts=targets.map(target);
    if(ts.some(t=>!t) || new Set(ts.map(surfaceKey)).size!==ts.length ||
       new Set(ts.map(t=>t.lifetime)).size!==ts.length) return null;
    return {sessionId:sessionId,route:route,connected:true,targets:ts,staged:null};
}
function common(session) {
    if(!session || session.connected!==true) return [];
    return session.targets[0].capabilities.map(semantic)
        .filter(s=>session.targets.every(t=>matching(t,s)!==null));
}
function stage(session, s, value) {
    const found=common(session).filter(c=>exact(c,s));
    if(found.length!==1 || !validValue(found[0].domain,value)) return null;
    const next=copy(session);
    next.staged={semantic:copy(found[0]),value:value};
    return next;
}
// A current readback must match the original exact target and capability
// snapshots. This is preflight only; the real owner must repeat this check.
function applyIntent(session, currentTargets, requestId) {
    if(!session || !session.connected || !session.staged || !id(requestId) ||
       !Array.isArray(currentTargets)) return null;
    const now=begin(session.sessionId,session.route,currentTargets);
    if(!now || now.targets.length!==session.targets.length) return null;
    const s=session.staged.semantic;
    if(!common(session).some(x=>exact(x,s)) || !validValue(s.domain,session.staged.value)) return null;
    const requests=[];
    for(const old of session.targets) {
        const current=now.targets.find(t=>surfaceKey(t)===surfaceKey(old));
        const oldCap=matching(old,s), newCap=current?matching(current,s):null;
        if(!current || current.lifetime!==old.lifetime || current.ownerId!==old.ownerId ||
           current.adapterFamily!==old.adapterFamily ||
           current.ownerRevision!==old.ownerRevision || !oldCap || !exact(oldCap,newCap)) return null;
        requests.push({surfaceKind:old.surfaceKind,surfaceId:old.surfaceId,adapterFamily:old.adapterFamily,
                       lifetime:old.lifetime,ownerId:old.ownerId,
                       expectedRevision:old.ownerRevision,capability:copy(oldCap),
                       value:session.staged.value});
    }
    return {kind:"widget-config-apply-intent",sessionId:session.sessionId,requestId:requestId,requests:requests};
}
function disconnect(session) {
    return session?{sessionId:session.sessionId,route:session.route,connected:false,targets:[],staged:null}:null;
}
// Correlation of an owner-returned receipt is not verification of its authorship.
// The eventual owner transport must establish that independently.
function classify(intent, receipts) {
    if(!intent || intent.kind!=="widget-config-apply-intent" || !Array.isArray(receipts)) return [];
    return intent.requests.map(r=>{
        const matches=receipts.filter(x=>x && x.sessionId===intent.sessionId &&
            x.requestId===intent.requestId && x.surfaceKind===r.surfaceKind &&
            x.surfaceId===r.surfaceId && x.adapterFamily===r.adapterFamily &&
            x.ownerId===r.ownerId && x.lifetime===r.lifetime &&
            x.capabilityId===r.capability.capabilityId &&
            x.expectedRevision===r.expectedRevision);
        let outcome="unknown";
        if(matches.length===1) {
            const x=matches[0];
            if(x.outcome==="accepted" && revision(x.newRevision) &&
               x.newRevision>r.expectedRevision && x.value===r.value) outcome="accepted";
            else if(["refused","stale"].includes(x.outcome)) outcome=x.outcome;
        }
        return {surfaceKind:r.surfaceKind,surfaceId:r.surfaceId,outcome:outcome};
    });
}
