// Execute the actual bridge's JS methods with deterministic callback ordering.
const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const src=fs.readFileSync("services/hub/NotesJsonWriterBridge.qml","utf8");
const methods=src.slice(src.indexOf("    function request("),src.indexOf("    Timer {"));
const results=[],calls=[];
const ctx={busy:false,worker:{running:false,exec:x=>calls.push(x)},serial:0,dataDirectory:"/tmp/fixture",attachmentCandidateEnabled:false,activationCandidateEnabled:false,deadline:{restart(){},stop(){}},Quickshell:{shellPath:x=>x},completed:(...x)=>results.push(x),requestExpected:null,requestRef:null,token:"",operation:"",frame:"",response:"",exited:false,streamed:false,timedOut:false,exitCode:-1};
vm.createContext(ctx);vm.runInContext(methods,ctx);
const ref="asset:"+"a".repeat(64)+".svg";
assert.equal(ctx.request("attachment_import","ABSENT",{}),false);
assert.equal(calls.length,0);
ctx.attachmentCandidateEnabled=true;
function start(op,expected,source){assert.equal(ctx.request(op,expected,source),true);assert.equal(ctx.request("load",null,null),false);}
function finish(data,{id=ctx.token,op=ctx.operation,timeout=false,code=0,reverse=false}={}){
 ctx.response=JSON.stringify({id,op,ok:true,error:"",data});ctx.timedOut=timeout;ctx.exitCode=code;
 const n=results.length;ctx[reverse?"streamed":"exited"]=true;ctx.settle();assert.equal(results.length,n);
 ctx[reverse?"exited":"streamed"]=true;ctx.settle();assert.equal(results.length,n+1);assert.equal(ctx.busy,false);
 ctx.settle();assert.equal(results.length,n+1);return results.at(-1)[2];
}
start("attachment_import","ABSENT",{});assert.equal(finish({ref,sourceHash:"ABSENT",bytes:3}),"");
start("attachment_import","ABSENT",{});assert.equal(finish({ref,sourceHash:"b".repeat(64),bytes:3}),"RESULT_NOT_CONFIRMED");
start("attachment_resolve",null,ref);assert.equal(finish({ref,bytes:3,base64:"YWJj"},{reverse:true}),"");
start("attachment_resolve",null,ref);assert.equal(finish({ref:ref.replace(/a/g,"b"),bytes:3,base64:"YWJj"}),"RESULT_NOT_CONFIRMED");
start("attachment_resolve",null,ref);assert.equal(finish({ref,bytes:3,base64:"YQ=="}),"RESULT_NOT_CONFIRMED");
start("attachment_save","ABSENT","{}");assert.equal(finish({sourceHash:"b".repeat(64)},{timeout:true}),"RESULT_NOT_CONFIRMED");
start("load",null,null);assert.equal(finish({sourceHash:"ABSENT",source:null},{id:"999"}),"RESULT_NOT_CONFIRMED");
start("load",null,null);assert.equal(finish({sourceHash:"ABSENT",source:null,attachmentPolicy:"legacy"}),"");
console.log("R1d3e bridge JS lifecycle: correlation, callback ordering, disabled gate, timeout and single flight PASS");

assert.equal(ctx.request("attachment_preflight","ABSENT",null),false);
ctx.attachmentCandidateEnabled=false;
ctx.activationCandidateEnabled=true;
assert.equal(ctx.request("attachment_import","ABSENT",{}),false);
const info={sourceHash:"ABSENT",attachmentPolicy:"legacy",notes:0,references:0,assets:0,assetBytes:0};
start("attachment_preflight","ABSENT",null);assert.equal(finish(info),"");
start("attachment_preflight","ABSENT",null);assert.equal(finish({...info,assets:65}),"RESULT_NOT_CONFIRMED");
const backupHash="a".repeat(64);
start("attachment_backup","ABSENT",null);assert.equal(finish({sourceHash:"ABSENT",backupHash,backupBytes:256}),"");
start("attachment_backup","ABSENT",null);assert.equal(finish({sourceHash:"ABSENT",backupHash,backupBytes:0}),"RESULT_NOT_CONFIRMED");
start("attachment_activate","ABSENT",backupHash);assert.equal(finish({sourceHash:"ABSENT",attachmentPolicy:"strict",backupHash:"b".repeat(64)}),"RESULT_NOT_CONFIRMED");
start("attachment_activate","ABSENT",backupHash);assert.equal(finish({sourceHash:"ABSENT",attachmentPolicy:"strict",backupHash}),"");
console.log("R1d6 activation bridge: independent gate, bounded receipts and exact backup correlation PASS");

start("load",null,null);assert.equal(finish({sourceHash:"ABSENT",source:null}),"RESULT_NOT_CONFIRMED");
start("load",null,null);assert.equal(finish({sourceHash:"ABSENT",source:null,attachmentPolicy:"unknown"}),"RESULT_NOT_CONFIRMED");
start("load",null,null);assert.equal(finish({sourceHash:"ABSENT",source:null,attachmentPolicy:"strict"}),"");
console.log("R1d7 load policy: missing and unknown policy rejected, legacy and strict confirmed PASS");

// Mirror the singleton's confirmed strict policy: attachment operations
// enabled, activation controls disabled.
ctx.attachmentCandidateEnabled=true;
ctx.activationCandidateEnabled=false;
assert.equal(ctx.request("attachment_preflight","ABSENT",null),false);
const largeBytes=2097152;
const largeBase64=Buffer.alloc(largeBytes).toString("base64");
start("attachment_resolve",null,ref);assert.equal(finish({ref,bytes:largeBytes,base64:largeBase64}),"");
start("attachment_resolve",null,ref);assert.equal(finish({ref,bytes:largeBytes+1,base64:Buffer.alloc(largeBytes+1).toString("base64")}),"RESULT_NOT_CONFIRMED");
start("attachment_select","ABSENT","file:///tmp/test.png");assert.equal(finish({ref,bytes:largeBytes,sourceHash:"ABSENT"}),"");
// Preflight is exercised independently in legacy mode.
ctx.attachmentCandidateEnabled=false;
ctx.activationCandidateEnabled=true;
start("attachment_preflight","ABSENT",null);assert.equal(finish({...info,references:65}),"RESULT_NOT_CONFIRMED");
console.log("R2b bridge: 2 MiB receipts accepted, oversized and excessive references rejected PASS");
