// Execute actual TimeW JS category/save owner in a synthetic context.
// No Quickshell, compositor, real storage, process start or user data.
const assert=require('node:assert/strict');
const fs=require('node:fs');const vm=require('node:vm');
const ui=fs.readFileSync('widgets/TimeW.qml','utf8');
const extract=(start,end)=>ui.slice(ui.indexOf('    function '+start),ui.indexOf('    function '+end));
const calls=[];
const ctx=vm.createContext({menuOpen:true,selectedMode:'machine',machineStoredViewOpen:false,
  machineSaveBridgeBusy:false,machineStoreBusy:false,machineCaptureBusy:false,machineAutoRestoreBusy:false,machineV2ReviewBusy:false,
  machinePrimaryPreviewOpen:false,machineCustomOpen:false,machineCustomReview:null,machineCustomInspectKind:'windows',machineCustomInspectIndex:0,
  machineCustomExcluded:{},machineCheckpointDraft:'',calls,
  machineBeginSaveBridge(action,request){calls.push({action,request});return true;}});
vm.runInContext(extract('machineSaveLabel()','machineRequestCustomInspect()')+
  extract('machineRequestCustomInspect()','machineStepCustomInspect(delta)')+
  extract('machineChoosePrimaryCategory(kind)','machineCustomIncluded(kind, index)'),ctx);
const run=(code)=>vm.runInContext(code,ctx);
const review={kind:'machine-save-review-v2',read_only:true,review:{digest:'synthetic'},outputs:[{}],workspaces:[{}],windows:[]};
run('machineChoosePrimaryCategory("outputs")');
assert.equal(ctx.machinePrimaryPreviewOpen,true);assert.equal(ctx.machineCustomInspectKind,'outputs');
assert.deepEqual(ctx.calls.map(c=>c.action),['inspect']);
ctx.machineCustomReview=review;ctx.machineCustomInspectIndex=9;
for(const kind of ['workspaces','windows','outputs']){
  run(`machineChoosePrimaryCategory("${kind}")`);assert.equal(ctx.machineCustomInspectKind,kind);
  assert.equal(ctx.machineCustomInspectIndex,0);assert.equal(ctx.machineCustomReview,review);assert.equal(ctx.calls.length,1);
}
run('machineToggleCustomize()');assert.equal(ctx.machineCustomOpen,true);assert.equal(ctx.calls.length,1);
ctx.machineCustomExcluded={'windows:0':true};run('machineChoosePrimaryCategory("windows")');
assert.equal(ctx.machineCustomOpen,true);assert.equal(ctx.machineCustomExcluded['windows:0'],true);assert.equal(ctx.calls.length,1);
run('machineChoosePrimaryCategory("windows")');assert.equal(ctx.machinePrimaryPreviewOpen,true);assert.equal(ctx.calls.length,1);
run('machineToggleCustomize()');assert.equal(ctx.machineCustomOpen,false);assert.equal(Object.keys(ctx.machineCustomExcluded).length,0);
run('machineChoosePrimaryCategory("windows")');assert.equal(ctx.machinePrimaryPreviewOpen,false);assert.equal(ctx.calls.length,1);
run('machineChoosePrimaryCategory("outputs")');assert.equal(ctx.machinePrimaryPreviewOpen,true);assert.equal(ctx.calls.length,2);assert.equal(ctx.machineCustomReview,null);
for(const flag of ['machineStoredViewOpen','machineSaveBridgeBusy','machineStoreBusy','machineCaptureBusy','machineAutoRestoreBusy','machineV2ReviewBusy']){
  ctx[flag]=true;run('machineChoosePrimaryCategory("workspaces")');assert.equal(ctx.machineCustomInspectKind,'outputs');assert.equal(ctx.calls.length,2);ctx[flag]=false;
}
run('machineChoosePrimaryCategory("forged")');assert.equal(ctx.calls.length,2);
ctx.selectedMode='clock';run('machineChoosePrimaryCategory("workspaces")');assert.equal(ctx.calls.length,2);ctx.selectedMode='machine';
ctx.menuOpen=false;run('machineChoosePrimaryCategory("workspaces")');assert.equal(ctx.calls.length,2);ctx.menuOpen=true;
ctx.machineCheckpointDraft='  Synthetic named  ';run('machineRequestFullSave()');
assert.equal(JSON.stringify(ctx.calls.at(-1)),JSON.stringify({action:'save',request:{label:'Synthetic named',review:null,selection:null}}));
ctx.machineCheckpointDraft='';run('machineRequestFullSave()');
assert.equal(JSON.stringify(ctx.calls.at(-1)),JSON.stringify({action:'save',request:{label:'DESKTOP CHECKPOINT',review:null,selection:null}}));
// Actual acceptance keeps the requested category rather than overwriting it with Windows.
const accepted=ui.slice(ui.indexOf('        if (machineSaveBridgeAction === "inspect" && machineInspectResponseValid(data))'),ui.indexOf('        if (machineSaveBridgeAction === "save"\n                && data.status === "saved_unverified"'));
assert.ok(accepted.includes('machineCustomReview = data;'));assert.ok(!accepted.includes('machineCustomInspectKind ='));
console.log('TIMEW_PRIMARY_CATEGORY_POLICY_PASS one read-only owner, exact category, guarded toggle, single full named/default Save');
