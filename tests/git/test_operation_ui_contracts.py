#!/usr/bin/env python3
"""Focused contracts for the Git Operations / guarded Undo surface."""

from pathlib import Path
import json
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def require(path: str, needle: str, message: str) -> None:
    text = read(path)
    assert needle in text, f"{message}: missing {needle!r} in {path}"


def require_regex(path: str, pattern: str, message: str) -> None:
    text = read(path)
    assert re.search(pattern, text, re.S), f"{message}: {path}"


require(
    "widgets/GitOperationsView.qml",
    "operationJournal.reviewRows()",
    "Operations view must show repository-scoped journal summaries",
)
require(
    "widgets/GitOperationsView.qml",
    "recoveryService.preview(selectedRecord)",
    "Operations view must use the backend's real non-mutating Undo preview",
)
require(
    "widgets/GitOperationsView.qml",
    "BEFORE → AFTER",
    "Operations view must expose repository-time transition evidence",
)
require(
    "widgets/GitOperationsView.qml",
    "EXECUTE GUARDED UNDO",
    "Operations view must label Undo as guarded execution",
)
require_regex(
    "widgets/GitOperationsView.qml",
    r"enabled:.*root\.selectedPreview\.allowed.*!root\.recoveryService\.busy",
    "Undo control must only enable for a currently allowed preview",
)
view = read("widgets/GitOperationsView.qml")
assert "operationJournal.reviewUndoSelectionAt(selectedRow.sourceIndex, selectedRow.id)" in view
undo_button = view.split("id: undoMouse", 1)[1].split("onClicked:", 1)
assert len(undo_button) == 2
assert "&& !!root.selectedReview && !!root.selectedReview.selection" in undo_button[0]
assert "&& root.selectedPreview.allowed" in undo_button[0]
assert "&& !root.recoveryService.busy" in undo_button[0]
assert "root.recoveryService.executeSelected(root.selectedReview.selection);" in undo_button[1]
assert "recoveryService.execute(" not in view, "raw display rows may not carry Undo authority"

# Run the actual owner-selection and recovery entry methods. Only the backing
# row / receipt dependencies are fictional, so stale or copied tokens have
# to be refused by exactly the checks production uses.
owner = read("services/git/GitJournalClientCore.qml")
backend = read("services/git/GitOperationRecoveryService.qml")
selection_api = owner[owner.index("    function reviewUndoSelectionAt("):
                      owner.index("    function requestSelectedUndoJournal(")]
recovery_api = backend[backend.index("    function executeSelected("):
                       backend.index("    function executeRecoveryProcess(")]
js = r"""
const vm = require('node:vm');
const assert = require('node:assert/strict');
const record={status:"COMPLETE",undoState:"AVAILABLE"};
const staleReplacement={...record};
let retained=record, available=true, captures=0, rejected=0, allowed=true;
const authority={undoReview:new WeakMap(),instance:{isUniqueRetainedUndoRecord: actual => retained === actual},
    custody:{active:{}},lease:{},undo:null};
const state={authority,Custody:{owns:()=>available}, isInline:()=>available,
    repositoryPath:"/fixture",selectionEpoch:3,
    reviewRecordAt:(index,id)=>index===0&&id==="base"?retained:null,
    recoveryContext:()=>({}), recoveryStarted:()=>{},
    snapshotService:{capture:()=>{captures++; return "request";}},
    preview:actual=>({allowed:actual===record&&allowed, strategy:"fixture"}),
    recoveryFinished:(id,success)=>{assert.equal(success,false);rejected++;},
    busy:false};
vm.createContext(state);
vm.runInContext(SELECTION + RECOVERY,state);
state.operationJournal={
    acquireUndoAdmission:state.acquireUndoAdmission,
    releaseUndoAdmission:state.releaseUndoAdmission,
    get storageError() {return authority.error;}
};
const selection=state.reviewUndoSelectionAt(0,"base").selection;
assert.equal(state.executeSelected({...selection}),false,"copied token");
state.selectionEpoch++;
assert.equal(state.executeSelected(selection),false,"stale epoch");
state.selectionEpoch--;
state.repositoryPath="/other";
assert.equal(state.executeSelected(selection),false,"reselected repository");
state.repositoryPath="/fixture";
retained=staleReplacement;
assert.equal(state.executeSelected(selection),false,"same displayed ID, different retained record");
retained=record;
available=false;
assert.equal(state.executeSelected(selection),false,"no live owner");
available=true;
allowed=false;
assert.equal(state.executeSelected(selection),false,"current preview refused; release grant");
assert.equal(authority.undo,null);
assert.equal(captures,0);
assert.equal(rejected,6);
allowed=true;
assert.equal(state.executeSelected(selection),true,"current exact token");
assert.equal(captures,1);
assert.equal(state.pendingRecord,record);
assert.equal(state.pendingUndoAdmission.originalId,"base");
assert.equal(state.undoAdmissionCurrent(state.pendingUndoAdmission),true);
state.selectionEpoch++;
assert.equal(state.undoAdmissionCurrent(state.pendingUndoAdmission),false);
assert.equal(captures,1);
""".replace("SELECTION", json.dumps(selection_api)).replace("RECOVERY", json.dumps(recovery_api))
test = subprocess.run(["node", "-e", js], cwd=ROOT, capture_output=True, text=True, timeout=20)
assert test.returncode == 0, test.stdout + "\n" + test.stderr
require(
    "widgets/GitOperationsView.qml",
    'String(root.selectedPreview.reason || "")',
    "refused Undo must explain the backend refusal reason",
)
require(
    "widgets/GitW.qml",
    'root.gitView = "operations"',
    "GitW must expose an Operations camera",
)
require_regex(
    "widgets/GitW.qml",
    r"GitOperationsView \{.*operationJournal: operationJournalService.*recoveryService: operationRecoveryService",
    "Operations camera must use the shared journal and recovery backend",
)
require_regex(
    "widgets/GitW.qml",
    r'name: "OPERATIONS".*key: "operations".*symbol: "🏗".*available: true',
    "Operations must be a first-class Git mode",
)
require_regex(
    "widgets/GitW.qml",
    r'=== "operations".*root\.showGitOperations\(\)',
    "Operations selector must navigate to the Operations camera",
)

print("Git operation UI contracts: PASS")
