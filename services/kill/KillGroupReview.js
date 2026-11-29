// Correlated group review: strict exact values, no UI-side authority inference.
function equal(a,b) {
    if (a===b) return true;
    if (!a||!b||typeof a!=="object"||typeof b!=="object"||Array.isArray(a)!==Array.isArray(b)) return false;
    const ak=Object.keys(a),bk=Object.keys(b);
    return ak.length===bk.length&&ak.every(k=>Object.prototype.hasOwnProperty.call(b,k)&&equal(a[k],b[k]));
}
function integer(n,min,max) { return Number.isSafeInteger(n)&&n>=min&&n<=max; }
function identity(t) {
    return !!t&&integer(t.pid,2,2147483647)&&integer(t.startTicks,1,Number.MAX_SAFE_INTEGER)
        &&typeof t.comm==="string"&&t.comm.length>0&&t.comm.length<=64
        &&!/\x00|[\r\n]/.test(t.comm);
}
function token(v,min) { return v==="max"||integer(v,min,Number.MAX_SAFE_INTEGER); }
function device(v) {
    return typeof v==="string"&&/^[1-9][0-9]{0,6}:(0|[1-9][0-9]{0,6})$/.test(v)
        &&v.split(":").every(n=>Number(n)<1048576);
}
function control(c) {
    return !!c&&(["cpu","swap","tasks"].includes(c.kind)&&c.device===null
        ||c.kind==="io"&&device(c.device));
}
function evidence(c,v) {
    if (!v||typeof v!=="object") return false;
    if (c.kind==="cpu") return token(v.quota,1000)&&integer(v.periodUs,1000,1000000);
    if (c.kind!=="io") return token(v.value,0)&&v.deviceWitness===null;
    const w=v.deviceWitness;
    return !!w&&typeof w.path==="string"&&w.path.startsWith("/sys/devices/")
        &&typeof w.diskseq==="string"&&/^[1-9][0-9]{0,18}$/.test(w.diskseq)
        &&!!v.value&&Object.keys(v.value).length===4
        &&["rbps","wbps","riops","wiops"].every(k=>token(v.value[k],1));
}
function validPlan(p,req) {
    if (!p||!identity(p.target)||!equal(p.target,{pid:req.pid,startTicks:req.startTicks,comm:req.comm})
        ||!control(p.control)||p.control.kind!==req.kind||p.control.device!==req.device
        ||p.operation!==req.change||!["apply","restore"].includes(p.operation)
        ||![p.original,p.current,p.requested].every(v=>evidence(p.control,v))
        ||equal(p.current,p.requested)) return false;
    const s=p.scope;
    if (!s||typeof s.path!=="string"||!s.path.startsWith("/")||s.path.length>4096
        ||!integer(s.mountId,1,Number.MAX_SAFE_INTEGER)
        ||typeof s.device!=="string"||!/^[0-9]{1,20}$/.test(s.device)
        ||typeof s.inode!=="string"||!/^[0-9]{1,20}$/.test(s.inode)
        ||!Array.isArray(s.members)||s.members.length<1||s.members.length>16
        ||!s.members.every((m,i)=>identity(m)&&(i===0||m.pid>s.members[i-1].pid))
        ||!s.members.some(m=>equal(m,p.target))) return false;
    if (Object.prototype.hasOwnProperty.call(s,"manager")) {
        const m=s.manager;
        if (!m || Object.keys(m).length!==5 || m.route!=="user-systemd"
            || typeof m.bus!=="string" || !/^:[0-9]+[.][0-9]+$/.test(m.bus)
            || typeof m.object!=="string" || !/^\/org\/freedesktop\/systemd1\/unit\/[A-Za-z0-9_]+$/.test(m.object)
            || typeof m.unit!=="string" || m.unit.length>255 || !/^app-[A-Za-z0-9_.@-]+[.](scope|service)$/.test(m.unit)
            || !s.path.endsWith("/"+m.unit)
            || typeof m.invocation!=="string" || !/^[0-9a-f]{32}$/.test(m.invocation)
            || m.invocation==="0".repeat(32)) return false;
    }
    if (s.manager && p.control.kind==="io" &&
        (!equal(p.current.deviceWitness,p.requested.deviceWitness)
        || ["riops","wiops"].some(k=>p.current.value[k]!==p.requested.value[k]))) return false;
    if (p.operation==="restore") return equal(p.requested,p.original)&&req.amount===null&&req.direction===null;
    const a=req.amount;
    if (p.control.kind==="cpu") return req.direction===null
        &&(a==="max"||integer(a,1000,p.current.periodUs*256))
        &&equal(p.requested,{quota:a,periodUs:p.current.periodUs});
    if (p.control.kind==="swap") return req.direction===null&&(a==="max"||integer(a,0,8192))
        &&equal(p.requested,{value:a==="max"?a:a*1048576,deviceWitness:null});
    if (p.control.kind==="tasks") return req.direction===null&&(a==="max"||integer(a,1,512))
        &&equal(p.requested,{value:a,deviceWitness:null});
    return ["read","write"].includes(req.direction)&&(a==="max"||integer(a,1,512))
        &&equal(p.requested,{value:Object.assign({},p.current.value,{[req.direction==="read"?"rbps":"wbps"]:a==="max"?a:a*1048576}),
            deviceWitness:p.current.deviceWitness});
}
function decode(req,raw) {
    try {
        if (typeof raw!=="string"||raw.length>32768) return null;
        const r=JSON.parse(raw);
        if (!r||r.schema!=="post-apollo-existing-group-transport-v1"||r.serial!==req.serial
            ||r.pid!==req.pid||r.startTicks!==req.startTicks||r.comm!==req.comm||r.operation!==req.operation) return null;
        if (req.operation==="review") return r.state==="reviewed"&&validPlan(r.plan,req)?r.plan:null;
        const p=req.plan;
        const expected=equal(p.requested,p.original)?"restored":"applied";
        return r.state===expected&&r.result&&r.result.state===expected
            &&equal(r.result.scope,p.scope)&&equal(r.result.original,p.original)
            &&equal(r.result.current,p.requested)?r.result:null;
    } catch(error) { return null; }
}
