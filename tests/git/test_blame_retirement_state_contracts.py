#!/usr/bin/env python3
"""Execute exact Blame retirement functions without Git or Qt."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[2]
source=(ROOT/"widgets/GitBlameView.qml").read_text()
a=source.index("    function retirementRecordKey(")
b=source.index("    function numericLine(",a)
script=r"""
const assert=require("node:assert/strict"), vm=require("node:vm");
const row={sha:"abc",sourcePath:"src/file",startLine:1,endLine:4,originalStartLine:1};
const service={repositoryPath:"/repo",filePath:"src/file",revision:"HEAD",requestedStartLine:1,requestedEndLine:4,groups:[row],rows:[]};
const root={blameService:service,pathText:"draft",revisionText:"HEAD",startLineText:"2",endLineText:"5",groupedMode:true,selectedIndex:0,selectedRecord:()=>service.groups[root.selectedIndex]};
const provenanceList={moving:false,contentY:0,originY:0};
const context={root,provenanceList};vm.createContext(context);vm.runInContext(process.argv[1],context);
root.retirementRecordKey=(row,grouped)=>{context.row=row;context.grouped=grouped;return vm.runInContext("retirementRecordKey(row,grouped)",context);};
const capture=()=>vm.runInContext("captureRetirementState()",context);
const restore=state=>{context.state=state;return vm.runInContext("restoreRetirementState(state)",context);};
const state=capture();assert.equal(state.pathText,"draft");
service.busy=true;assert.equal(capture(),null);service.busy=false;
provenanceList.moving=true;assert.equal(capture(),null);provenanceList.moving=false;
provenanceList.contentY=20;assert.equal(capture(),null);provenanceList.contentY=0;
service.groups=[{sha:"other"},row];root.pathText="";assert.equal(restore(state),true);
assert.equal(root.pathText,"draft");assert.equal(root.selectedIndex,1);
service.groups=[];assert.equal(restore(state),true);assert.equal(root.selectedIndex,-1);
service.repositoryPath="/other";assert.equal(restore(state),false);
assert.equal(restore({...state,version:2}),false);
console.log("Blame retirement state PASS");
"""
result=subprocess.run(["node","-e",script,source[a:b]],capture_output=True,text=True,timeout=20)
assert result.returncode==0,result.stdout+result.stderr
print(result.stdout.strip())
