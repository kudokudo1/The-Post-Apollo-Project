#!/usr/bin/env python3
"""Execute exact History browsing-retirement functions with synthetic state."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/GitHistoryView.qml").read_text()
start = source.index("    function captureRetirementState()")
end = source.index("    function navigationContext()", start)
assert "if (root.historyService && !root.retirementReconstruction)" in source
assert "if (!root.initialRefreshExternallyOwned)" in source
menu = (ROOT / "widgets/GitW.qml").read_text()
branch = menu.split("function openHistoryForBranch(", 1)[1].split("function openHistoryForPath(", 1)[0]
assert branch.index("contextualRefreshOwned = true") < branch.index('root.gitView = "history"') < branch.index("openBranchScope(branch)") < branch.index("contextualRefreshOwned = false")
assert 'if (subMode === "rebase" || subMode === "surgery")' in source
script = r"""
const assert=require("node:assert/strict");
const vm=require("node:vm");
const repo="/fixture/repository";
const history={repositoryPath:repo,selectedRef:"refs/heads/main",selectedMode:"all",
    selectedSha:"abc",selectedFile:"src/file",selectedParents:["p"],selectedChildren:["c"]};
const session={repositoryPath:repo,state:"NONE"};
const root={historyService:history,gitService:{repoRoot:repo},
    interactiveRebaseSessionService:session,keyboardHost:{activeTextEditor:null},
    subMode:"log",editingSurfaceVisited:false,armedAction:"",pendingScopeRef:"",
    selectedQuerySha:"",selectedReflogSha:"",selectedReflogSelector:"",
    selectedReflogSubject:"",selectedReflogReachable:false,selectedReflogIsHead:false,
    resetMode:"mixed",searchQuery:"fixture",selectedCommitRefs:"HEAD",
    inspectorMode:"file",ancestryParentIndex:3,ancestryChildIndex:4,
    syncScopeIndex(ref){this.synced=ref;}};
const editors=["interactiveRebaseService","historyFoldService","historySplitService",
    "historySplitPatchService","historySplitLineService","historyAbsorbService"];
for(const name of editors) root[name]={repositoryPath:repo,state:"READY",plan:[]};
const fields=["queryPathInput","queryAuthorInput","queryMessageInput","querySinceInput",
    "queryUntilInput","queryRangeInput","recoveryBranchInput","branchNameInput","tagNameInput"];
const context={root,searchInput:{text:"fixture"}};
for(const id of fields)context[id]={text:""};
vm.createContext(context);
vm.runInContext(process.argv[1],context);
const capture=()=>vm.runInContext("captureRetirementState()",context);
const restore=state=>{context.state=state;return vm.runInContext("restoreRetirementState(state)",context);};
const state=JSON.parse(JSON.stringify(capture()));
assert.equal(Object.keys(state).length,11);
assert.equal(state.scopeRef,"refs/heads/main");
assert.equal(state.selectedSha,"abc");
for(const id of fields){
    context[id].text="unfinished";
    assert.equal(capture(),null,id);
    context[id].text="";
}
for(const [object,key,value] of [[root,"editingSurfaceVisited",true],[root,"subMode","rebase"],
    [root,"subMode","query"],[root,"armedAction","reset"],[root,"pendingScopeRef","pending"],
    [root,"selectedQuerySha","old"],[root,"selectedReflogSha","old"],[root,"resetMode","hard"],
    [root.keyboardHost,"activeTextEditor",{}],[root.gitService,"repoRoot","/other"],
    [session,"state","UNCERTAIN"],[session,"active",true],[session,"busy",true],[session,"refreshing",true],
    ...["refreshing","detailBusy","diffBusy","actionBusy","queryBusy","reflogBusy"].map(k=>[history,k,true])]){
    const old=object[key];object[key]=value;assert.equal(capture(),null,key);object[key]=old;
}
for(const name of editors){
    const service=root[name];
    service.previewBusy=true;assert.equal(capture(),null,name);service.previewBusy=false;
    service.executionBusy=true;assert.equal(capture(),null,name);service.executionBusy=false;
    service.state="PREVIEW";assert.equal(capture(),null,name);service.state="READY";
}
root.interactiveRebaseService.plan=[{}];assert.equal(capture(),null);root.interactiveRebaseService.plan=[];
root.searchQuery="";root.armedAction="must not restore";root.inspectorMode="detail";
assert.equal(restore(state),true);
assert.equal(root.searchQuery,"fixture");assert.equal(root.armedAction,"");
assert.equal(root.inspectorMode,"file");assert.equal(root.ancestryParentIndex,0);
history.selectedFile="other";assert.equal(restore(state),true);assert.equal(root.inspectorMode,"detail");
history.selectedSha="new";assert.equal(restore(state),true);assert.equal(root.selectedCommitRefs,"");
history.selectedRef="ALL";assert.equal(restore(state),false);
history.selectedRef=state.scopeRef;root.gitService.repoRoot="/other";assert.equal(restore(state),false);
root.gitService.repoRoot=repo;assert.equal(restore({...state,version:2}),false);
console.log("History retirement: browsing state, editing custody, busy services and identity PASS");

// Exact production completion handler: a late asynchronous constructor
// must not replace the currently selected History scope with ALL.
const completed=process.argv[2];
function initial(ref, externallyOwned=false, reconstructed=false, subMode="log") {
    const calls=[];
    const service={selectedRef:ref,selectedMode:"first-parent",
        refresh(scope,mode){calls.push([scope,mode]);this.selectedRef=scope;}};
    const target={historyService:service,initialRefreshExternallyOwned:externallyOwned,
        retirementReconstruction:reconstructed,subMode,editingSurfaceVisited:false};
    vm.runInNewContext(completed,{root:target});
    return {calls,ref:service.selectedRef,editingSurfaceVisited:target.editingSurfaceVisited};
}
const scoped="refs/heads/feature";
assert.deepEqual(initial(scoped),{calls:[[scoped,"first-parent"]],ref:scoped,editingSurfaceVisited:false});
assert.deepEqual(initial("").calls,[["ALL","first-parent"]]);
assert.deepEqual(initial(scoped,true).calls,[]);
assert.deepEqual(initial(scoped,false,true).calls,[]);
assert.equal(initial(scoped,false,false,"surgery").editingSurfaceVisited,true);
console.log("History constructor: scoped refresh, empty fallback and ownership PASS");

"""
completed = source.rsplit("    Component.onCompleted: {", 1)[1].rsplit("\n    }\n}", 1)[0]
result = subprocess.run(["node","-e",script,source[start:end],completed],capture_output=True,text=True,timeout=20)
assert result.returncode == 0, result.stdout + result.stderr
print(result.stdout.strip())
