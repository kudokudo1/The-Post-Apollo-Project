#!/usr/bin/env python3
"""TimeW SAVE UI source contract: primary SAVE has no preview prerequisite."""
from pathlib import Path
import ast
import re

root = Path(__file__).resolve().parents[2]
ui = (root / "widgets/TimeW.qml").read_text()
bridge = (root / "services/time/MachineSaveBridgeV2.py").read_text()
capturer = (root / "services/time/MachineCaptureSaveV2.py").read_text()
legacy = (root / "services/time/MachineCheckpointStore.py").read_text()

# Source QML is the existing real widget, not an alternative mock.
for value in (
    'id: machineCaptureViewport', 'id: machineCaptureScroll',
    'id: machineCaptureRail', 'id: machineSaveBridgeProcess',
    'machineRequestFullSave()', 'machineRequestCustomInspect()',
    'machineRequestCustomSave()', 'machineCustomReview',
    'machineCustomExcluded', 'machineCustomValidation',
    'machineCustomOpen', 'machineAdvancedOpen',
    'actionCaption: timew.machineSaveBridgeBusy', 'timew.machineRequestCustomSave();',
    'text: "LOCAL CLOCK // " + timew.clockReadoutText',
    'timew.machineRequestFullSave();',
    'timew.machineRequestCustomSave();',
    'onLeftClicked: timew.machineToggleCustomItem()',
    'onLeftClicked: timew.machineStepCustomInspect(-1)',
    'onLeftClicked: timew.machineStepCustomInspect(1)',
    'Quickshell.shellPath("services/time/MachineSaveBridgeV2.py")',
    'machineSaveBridgeProcess.write(',
    'flickable: machineCaptureScroll',
):
    assert value in ui, value
assert 'id: machineSaveButton' in ui and '? "Saving Desktop" : "Save Desktop"' in ui
assert 'id: machineAdvancedTimeSummary' in ui
assert 'machineSaveAdvancedOpen' not in ui
assert 'visible: timew.machineAdvancedOpen' in ui
# Save no longer has a separate Advanced gate. Stored Details retains diagnostics.
save_pane = ui.split("id: machineCaptureViewport", 1)[1].split(
    "id: machineStoredViewport", 1)[0]
restore_pane = ui.split("id: machineStoredViewport", 1)[1]
# Both Machine viewports extend the clip, not the content. Keep ink,
# pointer geometry, vertical clipping and the right scrollbar in place.
for pane, scroll in ((save_pane, "machineCaptureScroll"),
                     (restore_pane, "machineStoredScroll")):
    viewport = pane.split(f"id: {scroll}", 1)[1].split("spacing:", 1)[0]
    assert "anchors.leftMargin: -textGlowGutter" in viewport
    assert "VisualLanguage.textHashRadius" in viewport
    assert "timePageContent.anchors.margins - 1" in viewport
    assert "clip: true" in viewport
    assert f"x: {scroll}.textGlowGutter" in viewport
    assert f"width: Math.max(0, {scroll}.width - x)" in viewport
    assert f"flickable: {scroll}" in pane
assert "id: machineAdvancedTimeSummary" in save_pane
assert "machineBraveTabInput" not in save_pane
assert "machineComparisonBaselineButton" not in save_pane
assert "timew.machineAdvancedOpen" not in save_pane
assert "timew.machineAdvancedOpen" in restore_pane
assert "machineBraveTabInput" in restore_pane
assert "machineComparisonBaselineButton" in restore_pane
# Duplicate root properties are a QML loader fatal error, not just a style issue.
root_properties = re.findall(
    r"^    (?:readonly )?property\s+\w+\s+(\w+)\s*[:=]",
    ui, flags=re.MULTILINE)
assert root_properties, "Root QML properties unavailable"
assert len(root_properties) == len(set(root_properties)), "Duplicate TimeW root property"
assert root_properties.count("machineAdvancedOpen") == 1
assert root_properties.count("machineSaveAdvancedOpen") == 0
assert 'machineSaveBridgePayload + String.fromCharCode(10)' in ui
assert 'data.verification.status === "readback_verified"' in ui
assert 'data.verification.geometry === true' in ui
assert 'data.verification.legacy === true' in ui
assert 'SAVED + VERIFIED // ' in ui
assert 'SAVE MAY BE STORED // OPEN STORED TO CHECK' in ui
assert 'SAVE OUTCOME UNKNOWN // CHECK STORED BEFORE RETRY' in ui
assert 'machineVerifySelectedGeometry()' in ui
assert 'label: "VERIFY SAVED GEOMETRY"' in ui or '"VERIFY SAVED GEOMETRY"' in ui
assert 'machineGeometryVerifyStatus' in ui
assert 'machineSaveBridgeAction === "verify"' in ui
assert '"verify", machineGeometryVerifyId' in ui
assert '"machine-stored-geometry-verification"' in ui
assert '"geometry_verified"' in ui
assert '"legacy_only"' in ui
assert 'SAVED // GEOMETRY CHECK AVAILABLE IN STORED' in ui
assert 'VERIFY CHECKS SAVED DATA ONLY // DOES NOT TEST LIVE RESTORE' in ui
assert "inspect_checkpoint" in bridge
assert '"verify"' in bridge
assert '_verified_receipt' in bridge
assert '"readback_verified"' in bridge
assert '"saved_unverified"' in bridge
assert 'review: null, selection: null' in ui
assert 'review: review.review, selection: selected' in ui
assert 'MachineCaptureSaveV2' not in ui
assert 'MachineSaveBridgeV2' not in legacy
assert 'SCHEMA_VERSION = 1' in legacy

functions = {n.name for n in ast.parse(bridge).body if isinstance(n, ast.FunctionDef)}
assert {'inspect', 'save_request', '_decode_request', 'main'}.issubset(functions)
for token in ('MAX_REQUEST_BYTES = 65536',
              'namespace_factory=uuid.uuid4',
              '"restorable_identity_verified": False',
              '"review": {"namespace": namespace, "digest": geometry_digest(geometry)}',
              '"selection": selection'):
    assert token in bridge, token
assert 'stable_geometry(' in bridge
assert 'review_binding' in capturer
assert 'geometry_digest(geometry)' in capturer
assert 'CUSTOM SELECTION STALE' in capturer
assert '"-t", "command"' not in bridge
assert 'shell=True' not in bridge

# Check QML structural delimiter balance outside strings and comments.
# This is a lexical brace check, not a substitute for native Quickshell.
pairs = {'}': '{', ')': '(', ']': '['}
stack = []
mode = 'code'
i = 0
while i < len(ui):
    ch = ui[i]
    follow = ui[i+1] if i+1 < len(ui) else ''
    if mode == 'line':
        if ch == '\n':
            mode = 'code'
    elif mode == 'block':
        if ch == '*' and follow == '/':
            mode = 'code'
            i += 1
    elif mode in ('"', "'"):
        if ch == '\\':
            i += 1
        elif ch == mode:
            mode = 'code'
    elif ch == '/' and follow == '/':
        mode = 'line'
        i += 1
    elif ch == '/' and follow == '*':
        mode = 'block'
        i += 1
    elif ch in ('"', "'"):
        mode = ch
    elif ch in '{([':
        stack.append(ch)
    elif ch in '})]':
        assert stack and stack.pop() == pairs[ch], 'QML source delimiters mismatched'
    i += 1
assert not stack, 'QML source contains unmatched delimiters'
print('MACHINE UI // primary SAVE, optional bound CUSTOMIZE and original advanced controls PASS')
