.pragma library
// Session counters at actual execution boundaries, not OS CPU or RSS.
function create() {
    return {admitted:0,settled:0,ready:0,failed:0,cancelled:0,timedOut:0,
        launchAttempts:0,acceptedStdoutBytes:0,timed:0,totalMs:0,maxMs:null,lastMs:null,clockRejects:0};
}
function settle(bank,status,bytes,start,end) {
    if (!["READY","FAILED","INVALID_RESPONSE","CANCELLED","TIMED_OUT"].includes(status)
        || !Number.isSafeInteger(bytes)||bytes<0||bank.settled>=bank.admitted) return false;
    bank.settled++;
    if(status==="READY"){bank.ready++;bank.acceptedStdoutBytes+=bytes;}
    else if(status==="CANCELLED")bank.cancelled++;
    else if(status==="TIMED_OUT")bank.timedOut++;
    else bank.failed++;
    const elapsed=end-start;
    if(!Number.isSafeInteger(start)||!Number.isSafeInteger(end)||!Number.isSafeInteger(elapsed)||elapsed<0){
        bank.clockRejects++;bank.lastMs=null;
    }else{
        bank.timed++;bank.totalMs+=elapsed;bank.lastMs=elapsed;
        bank.maxMs=bank.maxMs===null?elapsed:Math.max(bank.maxMs,elapsed);
    }
    return true;
}
function report(bank) { return Object.assign({},bank); }
