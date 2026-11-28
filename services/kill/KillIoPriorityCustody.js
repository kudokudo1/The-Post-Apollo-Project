// Exact Linux I/O priority values; NONE is not BEST EFFORT 4.
function raw(n) {
    return Number.isInteger(n)&&(n===0||(n>=16384&&n<=16391)||n===24576);
}
function snapshot(s) {
    return !!s&&raw(s.raw)&&Number.isSafeInteger(s.uid)&&s.uid>0;
}
function equal(a,b) { return snapshot(a)&&snapshot(b)&&a.raw===b.raw&&a.uid===b.uid; }
function request(record,operation,target) {
    if (!record||!snapshot(record.current)||!raw(record.original)||!raw(target)
        ||(record.state!=="observed"&&record.state!=="managed")
        ||target===record.current.raw
        ||(operation!=="apply"&&operation!=="restore")
        ||(operation==="apply"&&target===0)
        ||(operation==="restore"&&(record.state!=="managed"||target!==record.original))) return null;
    return {operation:operation,original:record.original,expected:record.current.raw,
        target:target,expectedSnapshot:Object.assign({},record.current)};
}
function unavailable(prior,uncertain) {
    return {state:uncertain||(prior&&(prior.state==="managed"||prior.state==="unknown"))
        ?"unknown":"unavailable",original:prior?prior.original:null,current:prior?prior.current:null};
}
function consume(prior,req,body) {
    const capture=req.operation==="capture";
    let result;
    try {
        if (typeof body!=="string"||body.length>32768) return unavailable(prior,!capture);
        result=JSON.parse(body);
    } catch(error) { return unavailable(prior,!capture); }
    if (!result||result.schema!=="post-apollo-kill-io-priority-v1"
        ||result.serial!==req.serial||result.pid!==req.pid||result.startTicks!==req.startTicks
        ||result.comm!==req.comm||result.operation!==req.operation)
        return unavailable(prior,!capture);
    if (capture) {
        if (prior&&prior.state==="unknown") return prior;
        if (result.state==="unknown"||result.journalState==="unknown")
            return {state:"unknown",original:raw(result.original)?result.original:(prior?prior.original:null),
                current:prior?prior.current:null};
        if (result.state!=="observed"||result.attempted!==false||!snapshot(result.before)
            ||!raw(result.original)) return unavailable(prior,false);
        if (result.journalState==="managed") {
            if (result.original===result.before.raw||(prior&&prior.state==="managed"
                &&(prior.original!==result.original||!equal(prior.current,result.before))))
                return unavailable(prior,true);
            return {state:"managed",original:result.original,current:result.before};
        }
        if (result.journalState!=="fresh"||result.original!==result.before.raw
            ||(prior&&prior.state==="managed")) return unavailable(prior,true);
        return {state:"observed",original:result.original,current:result.before};
    }
    if (result.state==="refused"&&result.attempted===false) return unavailable(prior,false);
    if (!prior||!equal(prior.current,result.before)||!equal(req.expectedSnapshot,result.before)
        ||!snapshot(result.after)||result.after.raw!==req.target
        ||!equal(Object.assign({},result.before,{raw:req.target}),result.after)
        ||result.original!==prior.original||result.original!==req.original
        ||result.attempted!==true
        ||result.journalState!==(req.target===prior.original?"restored":"managed")
        ||result.state!==(req.operation==="restore"?"restored":"applied"))
        return unavailable(prior,true);
    return {state:req.target===prior.original?"observed":"managed",
        original:prior.original,current:result.after};
}
