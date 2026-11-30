.pragma library
var MAX_FRAME=8*1024*1024;
var READS=["editorPage","editorRelationships","editorView","catalog","detail","search","folders","relationships"];
var WRITES=["create","edit","move","metadata","links","delete","createFolder","renameFolder","deleteFolder"];
function idle() {return {active:false,serial:0,locked:false};}
function begin(old,operation,args,path) {
    if (!old || old.active || READS.concat(WRITES).indexOf(operation)<0 ||
        (old.locked && WRITES.indexOf(operation)>=0) ||
        !/^\/tmp\/pa-notes-n3d-[A-Za-z0-9_]+\/notes\.db$/.test(path) ||
        !args || typeof args!=="object" || Array.isArray(args) || old.serial>=999999999999999)
        return null;
    var token=String(old.serial+1), frame;
    try {frame=JSON.stringify({protocol:1,requestId:token,operation:operation,args:args,path:path})+"\n";}
    catch(e) {return null;}
    if (frame.length>MAX_FRAME) return null;
    return {active:true,serial:old.serial+1,locked:old.locked,operation:operation,token:token,
        write:WRITES.indexOf(operation)>=0,frame:frame,exited:false,streamed:false,
        cancelled:false,code:null,text:""};
}
function signal(old,token,kind,value) {
    if (!old || !old.active || old.token!==token) return old;
    var n=Object.assign({},old);
    if (kind==="sent") n.frame="";
    else if (kind==="exit" && !n.exited) {n.exited=true;n.code=value;}
    else if (kind==="stream" && !n.streamed) {
        n.streamed=true;
        n.text=typeof value==="string" && value.length<=MAX_FRAME && !n.cancelled?value:"";
    } else if (kind==="cancel") {n.cancelled=true;n.text="";n.frame="";}
    return n;
}
function outcome(f) {
    if (!f.active || !f.exited || !f.streamed) return null;
    var fail={status:f.write?"UNKNOWN_WRITE":"READ_FAILED",locked:f.locked||f.write,result:null,error:"RESULT_NOT_CONFIRMED"};
    if (f.cancelled) return f.write?fail:{status:"CANCELLED",locked:f.locked,result:null,error:""};
    if (f.code!==0) return fail;
    var p;
    try {p=JSON.parse(f.text);} catch(e) {return fail;}
    if (!p || Object.keys(p).length!==7 || p.protocol!==1 || p.requestId!==f.token ||
        p.operation!==f.operation || p.liveWriteReady!==false || typeof p.ok!=="boolean" ||
        typeof p.error!=="string" || !Object.prototype.hasOwnProperty.call(p,"result"))
        return fail;
    if (!p.ok) {
        if (p.result!==null || !/^[A-Z0-9_]{1,80}$/.test(p.error)) return fail;
        return {status:"REJECTED",locked:f.locked,result:null,error:p.error};
    }
    if (p.error!=="" || (f.write && (!p.result || typeof p.result.id!=="string" ||
            !/^[nf][1-9][0-9]{0,9}$/.test(p.result.id) ||
            (p.result.deleted!==true && !Number.isSafeInteger(p.result.revision)))))
        return fail;
    return {status:f.write?"FIXTURE_COMMITTED":"READY",locked:f.locked,result:p.result,error:""};
}
function settle(f,o) {return {active:false,serial:f.serial,locked:o.locked};}
