// Affinity custody decoder. Same gate/transport as priority, distinct receipts.
function mask(v) {
    return Array.isArray(v) && v.length>0 && v.length<=256
        && v.every((n,i)=>Number.isSafeInteger(n)&&n>=0&&n<=1048575&&(i===0||n>v[i-1]));
}
function same(a,b) {
    return mask(a)&&mask(b)&&a.length===b.length&&a.every((n,i)=>n===b[i]);
}
function subset(a,b) { return mask(a)&&mask(b)&&a.every(n=>b.includes(n)); }
function snapshot(s) {
    return !!s&&mask(s.cpus)&&Number.isSafeInteger(s.uid)&&s.uid>0
        && typeof s.cgroup==="string"&&s.cgroup.length>0&&s.cgroup.length<=4096
        && typeof s.online==="string"&&s.online.length>0&&s.online.length<=4096;
}
function equal(a,b) {
    return snapshot(a)&&snapshot(b)&&same(a.cpus,b.cpus)&&a.uid===b.uid
        && a.cgroup===b.cgroup&&a.online===b.online;
}
function request(record,operation,target) {
    if (!record||!snapshot(record.current)||!subset(record.current.cpus,record.original)
        || !subset(target,record.original)||same(target,record.current.cpus)
        || (record.state!=="observed"&&record.state!=="managed")
        || (operation!=="apply"&&operation!=="restore")
        || (operation==="restore"&&(record.state!=="managed"||!same(target,record.original))))
        return null;
    return {operation:operation,original:record.original.slice(),target:target.slice(),
        expectedSnapshot:Object.assign({},record.current,{cpus:record.current.cpus.slice()})};
}
function unavailable(prior,uncertain) {
    return {state:uncertain||(prior&&(prior.state==="managed"||prior.state==="unknown"))
        ?"unknown":"unavailable",original:prior?prior.original:null,current:prior?prior.current:null};
}
function consume(prior,req,raw) {
    const capture=req.operation==="capture";
    let result;
    try {
        if (typeof raw!=="string"||raw.length>32768) return unavailable(prior,!capture);
        result=JSON.parse(raw);
    } catch(error) { return unavailable(prior,!capture); }
    if (!result||result.schema!=="post-apollo-kill-affinity-v1"
        ||result.serial!==req.serial||result.pid!==req.pid||result.startTicks!==req.startTicks
        ||result.comm!==req.comm||result.operation!==req.operation)
        return unavailable(prior,!capture);
    if (capture) {
        if (prior&&prior.state==="unknown") return prior;
        if (result.state==="unknown"||result.journalState==="unknown")
            return {state:"unknown",original:mask(result.original)?result.original:(prior?prior.original:null),
                current:prior?prior.current:null};
        if (result.state!=="observed"||result.attempted!==false||!snapshot(result.before)
            ||!subset(result.before.cpus,result.original)) return unavailable(prior,false);
        if (result.journalState==="managed") {
            if (same(result.original,result.before.cpus)||(prior&&prior.state==="managed"
                &&(!same(prior.original,result.original)||!equal(prior.current,result.before))))
                return unavailable(prior,true);
            return {state:"managed",original:result.original,current:result.before};
        }
        if (result.journalState!=="fresh"||!same(result.original,result.before.cpus)
            ||(prior&&prior.state==="managed")) return unavailable(prior,true);
        return {state:"observed",original:result.original,current:result.before};
    }
    if (result.state==="refused"&&result.attempted===false) return unavailable(prior,false);
    if (!prior||!equal(prior.current,result.before)||!equal(req.expectedSnapshot,result.before)
        ||!snapshot(result.after)||!same(result.after.cpus,req.target)
        ||!equal(Object.assign({},result.before,{cpus:req.target}),result.after)
        ||!same(result.original,prior.original)||!same(result.original,req.original)
        ||result.attempted!==true
        ||result.journalState!==(same(req.target,prior.original)?"restored":"managed")
        ||result.state!==(req.operation==="restore"?"restored":"applied"))
        return unavailable(prior,true);
    return {state:same(req.target,prior.original)?"observed":"managed",
        original:prior.original,current:result.after};
}
