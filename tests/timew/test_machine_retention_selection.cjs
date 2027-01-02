const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const source=fs.readFileSync(require("node:path").resolve(__dirname,"../../widgets/TimeW.qml"),"utf8");
const start=source.indexOf("    function machineRetentionNextIndex(");
const end=source.indexOf("    // M5:",start);
assert.ok(start>=0&&end>start);
const reset=[];
const q={action:"burn",id:"B",token:"ticket",wasTrash:false,selectedIndex:1,orderedIds:["A","B","C","D"]};
const row=(...ids)=>ids.map(id=>({id}));
const c={
 machineRetentionFlight:q,machineRetentionExited:true,machineRetentionStreamed:true,
 machineRetentionExitCode:0,machineStoreBusy:true,machineRetentionOutput:"",
 machineNotesNameOverlay:{A:{display_name:"A"},B:{display_name:"B"}},
 machineSavedCheckpoints:row("A","B","C","D"),machineSavedIndex:1,machineTrashView:false,
 machineGeometryVerifyId:"B",machineGeometryVerifyResult:{id:"B"},machineOpenedCheckpoint:{id:"B"},
 machineAutoRestoreResult:{old:true},machineRetentionAdvanceTimer:{restart(){reset.push("cooldown")}},
 machineActiveBurn:{finishBurn(key,token,ok){assert.equal(key,q.id);assert.equal(token,q.token);reset.push(ok?"Burn confirmed":"Burn refused")}},
 machineTrashBurn:{finishBurn(){throw Error("wrong view")}},
 machineNotesDiscard(){reset.push("notes")},machineInvalidateV2Review(){reset.push("v2")},
 machineInvalidateM5Preview(){reset.push("m5")},machineInvalidateResolver(){reset.push("resolver")},
 machineRequestNotesList(){assert.equal(c.machineStoreBusy,false);reset.push("read adjacent notes")}
};
vm.createContext(c);vm.runInContext(source.slice(start,end),c);
assert.equal(c.machineRetentionNextIndex(q,row("A","C","D")),1);
assert.equal(c.machineRetentionNextIndex(q,row("D","A","C")),2,"exact old next survives list reorder");
assert.equal(c.machineRetentionNextIndex({...q,id:"D",selectedIndex:3},row("A","B","C")),2);
assert.equal(c.machineRetentionNextIndex(q,row("A")),0);
assert.equal(c.machineRetentionNextIndex(q,row("NEW","OTHER")),1);
assert.equal(c.machineRetentionNextIndex(q,[]),-1);
assert.equal(c.machineRetentionNextIndex({...q,action:"list-trash"},row("T1","T2")),0);
function response(data,code=0){c.machineRetentionFlight=q;c.machineRetentionExitCode=code;c.machineRetentionOutput=JSON.stringify(data);c.machineStoreBusy=true;c.settleMachineRetention();}
response({status:"error",reason:"SEPARATE LOCAL CAPTURE CUSTODY // BURN HELD"},1);
assert.deepEqual(reset,["Burn refused"]);assert.equal(c.machineSavedIndex,1);
assert.equal(c.machineOpenedCheckpoint.id,"B");assert.equal(c.machineGeometryVerifyId,"B");
reset.length=0;
response({status:"burned",checkpoint_id:"OTHER",checkpoints:row("A","C","D")});
assert.deepEqual(reset,["Burn refused"]);assert.equal(c.machineSavedIndex,1);
reset.length=0;
response({status:"burned",checkpoint_id:"B",checkpoints:row("A","B","C")});
assert.deepEqual(reset,["Burn refused"]);assert.equal(c.machineSavedIndex,1);
reset.length=0;
response({status:"burned",checkpoint_id:"B",checkpoints:row("A","C","D")});
assert.deepEqual(reset,["Burn confirmed","notes","v2","m5","resolver","cooldown","read adjacent notes"]);
assert.equal(c.machineSavedIndex,1);assert.equal(c.machineSavedCheckpoints[1].id,"C");
assert.equal(c.machineGeometryVerifyResult,null);assert.equal(c.machineOpenedCheckpoint,null);
assert.equal(c.machineRetentionAdvanceGuard,true);assert.equal(c.machineNotesNameOverlay.B,undefined);
assert.equal(c.machineNotesNameOverlay.A.display_name,"A");
assert.equal(source.match(/immediateBurnAllowed:true/g).length,2);
console.log("TIMEW exact adjacent selection, success-only invalidation and refused unchanged PASS");
