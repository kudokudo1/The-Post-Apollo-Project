const fs = require("node:fs");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const path = require("node:path");
const ctx = {};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/ForestLocalRequestOwner.js"),"utf8"),ctx);
const make = ctx.createLocalRequestOwner;
function setup() {
    const owner = make(), calls = [], correlation = {};
    const host = {
        observe() { return true; },
        attach(c) { calls.push(["ack",c]); return true; },
        submit(...args) { calls.push(["submit",...args]); return {accepted:true,correlation}; },
        stop(c) { calls.push(["stop",c]); return true; },
        withdraw(c) { calls.push(["withdraw",c]); }
    };
    let terminal = false;
    const presentation = {
        observe(v) { calls.push(["observe",v]); },
        attach(...args) { calls.push(["attach",...args]); return true; },
        receive(...args) { calls.push(["receive",...args]); terminal = args[1].terminal === true; return true; },
        requestStop(v) { calls.push(["freeze",v]); return true; },
        state() { return {terminal,status:terminal?"LOCAL_COMMITTED":"GENERATING"}; },
        withdraw(v) { calls.push(["clear",v]); }
    };
    return {owner,calls,host,presentation,correlation};
}
{
    const {owner,calls}=setup();
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(calls.length,0);
}
{
    const {owner,host,presentation,calls,correlation}=setup();
    assert.equal(owner.observe(host,1,"granite",presentation),true);
    const draft="  exact café\n🍃  ";
    assert.equal(owner.submit("granite",draft,1),true);
    assert.deepEqual(calls[1],["submit","granite",draft,1]);
    assert.deepEqual(calls[2],["attach",1,draft]);
    assert.deepEqual(calls[3],["ack",correlation]);
    assert.equal(owner.submit("granite",draft,1),false);
    assert.equal(owner.receive(1,{},{}),false);
    assert.equal(owner.receive(2,correlation,{}),false);
    assert.equal(owner.receive(1,correlation,{}),true);
    assert.equal(owner.stop(),true);
    assert.equal(owner.stop(),false);
    assert.equal(calls.filter(c=>c[0]==="stop").length,1);
    assert.equal(calls.find(c=>c[0]==="stop")[1],correlation);
    assert.ok(calls.findIndex(c=>c[0]==="freeze") < calls.findIndex(c=>c[0]==="stop"));
    assert.equal(owner.receive(1,correlation,{terminal:true}),true);
    assert.equal(owner.state().status,"LOCAL_COMMITTED");
    assert.equal(owner.receive(1,correlation,{}),false);
    owner.withdraw();
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
    assert.equal(owner.observe(host,1,"granite",presentation),false);
}
{
    const {owner,host,presentation,calls}=setup();
    host.submit=()=>null;
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("other","hello",1),false);
    assert.equal(owner.submit("granite","🍃".repeat(1025),1),false);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.state().canSubmit,false);
    assert.equal(calls.some(c=>c[0]==="attach"),false);
}
{
    const {owner,host,presentation}=setup();
    host.submit=()=>{throw Error("ambiguous");};
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(owner.state().canSubmit,false);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.submit=()=>{owner.withdraw();return {accepted:true,correlation};};
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(calls.some(c=>c[0]==="attach"),false);
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    presentation.attach=()=>false;
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    assert.equal(owner.observe(host,2,"other",presentation),true);
    assert.equal(owner.receive(1,correlation,{}),false);
    assert.equal(owner.stop(),false);
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
for (const result of ["HELD", "REFUSED"]) {
    const {owner,host,presentation,calls}=setup();
    host.submit=(...args)=>{calls.push(["submit",...args]);return result;};
    owner.observe(host,1,"granite",presentation);
    const draft="  exact public text  ";
    assert.equal(owner.submit("granite",draft,1),false);
    assert.deepEqual(calls[1],["submit","granite",draft,1]);
    assert.equal(owner.state().status,result);
    assert.equal(owner.state().canSubmit,false);
    assert.equal(owner.submit("granite",draft,1),false);
    assert.equal(owner.stop(),false);
    assert.equal(calls.filter(c=>c[0]==="submit").length,1);
    assert.equal(calls.some(c=>c[0]==="attach"),false);
}
{
    const {owner,host,presentation,calls}=setup();
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","a".repeat(4097),1),false);
    assert.equal(calls.some(c=>c[0]==="submit"),false);
    assert.equal(owner.submit("granite","a".repeat(4096),1),true);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.attach=()=>false;
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
{
    const {owner,host,presentation,calls}=setup();
    host.observe=()=>false;
    assert.equal(owner.observe(host,1,"granite",presentation),false);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(calls.some(c=>c[0]==="submit"),false);
}
{
    const {owner,host,presentation,correlation}=setup();
    let state={status:"SUBMITTED",displayLabel:"REQUEST ACCEPTED",terminal:false,localOutcome:"UNKNOWN_HOLD",provisional:false};
    presentation.state=()=>state;
    presentation.receive=(_e,s)=>{state=s;return true;};
    presentation.requestStop=()=>{state={...state,status:"STOP_REQUESTED",displayLabel:"STOP REQUESTED // OUTCOME PENDING"};return true;};
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.state().displayLabel,"READY");
    assert.equal(owner.submit("granite","hello",1),true);
    assert.equal(owner.state().displayLabel,"REQUEST ACCEPTED");
    const generating={status:"GENERATING",displayLabel:"GENERATING // PROVISIONAL",terminal:false,localOutcome:"UNKNOWN_HOLD",provisional:true};
    assert.equal(owner.receive(2,correlation,generating),false);
    assert.equal(owner.receive(1,{},generating),false);
    assert.equal(owner.state().displayLabel,"REQUEST ACCEPTED");
    assert.equal(owner.receive(1,correlation,generating),true);
    assert.equal(owner.state().status,"ACCEPTED");
    assert.equal(owner.state().displayLabel,generating.displayLabel);
    assert.equal(owner.state().provisional,true);
    assert.equal(owner.stop(),true);
    assert.equal(owner.state().displayLabel,"STOP REQUESTED // OUTCOME PENDING");
    const aborted={status:"UNKNOWN_HOLD",displayLabel:"LOCAL TURN ABORTED // PROVIDER STATE UNKNOWN",terminal:true,localOutcome:"ABORTED_LOCAL",provisional:false};
    assert.equal(owner.receive(1,correlation,aborted),true);
    assert.equal(owner.state().displayLabel,aborted.displayLabel);
    assert.equal(owner.state().localOutcome,"ABORTED_LOCAL");
    assert.equal(owner.state().canStop,false);
    owner.withdraw();
    assert.equal(owner.state().displayLabel,"HELD");
    assert.equal(owner.state().localOutcome,"UNKNOWN_HOLD");
}
{
    const {owner,host,presentation}=setup();
    presentation.state=()=>({status:"SUBMITTED",displayLabel:"REQUEST ACCEPTED",terminal:false});
    host.attach=()=>false;
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.state().displayLabel,"UNKNOWN_HOLD");
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.observe=()=> "PENDING";
    host.submit=()=> "PENDING";
    host.attach=()=> "PENDING";
    assert.equal(owner.observe(host,1,"granite",presentation),true);
    assert.equal(owner.state().canSubmit,false);
    assert.equal(owner.observed({},1,true),false);
    assert.equal(owner.observed(host,1,true),true);
    assert.equal(owner.submit("granite","  exact  ",1),false);
    assert.equal(owner.state().status,"SUBMITTING");
    assert.equal(owner.state().canStop,true);
    assert.equal(owner.submissionFinished(host,2,{accepted:true,correlation}),false);
    assert.equal(owner.submissionFinished(host,1,{accepted:true,correlation}),false);
    assert.equal(owner.state().status,"ATTACHING");
    assert.deepEqual(calls.find(c=>c[0]==="attach"),["attach",1,"  exact  "]);
    assert.equal(owner.receive(1,correlation,{}),false);
    assert.equal(owner.attachmentFinished(host,1,{},true),false);
    assert.equal(owner.attachmentFinished(host,1,correlation,true),true);
    assert.equal(owner.attachmentFinished(host,1,correlation,true),false);
    assert.equal(owner.receive(1,correlation,{}),true);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.submit=()=> "PENDING";
    host.cancelPending=e=>{calls.push(["cancel",e]);return "PENDING";};
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    assert.equal(owner.stop(),true);
    assert.equal(owner.stop(),false);
    assert.equal(owner.cancellationFinished(host,1,"CANCEL_REQUESTED"),true);
    assert.equal(owner.state().status,"STOP_REQUESTED");
    assert.equal(owner.submissionFinished(host,1,{accepted:true,correlation}),false);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(calls.some(c=>c[0]==="attach"),false);
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.attach=()=> "PENDING";
    owner.observe(host,1,"granite",presentation);
    assert.equal(owner.submit("granite","hello",1),false);
    assert.equal(owner.stop(),true);
    assert.equal(owner.attachmentFinished(host,1,correlation,true),false);
    assert.equal(owner.receive(1,correlation,{}),false);
    assert.equal(calls.find(c=>c[0]==="withdraw")[1],correlation);
}
{
    const {owner,host,presentation,calls}=setup();
    host.submit=()=> "PENDING";
    host.cancelPending=e=>{calls.push(["cancel",e]);return "PENDING";};
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    assert.equal(owner.observe(host,0,"granite",presentation),false);
    assert.equal(owner.state().epoch,1);
    owner.withdraw();
    assert.deepEqual(calls.find(c=>c[0]==="cancel"),["cancel",1]);
    assert.equal(owner.submissionFinished(host,1,"UNKNOWN_HOLD"),false);
    assert.equal(owner.state().status,"HELD");
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    host.stop=()=> "PENDING";
    assert.equal(owner.stop(),true);
    assert.equal(owner.stopFinished({},1,correlation,false),false);
    assert.equal(owner.stopFinished(host,2,correlation,false),false);
    assert.equal(owner.stopFinished(host,1,{},false),false);
    assert.equal(owner.stopFinished(host,1,correlation,true),true);
    assert.equal(owner.state().status,"STOP_REQUESTED");
    assert.equal(owner.stopFinished(host,1,correlation,false),false);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(owner.state().canStop,false);
    assert.equal(owner.receive(1,correlation,{terminal:true}),true);
    assert.equal(owner.state().status,"LOCAL_COMMITTED");
}
{
    const {owner,host,presentation,correlation,calls}=setup();
    host.attach=()=> "PENDING";
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    assert.equal(owner.fault(host,1,{}),false);
    assert.equal(owner.fault(host,1,correlation),true);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(owner.state().canSubmit,false);
    assert.equal(owner.state().canStop,false);
    assert.equal(owner.attachmentFinished(host,1,correlation,true),false);
    assert.equal(owner.receive(1,correlation,{}),false);
    assert.equal(calls.find(c=>c[0]==="clear")[1],1);
}
{
    const {owner,host,presentation}=setup();
    host.submit=()=> "PENDING";
    owner.observe(host,1,"granite",presentation);
    owner.submit("granite","hello",1);
    assert.equal(owner.fault(host,2,null),false);
    assert.equal(owner.fault(host,1,null),true);
    assert.equal(owner.state().status,"UNKNOWN_HOLD");
    assert.equal(owner.state().canStop,false);
    assert.equal(owner.submissionFinished(host,1,"HELD"),false);
    assert.equal(owner.state().canSubmit,false);
}
console.log("FOREST_LOCAL_REQUEST_OWNER_PASS 21");
