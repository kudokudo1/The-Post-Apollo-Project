#!/usr/bin/env python3
"""Execute exact Branches state functions with synthetic services and map state."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/GitBranchesView.qml").read_text()
start = source.index("    function retirementServicesIdle()")
end = source.index("    function focusContext(", start)
assert "onSelectedBranchChanged: {\n        if (root.retirementRestoring)" in source
assert 'onManagementModeChanged: if (managementMode !== "") retirementManagerVisited = true' in source
map = (ROOT / "widgets/git/GitMapControlHost.qml").read_text()
assert "retirementWorkerIdle: !busy && !worker.running && !candidate.readerBusy" in map
qml_binding_start = source.index("    readonly property bool retirementReady:", start)
qml_binding_end = source.index("    function captureRetirementState()", qml_binding_start)
assert qml_binding_start < qml_binding_end < end
functions = source[start:qml_binding_start] + source[qml_binding_end:end]
script = r"""
const assert=require("node:assert/strict");
const vm=require("node:vm");
const repo="/fixture/repo", key="owner/repo";
const branch={name:"main",head:"abc"};
const workspace={repositoryPath:repo,branchForName:n=>n===branch.name?branch:null};
const planner={repositoryPath:repo,plan:[]};
const executor={repositoryPath:repo,armedPlan:[]};
const submit={repositoryPath:repo,plan:[],armedPlan:[]};
const root={gitService:{repoRoot:repo,repoRemoteSlug:key},branchWorkspaceService:workspace,
    branchStackStore:{repositoryKey:key},stackPlanner:planner,stackExecutor:executor,
    stackSubmitService:submit,keyboardHost:{activeTextEditor:null},
    selectedBranch:"main",selectedSha:"abc",retirementRestoring:false};
const branchMap={retirementWorkerIdle:true,viewport:{scrollPosition:0,laneOffset:0}};
const branchStripFlick={contentX:0,moving:false};
const context={root,branchMap,branchStripFlick};
vm.createContext(context);
vm.runInContext(process.argv[1],context);
root.retirementServicesIdle=()=>vm.runInContext("retirementServicesIdle()",context);
const capture=()=>vm.runInContext("captureRetirementState()",context);
const restore=state=>{context.state=state;return vm.runInContext("restoreRetirementState(state)",context);};
const state=JSON.parse(JSON.stringify(capture()));
assert.equal(state.selectedBranch,"main");
assert.equal(Object.keys(state).length,5);
for(const [object,key,value] of [
    ...["mapOperatorActive","retirementManagerVisited","managementMode","managementMessage","managementArm",
        "pendingFocusBranch","pendingFocusSha","pendingRenameOld","pendingRenameNew","pendingDeleteBranch",
        "pendingCreateName","pendingCreateAnchor","pendingCreateMode","pendingWorkspaceBranch",
        "pendingWorkspaceAnchor","pendingWorkspacePath","mapCustodyController"].map(k=>[root,k,true]),
    [root.keyboardHost,"activeTextEditor",{}],[root.gitService,"repoRoot","/other"],
    [root.branchStackStore,"repositoryKey","other"],[workspace,"refreshing",true],[workspace,"actionBusy",true],
    [planner,"busy",true],[planner,"startBranch","main"],[planner,"plan",[{}]],
    ...["running","armed","pendingJournalId","pendingSnapshotRequest","snapshotPhase"].map(k=>[executor,k,true]),
    [executor,"armedPlan",[{}]],
    ...["previewBusy","submitBusy","armed","startBranch","pendingJournalId","pendingSnapshotRequest","snapshotPhase"].map(k=>[submit,k,true]),
    [submit,"plan",[{}]],[submit,"armedPlan",[{}]],
    ...["busy","faulted","activeLease","pendingLease","pendingResult","searchQuery","searchRequest","lastMatch"].map(k=>[branchMap,k,true]),
    [branchMap,"retirementWorkerIdle",false],[branchMap.viewport,"readerBusy",true],[branchMap.viewport,"bridgeFaulted",true],
    [branchMap.viewport,"scrollPosition",24],[branchMap.viewport,"laneOffset",1],
    [branchStripFlick,"contentX",10],[branchStripFlick,"moving",true],
    [root,"selectedSha","different"],[root,"selectedBranch","missing"]]){
    const old=object[key];object[key]=value;assert.equal(capture(),null,key);object[key]=old;
}
root.selectedBranch="";root.selectedSha="";
assert.equal(restore(state),true);assert.equal(root.selectedBranch,"main");
assert.equal(root.selectedSha,"abc");assert.equal(root.retirementRestoring,false);
branch.head="def";assert.equal(restore(state),false);branch.head="abc";
submit.armed=true;assert.equal(restore(state),false);submit.armed=false;
assert.equal(restore({...state,repositoryPath:"/other"}),false);
assert.equal(restore({...state,version:2}),false);
console.log("Branches retirement state: draft, stack, map, and identity guards PASS");
"""
result = subprocess.run(["node","-e",script,functions],capture_output=True,text=True,timeout=20)
assert result.returncode==0,result.stdout+result.stderr
print(result.stdout.strip())
