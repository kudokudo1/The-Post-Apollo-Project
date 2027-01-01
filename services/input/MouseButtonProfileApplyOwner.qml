pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One persistent explicit review/installation owner. Closing the menu never
// silently retires an in-flight guarded configuration transaction.
Scope {
    id:root
    property string status:"idle"
    property var review:null
    property var result:null
    property var request:null
    property bool exited:false
    property bool returned:false
    property int exitCode:-1
    property string raw:""
    readonly property bool busy:request!==null
    function fingerprint(key,rows){return JSON.stringify({key:key,rows:rows});}
    function reviewMatches(key,rows){return review!==null&&review.fingerprint===fingerprint(key,rows);}
    function start(op,key,rows,token=""){
        if(busy)return false;
        request={op:op,key:key,rows:JSON.parse(JSON.stringify(rows))};
        if(op==="apply")request.token=token;
        status=op==="prepare"?"preparing":"installing";
        review=null;result=null;exited=false;returned=false;exitCode=-1;raw="";worker.running=true;return true;
    }
    function prepare(key,rows){return start("prepare",key,rows);}
    function confirm(key,rows){
        if(!reviewMatches(key,rows)||!review.changes)return false;
        return start("apply",key,rows,review.token);
    }
    function cancel(){if(busy)return false;review=null;status="idle";return true;}
    function finish(){
        if(!request||!exited||!returned)return;
        const exact=request;request=null;
        let r;try{r=JSON.parse(raw);}catch(_){r=null;}
        if(exitCode!==0||!r){result={status:"refused",reason:"INSTALLER_NOT_VERIFIED",fingerprint:fingerprint(exact.key,exact.rows)};status="refused";return;}
        if(exact.op==="prepare"&&r.status==="review"&&typeof r.token==="string"&&/^[0-9a-f]{64}$/.test(r.token)&&typeof r.changes==="boolean"&&Number.isInteger(r.count)&&typeof r.fragment==="string"){
            review={fingerprint:fingerprint(exact.key,exact.rows),token:r.token,changes:r.changes,fragment:r.fragment,count:r.count};status="review";return;
        }
        if(exact.op==="apply"&&["installed","unchanged"].includes(r.status)&&typeof r.backup==="string"&&Number.isInteger(r.count)){
            result=Object.assign({},r,{fingerprint:fingerprint(exact.key,exact.rows)});status=r.status;return;
        }
        result={status:"refused",reason:String(r.reason??"INSTALLER_NOT_VERIFIED"),fingerprint:fingerprint(exact.key,exact.rows)};status="refused";
    }
    Process{
        id:worker;running:false;stdinEnabled:true
        command:["python3","-B","-I",Quickshell.shellPath("scripts/ensure_post_apollo_mouse_bindings.py")]
        onStarted:write(JSON.stringify(root.request)+"\n")
        stdout:StdioCollector{onStreamFinished:{root.raw=text;root.returned=true;root.finish();}}
        onExited:(code,status)=>{root.exitCode=code;root.exited=true;root.finish();}
    }
}
