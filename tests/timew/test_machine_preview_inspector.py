#!/usr/bin/env python3
"""MACHINE preview inspector must not introduce writes or automatic capture."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
window = (root / "widgets/TimeW.qml").read_text(encoding="utf-8")
assert 'property string machineInspectKind: "outputs"' in window
assert 'property int machineInspectIndex: 0' in window
assert 'function selectMachineInspectKind(kind)' in window
assert 'function stepMachineInspect(delta)' in window
for kind in ('"outputs"', '"workspaces"', '"windows"'):
    assert kind in window
assert 'machineInspectIndex = 0;' in window
assert 'onLeftClicked: timew.requestMachineCapturePreview()' in window
assert 'function restoreDesktop(' not in window
assert 'FileView {' not in window
assert 'JsonAdapter {' not in window
print("TIMEW MACHINE INSPECTOR: SOURCE CONTRACT PASS")

# Capture is now the single canonical V2 Save; old UI is deliberately retired.
assert 'label: "SAVE V1 METADATA"' not in window
assert 'placeholderText: "NAME THIS MOMENT"' not in window
assert 'objectName: "machineSaveButton"' in window
assert 'objectName: "machineExcludeButton"' in window
assert 'objectName: "machinePrimaryCategoryRow"' in window
