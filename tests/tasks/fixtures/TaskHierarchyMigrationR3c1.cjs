"use strict";
const crypto=require("node:crypto");
const {project}=require("./TaskBucketsR3b2.cjs");
const fail=reason=>({ok:false,reason,writeReady:false});
const clone=x=>JSON.parse(JSON.stringify(x));
const sha=x=>crypto.createHash("sha256").update(x,"utf8").digest("hex");
const keys=(x,k)=>x && typeof x==="object" && !Array.isArray(x) && Object.keys(x).sort().join(",")===k;
const canonical=x=>JSON.stringify(x, null, 0);
// Reject duplicate decoded object keys before JSON.parse can discard them.
// Reuse the existing strict model parser's tokenizer; no independent parser.
function migrate(raw,legacy,strict) {
    if(typeof raw!=="string"||Buffer.byteLength(raw,"utf8")>1048576)return fail("INVALID_SOURCE");
    try{if(strict.hasDuplicateKeys(raw))return fail("DUPLICATE_OR_INVALID_JSON");}catch{return fail("DUPLICATE_OR_INVALID_JSON");}
    let source;
    try{source=JSON.parse(raw);}catch{return fail("INVALID_JSON");}
    if(!source||![1,2,3].includes(source.version))return fail("UNSUPPORTED_SOURCE");
    const v=source.version;
    if(!keys(source,v===3?"nextId,nextProjectId,projects,tasks,version":"nextId,tasks,version")||
        !Array.isArray(source.tasks))return fail("UNKNOWN_SOURCE_FIELDS");
    for(const t of source.tasks) {
        let allowed="createdAtMs,done,id,title,updatedAtMs";
        if(v===2)allowed="createdAtMs,description,done,dueDate,id,priority,title,updatedAtMs";
        if(v===3)allowed=t&&Object.hasOwn(t,"noteOrigin")?
            "createdAtMs,description,done,dueDate,id,noteOrigin,priority,projectId,title,updatedAtMs":
            "createdAtMs,description,done,dueDate,id,priority,projectId,title,updatedAtMs";
        if(!keys(t,allowed))return fail("UNKNOWN_TASK_FIELDS");
        if(t.noteOrigin!==undefined&&!keys(t.noteOrigin,"noteId,occurrence,title"))return fail("UNKNOWN_ORIGIN_FIELDS");
    }
    if(v===3&&(!Array.isArray(source.projects)||source.projects.some(p=>!keys(p,"createdAtMs,id,name,updatedAtMs"))))
        return fail("UNKNOWN_PROJECT_FIELDS");
    const parsed=legacy.parse(raw);
    if(!parsed.ok)return fail(parsed.reason);
    const doc=clone(parsed.document),counts=new Map();
    const placements=doc.tasks.map(t=>{
        const position=counts.get(t.projectId)||0;counts.set(t.projectId,position+1);
        return {id:t.id,parentId:null,position};
    });
    const state={revision:0,nextBucketId:1,document:doc,buckets:[],placements};
    if(!project(state,legacy).ok)return fail("INVALID_CANDIDATE");
    const envelope={format:"tasks-hierarchy-rehearsal",version:1,sourceDigest:sha(raw),state};
    return {ok:true,writeReady:false,migrationPerformed:false,envelope,sourceVersion:v};
}
function encode(envelope,legacy) {
    if(!keys(envelope,"format,sourceDigest,state,version")||
        envelope.format!=="tasks-hierarchy-rehearsal"||envelope.version!==1||
        typeof envelope.sourceDigest!=="string"||!(/^[0-9a-f]{64}$/).test(envelope.sourceDigest))
        return fail("INVALID_ENVELOPE");
    const s=envelope.state;
    if(!project(s,legacy).ok)return fail("INVALID_CANDIDATE");
    // The live v3 validator is permissive about unknown fields. Require exact
    // normalized record shape, including noteOrigin, before serialization.
    const normalized=clone(legacy.clone(s.document));
    const stable=x=>Array.isArray(x)?x.map(stable):x&&typeof x==="object"?
        Object.fromEntries(Object.keys(x).sort().map(k=>[k,stable(x[k])])):x;
    if(canonical(stable(normalized))!==canonical(stable(s.document)))return fail("UNKNOWN_RECORD_FIELDS");
    if(s.buckets.some(b=>!legacy.validTitle(b.title)))return fail("INVALID_BUCKET_TITLE");
    const payload=canonical(envelope);
    if(Buffer.byteLength(payload,"utf8")>2097152)return fail("CAPACITY");
    return {ok:true,writeReady:false,raw:canonical({digest:sha(payload),payload})};
}
function decode(raw,legacy,strict) {
    if(typeof raw!=="string"||Buffer.byteLength(raw,"utf8")>4194304)return fail("INVALID_SERIALIZED");
    try{if(strict.hasDuplicateKeys(raw))return fail("DUPLICATE_OR_INVALID_JSON");}catch{return fail("DUPLICATE_OR_INVALID_JSON");}
    let wrapper,env;
    try{wrapper=JSON.parse(raw);}catch{return fail("INVALID_JSON");}
    if(!keys(wrapper,"digest,payload")||typeof wrapper.payload!=="string"||
        wrapper.digest!==sha(wrapper.payload))return fail("DIGEST_MISMATCH");
    try{if(strict.hasDuplicateKeys(wrapper.payload))return fail("DUPLICATE_OR_INVALID_JSON");}catch{return fail("DUPLICATE_OR_INVALID_JSON");}
    try{env=JSON.parse(wrapper.payload);}catch{return fail("INVALID_JSON");}
    const verified=encode(env,legacy);
    if(!verified.ok)return verified;
    if(verified.raw!==raw)return fail("NONCANONICAL_ENCODING");
    return {ok:true,writeReady:false,envelope:env};
}
// Rollback is deliberately baseline-only: once hierarchy or data changes,
// old bytes cannot safely replace the newer authority.
function rollback(envelope,originalRaw,legacy,strict) {
    const baseline=migrate(originalRaw,legacy,strict);
    if(!baseline.ok)return baseline;
    if(!encode(envelope,legacy).ok)return fail("INVALID_ENVELOPE");
    if(envelope.sourceDigest!==baseline.envelope.sourceDigest)return fail("SOURCE_MISMATCH");
    if(canonical(envelope)!==canonical(baseline.envelope))return fail("CHANGED_CANDIDATE_REVIEW");
    return {ok:true,writeReady:false,rollbackPerformed:false,originalRaw};
}
module.exports={migrate,encode,decode,rollback};
