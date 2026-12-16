#!/usr/bin/env python3
"""Source contract: explicit reversible held desktop preview, no automatic selection."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
src = (root / "modules/HyperVoice.qml").read_text()
assert "property bool heldCompactPreview: false" in src
assert "ForestWorkspaceFrame {" in src
assert "forestWorkspacePresentation: root.heldCompactPreview" in src
assert "borderColor: Colors.magenta" in src
frame = (root / "components/ForestWorkspaceFrame.qml").read_text()
assert "WindowPanelFrame {" in frame
assert "ForestWorkspaceFrame 1.0 ForestWorkspaceFrame.qml" in (root / "components/qmldir").read_text()
for recipe in ("fillOpacity: forestWorkspacePresentation ? 0.97 : 1.0",
               "managedHeaderTop: forestWorkspacePresentation ? 11 : 12",
               "managedDividerTopGap: forestWorkspacePresentation ? 10 : 6",
               "managedBodyGap: forestWorkspacePresentation ? 0 : 10",
               "managedPopupCompactTop: forestWorkspacePresentation ? 56 : -1",
               "managedDividerColor: borderColor"):
    assert recipe in frame, recipe
selector = src.split("function applyPreviewMode(enabled, visibleRequest) {", 1)[1].split("\n    }", 1)[0]
idle = src.split("readonly property bool previewSwitchIdle:", 1)[1].split("function applyPreviewMode", 1)[0]
for guard in ("voiceSession.active", "voiceSession.blocked", "voiceInput.busy",
              "reviewedTranscript", "speech.busy", "speech.workerOutstanding", "speech.retirementUnknown",
              "compactAudioCoordinator.occupied", "compactAudioCoordinator.held",
              "heldPreviewOwner", "heldPreviewAttaching", "heldPreviewBound"):
    assert guard in idle, guard
assert "menuOpen !== visibleRequest || !previewSwitchIdle" in selector
assert "heldCompactPreview = enabled;" in selector
assert src.count("selectHeldCompactPreview(") == 1, "no default caller"
assert src.count("requestVisiblePreviewMode(") == 3, "only two explicit UI callers"
assert 'label: "MINI FOREST"' in src and 'label: "EXIT PREVIEW"' in src
assert "scroll.releaseInputFocus();\n                            root.requestVisiblePreviewMode(true);" in src
assert "onLeftClicked: root.requestVisiblePreviewMode(false)" in src
# One exit action, shared managed chrome at normal widths and body fallback.
assert src.count('objectName: "cherryExitPreview"') == 1
assert "managedHeaderExtras: previewActionsInChrome ? previewActions : null" in src
assert "managedHeaderTitleReserve: previewActionsInChrome ? 64 : 0" in src
assert "root.heldCompactPreview && width >= 470" in src
assert 'objectName: "cherryHeaderDiagnostics"' in src
assert "ForestWidgets.ForestDiagnosticsMenu {" in src
assert "checkEnabled: root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted" in src
assert "trailingActive: root.heldCompactPreview && !panel.previewActionsInChrome" in src
assert "trailingComponent: previewActions" in src
assert "ForestWidgets.ForestWorkshopButton {" in src
assert "ForestWidgets.ForestWorkshopMenu {" in src
assert "profileSupported: false" in src
assert "narrowActionRow: !panel.previewActionsInChrome" in src
shared_footer = (root / "components/ForestWorkspaceFooter.qml").read_text()
assert "height: VisualLanguage.forestFooterHeight + (narrowActionRow ? 6 : 0)" in shared_footer
footer = src.split("id: previewFooter",1)[1].split("id: compactPreviewLoader",1)[0]
assert 'leftText: root.developmentRequested ? "DEV CHAT // NOT SAVED" : "HELD // TEMPORARY DRAFTS"' in footer
assert "property bool allowDevelopmentChat: false" in src
assert "property bool developmentRequested: false" in src
assert 'onDevelopmentStartRequested: root.startDevelopmentChat(heldCompactSurface)' in src
assert 'allowDevelopmentChat: true' in (root / "shell.qml").read_text()
assert "anchors.bottom: parent.bottom" in footer
assert "anchors.bottom: previewFooter.top" in src
assert "previewHeader" not in src
assert "available: root.menuOpen && root.previewSwitchIdle" in src
assert "return applyPreviewMode(enabled, true);" in src
assert "return applyPreviewMode(enabled, false);" in src
assert src.count("heldCompactPreview =") == 1, "no automatic selection"
assert src.count("PanelWindow {") == 2, "preserve both existing windows"
assert src.count("Speech.HyperVoiceService {") == 1
assert src.count("Speech.HyperVoiceInputService {") == 1
assert src.count("Speech.HyperVoiceSession {") == 1
assert "menuOpen && !heldCompactPreview && voiceHostReady" in src
preview = src.split("id: compactPreviewLoader", 1)[1].split("id: legacyReaderBody", 1)[0]
for field in ("active: root.heldCompactPreview && root.menuOpen", "ForestUI.CherryCompactSurface {",
              "inputReady: false", "viewLease: null", "allowedActions: []"):
    assert field in preview, field
assert "onGestureRequested" not in preview
assert "localReaderObservation: root.localReaderMount" in preview
assert "return root.requestLocalReader(heldCompactSurface,c,action);" in preview
local = src.split("function requestLocalReader(", 1)[1].split("function retireLocalReader(", 1)[0]
assert '["READ","READ_SEEKABLE"].indexOf(action)<0' in local and 'action==="STOP_AUDIO"' in local
assert '"cherry-local-reader","VOICE",action,capture.text,true' in local
assert "localTransportComponent: readerTransport" in preview
assert "capture.revision!==view.currentRevision()" in local
assert "capture.text!==view.currentText()" in local
assert "return view.edit(\"\");" in local
assert "speech.stop();" in local
assert "heldCompactPreview: true" in (root / "shell.qml").read_text()
assert "onSurfaceRequested" not in preview
assert "visible: !root.heldCompactPreview" in src
assert "enabled: !root.heldCompactPreview" in src
assert "speech.speakSeekable(capture.text):speech.speak(capture.text)" in src
assert "sourceComponent:readerTransport" in src
assert "scroll.releaseInputFocus();\n                            speech.toggleEngine();" in src
assert "PromptTextEditor {" in src
assert "onLeftClicked: root.talkRequested(root.voiceConversationHost)" in src
assert "WlrLayershell.keyboardFocus: root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None" in src
print("CHERRY_DESKTOP_HELD_PREVIEW_SOURCE_PASS")
