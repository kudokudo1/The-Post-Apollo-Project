#!/usr/bin/env python3
"""Execute exact Repository retirement state functions with synthetic objects."""
from pathlib import Path
import subprocess
ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/GitRepositoryView.qml").read_text()
start = source.index("    function captureRetirementState()")
end = source.index("    function selectRemote(index, row)", start)
functions = source[start:end]
script = r"""
const assert = require("node:assert/strict");
const vm = require("node:vm");
const repo = "/synthetic/repository";
const root = {
    repositoryService:{repositoryPath:repo,refreshing:false,actionBusy:false,
        tagRemoteCheckState:"UNCHECKED",remoteBranches:[{name:"origin/main"}]},
    branchWorkspaceService:{repositoryPath:repo,refreshing:false,actionBusy:false},
    gitService:{repoRoot:repo}, keyboardHost:{activeTextEditor:null},
    subModeOrder:["remotes","tags","worktrees","config","files","hooks","health"],
    subMode:"config", selectedRemoteIndex:-1, selectedRemoteName:"",
    selectedRemoteBranch:"origin/main", selectedTag:"",tagMode:"signed",
    selectedWorktreePath:"",selectedWorktreeLocked:false,projectFileKind:"attributes",
    selectedProjectLine:-1,selectedProjectText:"",selectedConfigKey:"",
    armedAction:"",configCategory:"sync"
};
const context = {root};
for (const id of ["remoteNameInput","remoteUrlInput","pushUrlInput","fetchSpecInput",
    "pushSpecInput","tagNameInput","tagTargetInput","tagMessageInput","tagRemoteInput",
    "configKeyInput","configValueInput","projectLineInput","projectFilterInput","configFilterInput"])
    context[id]={text:""};
context.tagTargetInput.text="HEAD";
context.tagRemoteInput.text="origin";
context.projectFilterInput.text="generated";
context.configFilterInput.text="fetch";
vm.createContext(context);
vm.runInContext(process.argv[1],context);
const capture = () => vm.runInContext("captureRetirementState()",context);
const restore = (state) => {context.state=state;return vm.runInContext("restoreRetirementState(state)",context);};
const state=JSON.parse(JSON.stringify(capture()));
assert.equal(state.repositoryPath,repo);
assert.equal(state.configFilter,"fetch");
assert.equal(state.projectFilter,"generated");
assert.equal(state.subMode,"config");
assert.equal(Object.keys(state).length,9);
for (const id of ["remoteNameInput","remoteUrlInput","pushUrlInput","fetchSpecInput",
    "pushSpecInput","tagNameInput","tagTargetInput","tagMessageInput","tagRemoteInput",
    "configKeyInput","configValueInput","projectLineInput"]) {
    const saved=context[id].text;
    context[id].text="unfinished";
    assert.equal(capture(),null,id+" draft blocks retirement");
    context[id].text=saved;
}
for (const [object,key,value] of [[root,"armedAction","delete"],[root,"selectedRemoteIndex",0],
    [root,"selectedRemoteName","origin"],[root,"selectedTag","v1"],
    [root,"selectedWorktreePath","/fixture"],[root,"selectedWorktreeLocked",true],
    [root,"selectedProjectLine",1],[root,"selectedProjectText","rule"],[root,"selectedConfigKey","user.name"],
    [root.repositoryService,"refreshing",true],[root.repositoryService,"actionBusy",true],
    [root.repositoryService,"tagRemoteCheckState","CHECKING"],
    [root.branchWorkspaceService,"refreshing",true],[root.branchWorkspaceService,"actionBusy",true],
    [root.keyboardHost,"activeTextEditor",{}],[root.gitService,"repoRoot","/other"]]) {
    const saved=object[key];object[key]=value;
    assert.equal(capture(),null,key+" blocks retirement");object[key]=saved;
}
root.subMode="remotes";root.selectedRemoteBranch="";root.tagMode="lightweight";
context.configFilterInput.text="";context.projectFilterInput.text="";
root.armedAction="never restore";
assert.equal(restore(state),true);
assert.equal(root.subMode,"config");assert.equal(root.tagMode,"signed");
assert.equal(root.selectedRemoteBranch,"origin/main");assert.equal(root.armedAction,"");
assert.equal(context.configFilterInput.text,"fetch");
root.repositoryService.remoteBranches=[];
assert.equal(restore(state),true);assert.equal(root.selectedRemoteBranch,"");
root.gitService.repoRoot="/other";root.subMode="health";
assert.equal(restore(state),false);assert.equal(root.subMode,"health");
root.gitService.repoRoot=repo;
assert.equal(restore({...state,version:2}),false);
assert.equal(restore({...state,subMode:"unknown"}),false);
console.log("Repository retirement state: draft, action, repository identity and restoration contracts PASS");
"""
result = subprocess.run(["node","-e",script,functions],capture_output=True,text=True,timeout=20)
assert result.returncode == 0, result.stdout + result.stderr
print(result.stdout.strip())

menu = (ROOT / "widgets/GitW.qml").read_text()
assert 'Quickshell.env("POST_APOLLO_GIT_REPOSITORY_RETIREMENT") !== "0"' in menu
start = menu.index("                    Loader {\n                        id: gitRepositoryViewLoader")
end = menu.index("                    Loader {\n                        id: gitHistoryViewLoader", start)
loader = menu[start:end]
assert "root.gitRepositoryRetirementCandidate && !root.menuOpen" in loader
assert "running: gitRepositoryViewLoader.retirementPending" in loader
assert "const state = loader.item.captureRetirementState();" in loader
assert "if (!state)\n                                    return;" in loader
assert loader.index("loader.retainedState = state;") < loader.index("loader.active = false;")
assert "item.restoreRetirementState(retainedState)" in loader
assert "repositoryService: gitRepositoryViewLoader.repositoryBackend" in loader
assert "gitService: gitRepositoryViewLoader.gitBackend" in loader
assert "branchWorkspaceService: gitRepositoryViewLoader.workspaceBackend" in loader
print("Repository production loader retirement gate and state custody: PASS")
