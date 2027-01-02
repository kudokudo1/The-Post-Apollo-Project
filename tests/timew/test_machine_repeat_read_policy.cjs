// Exact TimeW owner methods; synthetic process result/exit, no desktop or data.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const ui=fs.readFileSync('widgets/TimeW.qml','utf8');
function body(a,b){const i=ui.indexOf('    function '+a),j=ui.indexOf('    function '+b,i);assert(i>=0&&j>i);return ui.slice(i,j)}
function life(){return {phase:'idle',generation:0,ticket:null,begin(scope){if(this.phase==='running')return null;this.phase='running';return this.ticket={scope,generation:++this.generation}},complete(t,p){assert.equal(t,this.ticket);this.phase=p;this.ticket=null;return true}}}
const calls=[],notes=[],accepted=[];const oldList=[{id:'old'}];
const ctx=vm.createContext({menuOpen:true,selectedMode:'machine',machineStoredViewOpen:false,machineSaveBridgeBusy:false,machineStoreBusy:false,machineCaptureBusy:false,machineAutoRestoreBusy:false,machineV2ReviewBusy:false,
 machineCaptureRead:life(),machineStoredRead:life(),machineCustomReview:{old:true},machineCustomExcluded:{'outputs:0':true},machineCustomInspectIndex:4,
 machineSavedCheckpoints:oldList, machineSaveBridgeProcess:{exec(a){calls.push(a)}},machineStoreProcess:{exec(a){calls.push(a)}},Quickshell:{shellPath(x){return x}},
 machineAcceptSaveBridge(data){accepted.push(['inspect',data]);ctx.machineCustomReview=data.status==='ready'?data:null;ctx.machineSaveBridgeStatus=data.status},
 machineAcceptStoreResponse(data){accepted.push(['list',data]);if(data.status==='listed')ctx.machineSavedCheckpoints=data.checkpoints;ctx.machineStoreStatus=data.status},
 machineRequestNotesList(){notes.push('list')}});
vm.runInContext(body('machineBeginSaveBridge(action, request)','machineVerifySelectedGeometry()')+
 body('machineRequestCustomInspect()','machineToggleCustomize()')+body('machineStoreRequest(action, data, id)','machineSaveCheckpoint()'),ctx);
const run=(s)=>vm.runInContext(s,ctx);
ctx.inspect=JSON.stringify({status:'ready',kind:'machine-save-review-v2',read_only:true,review:{digest:'valid'},outputs:[],workspaces:[],windows:[]});
ctx.list=JSON.stringify({status:'listed',checkpoints:[{id:'new'}]});
run('machineRequestCustomInspect();machineRequestCustomInspect()');assert.equal(calls.length,1);assert.equal(ctx.machineCaptureRead.phase,'running');assert.equal(ctx.machineCustomReview,null);
run('machineReceiveInspectReadOutput(inspect)');assert.equal(ctx.machineSaveBridgeBusy,true);assert.equal(ctx.machineCaptureRead.phase,'running');assert.equal(accepted.length,0);
run('machineReceiveInspectReadExit(0,0)');assert.equal(ctx.machineCaptureRead.phase,'success');assert.equal(ctx.machineSaveBridgeBusy,false);assert.equal(ctx.machineCustomReview.review.digest,'valid');
run('machineRequestCustomInspect();machineReceiveInspectReadExit(0,0)');assert.equal(ctx.machineSaveBridgeBusy,true);assert.equal(ctx.machineCaptureRead.phase,'running');
run('machineReceiveInspectReadOutput(inspect)');assert.equal(ctx.machineCaptureRead.phase,'success');
run('machineRequestCustomInspect();machineReceiveInspectReadOutput(inspect);machineReceiveInspectReadExit(3,0)');assert.equal(ctx.machineCaptureRead.phase,'failure');assert.equal(ctx.machineCustomReview,null);assert.equal(ctx.machineSaveBridgeStatus,'CUSTOMIZE CAPTURE UNAVAILABLE');
run('machineRequestCustomInspect();machineReceiveInspectReadOutput("{}");machineReceiveInspectReadExit(0,0)');assert.equal(ctx.machineCaptureRead.phase,'failure');assert.equal(ctx.machineSaveBridgeStatus,'INVALID SAVE RESPONSE');
run('machineStoreRequest("list",null,"");machineStoreRequest("list",null,"")');assert.equal(ctx.machineStoredRead.phase,'running');assert.equal(ctx.machineStoreBusy,true);
run('machineReceiveStoredReadOutput(list)');assert.equal(ctx.machineStoreBusy,true);assert.equal(ctx.machineSavedCheckpoints,oldList);assert.equal(notes.length,0);
run('machineReceiveStoredReadExit(3,0)');assert.equal(ctx.machineStoredRead.phase,'failure');assert.equal(ctx.machineSavedCheckpoints,oldList);assert.equal(notes.length,0);
run('machineStoreRequest("list",null,"");machineReceiveStoredReadExit(0,0)');assert.equal(ctx.machineStoredRead.phase,'running');assert.equal(ctx.machineSavedCheckpoints,oldList);
run('machineReceiveStoredReadOutput(list)');assert.equal(ctx.machineStoredRead.phase,'success');assert.equal(ctx.machineSavedCheckpoints[0].id,'new');assert.equal(notes.length,1);
const confirmed=ctx.machineSavedCheckpoints;run('machineStoreRequest("list",null,"");machineReceiveStoredReadOutput(\'{"status":"listed","checkpoints":[{"id":"x"},{"id":"x"}]}\');machineReceiveStoredReadExit(0,0)');assert.equal(ctx.machineStoredRead.phase,'failure');assert.equal(ctx.machineSavedCheckpoints,confirmed);assert.equal(notes.length,1);
const storedGen=ctx.machineStoredRead.generation,captureGen=ctx.machineCaptureRead.generation;
run('machineStoreRequest("load",null,"new")');assert.equal(ctx.machineStoredRead.generation,storedGen);ctx.machineStoreBusy=false;
run('machineBeginSaveBridge("save",{})');assert.equal(ctx.machineCaptureRead.generation,captureGen);
assert.ok(ui.includes('repeatLifecycle: timew.machineCaptureReadLifecycle'));assert.ok(ui.includes('repeatLifecycle: timew.machineStoredReadLifecycle'));
console.log('TIMEW_REPEAT_READ_POLICY_PASS exact dual callbacks, failed exit refusal, no duplicate/list notes, Save and Load separate');
