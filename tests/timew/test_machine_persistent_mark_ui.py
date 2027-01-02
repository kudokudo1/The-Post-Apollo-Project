#!/usr/bin/env python3
"""MACHINE uses one named durable v2 SAVE, not a duplicate mark or session marker."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
qml = (ROOT / "widgets/TimeW.qml").read_text()
bridge = (ROOT / "services/time/MachineSaveBridgeV2.py").read_text()
timeline = (ROOT / "services/time/MachineTimelinePolicy.js").read_text()
legacy = (ROOT / "services/time/MachineCheckpointStore.py").read_text()
geometry = (ROOT / "services/time/MachineGeometryStoreV2.py").read_text()

for item in (
    'property string machineCheckpointDraft',
    'function machineSaveLabel()',
    'function machineRequestFullSave()',
    'onTextEdited: timew.machineCheckpointDraft = text',
    'id: machineSaveNameInput',
    'placeholderText: "DESKTOP CHECKPOINT // OPTIONAL NAME"',
    'maximumLength: 48',
    'objectName: "machineSaveButton"',
    'Save Desktop stores the current monitor, workspace and window geometry locally',
    'machineStoreStatus = "SAVED // GEOMETRY READBACK VERIFIED"',
    'data.verification.status === "readback_verified"',
    'SAVE MAY BE STORED // OPEN STORED TO CHECK',
    'SAVE OUTCOME UNKNOWN // CHECK STORED BEFORE RETRY',
    'SAVE BLOCKED // ',
    'timew.machineRequestFullSave();',
    'timew.machineRequestCustomSave();',
    'objectName: "machineCheckpointNoteSave"',
    'onSaveRequested: timew.machineSaveNotes()',
    'RESTORE DESKTOP',
):
    assert item in qml, item

for obsolete in ('NAME MOMENT // OPTIONAL', '"MARK NOW"',
                 'machinePersistentMark', 'machineRequestPersistentMark', 'machineSaveBridgeOrigin'):
    assert obsolete not in qml, obsolete
assert qml.count('objectName: "machineSaveNameInput"') == 1
assert qml.count('objectName: "machineSaveButton"') == 1
assert 'objectName: "machinePreviewButton"' not in qml
assert 'label: "PREVIEW"' not in qml
summary = qml.split('id: machineAdvancedTimeSummary', 1)[1].split('id: machineSaveNameInput', 1)[0]
assert summary.index('id: machineActivityRow') < summary.index('id: machinePrimaryCategoryRow') < summary.index('objectName: "machineCheckpointDivider"')
category_row = summary.split('id: machinePrimaryCategoryRow', 1)[1]
for kind in ('outputs','workspaces','windows'):
    assert f'kind: "{kind}"' in category_row
for token in ('selectedFillColor: Colors.yellow','selectedForegroundColor: Colors.magenta',
              'selectedBorderColor: Colors.magenta','timew.machineChoosePrimaryCategory(modelData.kind)'):
    assert token in category_row
assert 'available: !!timew.machineCustomReview' not in category_row
assert 'visible: timew.machineCustomOpen || timew.machinePrimaryPreviewOpen' not in category_row

label_fn = qml.split('function machineSaveLabel()', 1)[1].split('function machineRequestFullSave()', 1)[0]
assert 'machineCheckpointDraft.trim()' in label_fn
assert 'return name.length ? name : "DESKTOP CHECKPOINT";' in label_fn
save_fn = qml.split('function machineRequestFullSave()', 1)[1].split('function machineRequestCustomInspect()', 1)[0]
assert 'machineBeginSaveBridge("save"' in save_fn
assert 'label: machineSaveLabel(), review: null, selection: null' in save_fn
assert 'addMachineMarker(' not in save_fn
assert 'machineMarkers =' not in save_fn
assert 'machineMarkerNextId' not in save_fn
save_control = qml.split('id: machineSaveButton', 1)[1].split('onSaveRequested: {', 1)[1]
assert 'if (timew.machineCustomOpen && Object.keys(timew.machineCustomExcluded).length > 0)' in save_control
assert 'else\n                                        timew.machineRequestFullSave();' in save_control

# The named Save is a full geometry checkpoint and can be reopened
# through exactly the same atomic reader; no standalone MARK database writer.
assert 'return _verified_receipt(saved' in bridge
assert 'result = attach_mark_guarded(request, save_request(request))' in bridge
assert 'with checkpoint_lifecycle_lock()' in bridge and 'load_legacy(result["checkpoint"]["id"])' in bridge
assert 'request = _decode_request()' in bridge
assert 'load_geometry' in bridge
assert 'save_pair' in geometry
assert 'SCHEMA_VERSION = 1' in legacy
assert 'function createMarker' in timeline  # old session-only state preserved

assert qml.count('Process {') == 17
assert "id: machineM5PreviewProcess" in qml
assert "MachineV3LocalPreviewUiRead.py" in qml
assert qml.count('onTextEdited:') == 18
assert 'onTextEdited: timew.machineBraveTabDraft = text' in qml
roots = re.findall(r'^    (?:readonly )?property\s+\w+\s+(\w+)\s*[:=]',
                   qml, flags=re.MULTILINE)
assert roots and len(roots) == len(set(roots)), 'Duplicate QML root property'

# Basic QML delimiter balance cannot replace actual Quickshell runtime tests.
pairs = {')': '(', '}': '{', ']': '['}
stack, mode, i = [], 'code', 0
while i < len(qml):
    c = qml[i]
    n = qml[i + 1] if i + 1 < len(qml) else ''
    if mode == 'line':
        if c == '\n':
            mode = 'code'
    elif mode == 'block':
        if c == '*' and n == '/':
            mode = 'code'
            i += 1
    elif mode in ('"', "'"):
        if c == '\\':
            i += 1
        elif c == mode:
            mode = 'code'
    elif c == '/' and n == '/':
        mode = 'line'
        i += 1
    elif c == '/' and n == '*':
        mode = 'block'
        i += 1
    elif c in ('"', "'"):
        mode = c
    elif c == '/' and n == '/':
        mode = 'line'
        i += 1
    elif c == '/' and n == '*':
        mode = 'block'
        i += 1
    elif c in '({[':
        stack.append(c)
    elif c in ')}]':
        assert stack and stack.pop() == pairs[c], 'Unbalanced QML punctuation'
    i += 1
assert not stack
print('MACHINE SINGLE NAMED SAVE // durable SAVE wiring, legacy isolation and QML guards PASS')

# Capture is now the single canonical V2 Save; old UI is deliberately retired.
assert 'label: "SAVE V1 METADATA"' not in qml
assert 'placeholderText: "NAME THIS MOMENT"' not in qml
assert 'objectName: "machineSaveButton"' in qml
assert 'objectName: "machineExcludeButton"' in qml
assert 'objectName: "machinePrimaryCategoryRow"' in qml
