"use strict";
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path");
const dir=path.resolve(__dirname,"../../services/system");
const read=n=>fs.readFileSync(path.join(dir,n),"utf8");
const Ring=new Function(read("CircularHistory.js")+"\nreturn {create,append,snapshot};")();
const History=new Function("Ring",read("SystemObservationHistory.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,append,snapshot};")(Ring);
const Receiver=new Function("History",read("BaselineObservationReceiver.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,begin,revoke,receive,exited,drained,snapshot};")(History);
const src=read("BaselinePilotOwner.qml");
const a=src.indexOf("    function start("),z=src.indexOf("    Process {",a);
assert.ok(a>=0&&z>a);
function fixture(allowed=true){
 return new Function("Receiver","pilotAllowed",`
 let owner=null,attempted=false,active=false,stopRequested=false,stderrSeen=false,sessionTicket=0,state="idle";
 const calls=[];
 const Quickshell={shellPath:p=>p};
 const deadline={interval:0,start(){calls.push("deadline:start");},stop(){calls.push("deadline:stop");}};
 const grace={start(){calls.push("grace:start");},stop(){calls.push("grace:stop");}};
 const worker={running:false,exec(argv){this.running=true;calls.push(argv);},write(data){calls.push(data);}};
 function completed(outcome){calls.push(["completed",outcome]);}
 `+src.slice(a,z)+`
 return {start,requestStop,receive,finish,history,calls,worker,
 status:()=>({active,attempted,state,stopRequested}),deadline};`)(Receiver,allowed);
}
test("explicit opt-in and finite configuration; no overlapping or reused session",()=>{
 const off=fixture(false);assert.equal(off.start(100,2,1000,3),false);
 const f=fixture();assert.equal(f.start(10,2,1000,3),false);
 assert.equal(f.start(100,2,1000,3),true);
 assert.equal(f.deadline.interval,5200);
 assert.equal(f.start(100,2,1000,3),false);
 f.finish(1,0);assert.equal(f.status().active,false);
 assert.equal(f.start(100,2,1000,3),false);
});
test("stop revokes admission and requests a single graceful shutdown",()=>{
 const f=fixture();f.start(100,2,1000,3);
 assert.equal(f.requestStop("operator"),true);
 assert.equal(f.requestStop("operator"),false);
 assert.equal(f.calls.filter(x=>x==="!").length,1);
 assert.ok(f.calls.indexOf("grace:start")<f.calls.indexOf("!"));
 f.receive("bad\n");assert.equal(f.history().length,0);
 assert.equal(f.status().active,true);
 f.finish(0,0);f.finish(0,0);
 assert.equal(f.calls.filter(x=>Array.isArray(x)&&x[0]==="completed").length,1);
});
test("malformed output triggers stop, incomplete exit is not success",()=>{
 const f=fixture();f.start(100,2,1000,3);f.receive("bad\n");
 assert.equal(f.status().state,"protocol");
 f.finish(0,0);assert.equal(f.status().state,"protocol");
 const g=fixture();g.start(100,2,1000,3);g.finish(0,0);
 assert.equal(g.status().state,"incomplete");
});
test("native wiring source contract: no shell activation, explicit stdin and bounded stop",()=>{
 assert.match(src,/stdinEnabled: true/);
 assert.match(src,/worker\.signal\(9\)/);
 assert.match(src,/interval: 1000/);
 assert.match(src,/onExited: function\(code,status\)/);
 assert.ok(!fs.readFileSync(path.resolve(dir,"../../shell.qml"),"utf8").includes("BaselinePilotOwner"));
});
