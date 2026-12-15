.pragma library
// Local shell request mechanics, NOT authorization or a remote API.
function exact(obj, keys) {
    return obj && typeof obj === "object" && !Array.isArray(obj)
        && Object.keys(obj).length === keys.length
        && keys.every(k => Object.prototype.hasOwnProperty.call(obj,k));
}
function scopeFor(client) {
    return client === "rules-reader" ? "rules" : client === "soul-reader" ? "soul" : "";
}
function identity(p, scope, ext) {
    return exact(p,["id","revision","blob"])
        && typeof p.id === "string" && p.id.length <= 240
        && /^Meta-Apollo-Logos(?:-Syntagma|-How-I-Think)?\/(?:[A-Za-z0-9_-][A-Za-z0-9_.-]*\/)*[A-Za-z0-9_-][A-Za-z0-9_.-]*\.(?:md|svg)$/.test(p.id)
        && p.id.endsWith(ext)
        && p.id.startsWith("Meta-Apollo-Logos-Syntagma/") === (scope === "rules")
        && typeof p.revision === "string" && /^[0-9a-f]{40}$/.test(p.revision)
        && typeof p.blob === "string" && /^[0-9a-f]{40}$/.test(p.blob);
}
function command(client, op, p, root) {
    const scope = scopeFor(client);
    if (!scope || typeof root !== "string") return null;
    if (op === "list" && exact(p,[])) return ["list"];
    if (op === "assets" && exact(p,[])) return ["assets","--scope",scope];
    if (!root.startsWith("/") || /[\x00-\x1f\x7f]/.test(root)) return null;
    const prefix = ["--snapshot",root,"--scope",scope];
    if (op === "read" && identity(p,scope,".md")) return ["read-exact"].concat(prefix,[p.id,p.revision,p.blob]);
    if (op === "asset" && identity(p,scope,".svg")) return ["asset"].concat(prefix,[p.id,p.revision,p.blob]);
    if (op === "search" && exact(p,["query"]) && typeof p.query === "string"
            && p.query.length <= 120 && p.query.trim() && !/[\x00-\x1f\x7f]/.test(p.query))
        return ["search"].concat(prefix,["--query="+p.query.trim()]);
    return null;
}
function begin(id, client, op) {
    return {id:id,client:client,op:op,stdout:false,stderr:false,exit:false,code:-1,normal:false,cancel:""};
}
function event(s,id,kind,value) {
    if (!s || s.id !== id || !["stdout","stderr","exit"].includes(kind) || s[kind]) return s;
    const next = Object.assign({},s);
    next[kind]=true;
    if (kind === "exit") {
        next.code = Number.isInteger(value.code) ? value.code : -1;
        next.normal = value.normal === true;
    }
    return next;
}
function cancel(s,client,id,reason) {
    if (!s || s.client !== client || s.id !== id || s.cancel || !["CANCELLED","TIMED_OUT"].includes(reason)) return s;
    return Object.assign({},s,{cancel:reason});
}
function ready(s) { return !!s && s.stdout && s.stderr && s.exit; }
function outcome(s) {
    if (!ready(s)) return "PENDING";
    return s.cancel || (s.code === 0 && s.normal ? "READY" : "FAILED");
}
function byteCount(text) {
    let n=0;
    for (let i=0;i<text.length;i++) {
        const c=text.charCodeAt(i);
        if(c<128)n++;
        else if(c<2048)n+=2;
        else if(c>=0xd800&&c<=0xdbff&&i+1<text.length&&text.charCodeAt(i+1)>=0xdc00&&text.charCodeAt(i+1)<=0xdfff){n+=4;i++;}
        else n+=3;
    }
    return n;
}
function validate(client,op,p,text) {
    if(typeof text!=="string" || text.length>2097152 || byteCount(text)>2097152) return null;
    if(op==="read") return {body:text};
    const scope=scopeFor(client);
    let v;
    try{v=JSON.parse(text);}catch(e){return null;}
    if(op==="list"||op==="assets"){
        const ext=op==="list"?".md":".svg", kind=op==="list"?"document":"asset";
        if(!Array.isArray(v)||v.length>64)return null;
        const seen=new Set();
        for(const row of v){
            if(!row||row.kind!==kind||typeof row.path!=="string"||typeof row.classification!=="string"
                ||typeof row.id!=="string"||row.id.split("/").slice(1).join("/")!==row.path
                ||!identity({id:row.id,revision:row.revision,blob:row.blob},row.id.startsWith("Meta-Apollo-Logos-Syntagma/")?"rules":"soul",ext)
                ||seen.has(row.id))return null;
            seen.add(row.id);
            if(op==="assets"&&(row.classification!=="presentation"||row.id.startsWith("Meta-Apollo-Logos-Syntagma/")!==(scope==="rules")))return null;
            if(op==="list"&&((row.classification==="shared-rules-source")!==row.id.startsWith("Meta-Apollo-Logos-Syntagma/")))return null;
        }
        return {rows:op==="list"?v.filter(row=>(row.classification==="shared-rules-source")===(scope==="rules")):v};
    }
    if(op==="search"){
        if(!v||v.kind!=="knowledge-search-v1"||v.scope!==scope||v.query!==p.query.trim()
            ||!Array.isArray(v.results)||v.results.length>100||typeof v.truncated!=="boolean"
            ||!Number.isInteger(v.verifiedDocuments)||v.verifiedDocuments<0||v.verifiedDocuments>64)return null;
        if(!v.results.every(row=>row&&identity({id:row.id,revision:row.revision,blob:"0".repeat(40)},scope,".md")
            &&Number.isInteger(row.line)&&row.line>0&&row.line<=2097153&&typeof row.excerpt==="string"&&row.excerpt.length<=324))return null;
        return {search:v};
    }
    if(op==="asset"){
        if(!v||v.kind!=="knowledge-svg-v1"||v.id!==p.id||v.revision!==p.revision||v.blob!==p.blob
            ||!Number.isInteger(v.bytes)||v.bytes<1||v.bytes>65536
            ||!Number.isInteger(v.width)||v.width<1||v.width>2048
            ||!Number.isInteger(v.height)||v.height<1||v.height>2048
            ||typeof v.base64!=="string"||v.base64.length!==4*Math.ceil(v.bytes/3)
            ||!/^[A-Za-z0-9+/]+={0,2}$/.test(v.base64)
            ||(v.base64.endsWith("==")?2:v.base64.endsWith("=")?1:0)!==(3-v.bytes%3)%3)return null;
        return {asset:v};
    }
    return null;
}
