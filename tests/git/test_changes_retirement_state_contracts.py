#!/usr/bin/env python3
"""Execute production Changes retirement state functions with synthetic services."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/GitChangesView.qml").read_text()
start = source.index("    function captureRetirementState()")
end = source.index("    function baseWholeFileTransferEligible()", start)
assert 'onTransferOpenChanged:' in source and 'onSubModeChanged:' in source
script = r"""
const assert=require("node:assert/strict");
const vm=require("node:vm");
const repo="/fixture/repository";
const file={path:"src/file",unstaged:true,staged:false};
const changes={repositoryPath:repo,operationState:"NONE",conflictCount:0,
    previewPath:file.path,previewMode:"combined",files:[file]};
const lineTransferService={repositoryPath:repo};
const root={changesService:changes,gitService:{repoRoot:repo},
    transferService:{repositoryPath:repo},branchWorkspaceService:{repositoryPath:repo},
    conflictEditorService:{repositoryPath:repo,state:"READY"},
    keyboardHost:{activeTextEditor:null},subMode:"files",
    retirementEditingSurfaceVisited:false,transferOpen:false,armedAction:"",
    pendingFocusPath:"",selectedPath:file.path,selectedFile:file,
    diffMode:"combined",hunkMode:"worktree",selectedStashRef:"",
    stashMode:"all",stashRestoreIndex:false,selectedHunkIndex:-1,selectedLineIndex:-1};
const commitInput={text:""};
const context={root,lineTransferService,commitInput};
vm.createContext(context);
vm.runInContext(process.argv[1],context);
const capture=()=>vm.runInContext("captureRetirementState()",context);
const restore=state=>{context.state=state;return vm.runInContext("restoreRetirementState(state)",context);};
const state=JSON.parse(JSON.stringify(capture()));
assert.equal(Object.keys(state).length,5);
assert.equal(state.selectedPath,file.path);
for(const [object,key,value] of [
    [commitInput,"text","draft"],[root,"subMode","hunks"],
    [root,"retirementEditingSurfaceVisited",true],[root,"transferOpen",true],
    [root,"armedAction","discard"],[root,"pendingFocusPath","pending"],
    [root.keyboardHost,"activeTextEditor",{}],[root.gitService,"repoRoot","/other"],
    [root,"selectedStashRef","stash@{0}"],[root,"stashMode","staged"],
    [root,"stashRestoreIndex",true],[root,"selectedHunkIndex",0],[root,"selectedLineIndex",0],
    ...["commitAmend","commitSign","commitAllowEmpty","commitNoVerify"].map(k=>[root,k,true]),
    ...["refreshing","actionBusy","previewBusy","hunkBusy"].map(k=>[changes,k,true]),
    [changes,"operationState","REBASE"],[changes,"conflictCount",1],
    [changes,"previewPath","other"],[changes,"previewMode","word"],
    [changes,"files",[]],
    ...["previewBusy","transferBusy","hasPreview"].map(k=>[root.transferService,k,true]),
    ...["previewBusy","transferBusy","hasPreview"].map(k=>[lineTransferService,k,true]),
    [lineTransferService,"processPhase","EXECUTION"],[lineTransferService,"pendingJournalId","id"],
    [root.branchWorkspaceService,"refreshing",true],[root.branchWorkspaceService,"actionBusy",true],
    ...["loading","busy","loaded"].map(k=>[root.conflictEditorService,k,true]),
    [root.conflictEditorService,"state","CONFLICT"]]){
    const old=object[key];object[key]=value;assert.equal(capture(),null,key);object[key]=old;
}
const fresh={path:file.path,unstaged:false,staged:true};
changes.files=[fresh];
root.selectedFile=null;root.selectedPath="";root.armedAction="discard";
assert.equal(restore(state),true);
assert.equal(root.selectedFile,fresh);assert.equal(root.selectedPath,file.path);
assert.equal(root.armedAction,"");assert.equal(root.hunkMode,"staged");
changes.files=[];assert.equal(restore(state),true);assert.equal(root.selectedFile,null);
assert.equal(root.selectedPath,"");
changes.files=[fresh];changes.previewMode="word";
assert.equal(restore(state),true);assert.equal(root.selectedPath,"");
root.gitService.repoRoot="/other";assert.equal(restore(state),false);
root.gitService.repoRoot=repo;assert.equal(restore({...state,version:2}),false);
assert.equal(restore({...state,diffMode:"invalid"}),false);
console.log("Changes retirement state: drafts, operations, local line service and identity PASS");
"""
result = subprocess.run(["node","-e",script,source[start:end]],capture_output=True,text=True,timeout=20)
assert result.returncode==0,result.stdout+result.stderr
print(result.stdout.strip())
