#!/usr/bin/env python3
"""Source contract only: the existing desktop module keeps a dormant compact mount."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
src = (root / "modules/HyperVoice.qml").read_text()
assert "property bool heldCompactPreview: false" in src
selector = src.split("function selectHeldCompactPreview(enabled) {", 1)[1].split("\n    }", 1)[0]
for guard in ("menuOpen", "voiceSession.active", "voiceSession.blocked", "voiceInput.busy",
              "reviewedTranscript", "speech.busy", "speech.workerOutstanding", "speech.retirementUnknown"):
    assert guard in selector, guard
assert "heldCompactPreview = enabled;" in selector
assert src.count("selectHeldCompactPreview(") == 1, "no default caller"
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
assert "onSurfaceRequested" not in preview
assert "visible: !root.heldCompactPreview" in src
assert "enabled: !root.heldCompactPreview" in src
assert "onLeftClicked: speech.speak(editor.text)" in src
assert "onLeftClicked: root.talkRequested(root.voiceConversationHost)" in src
assert "WlrLayershell.keyboardFocus: root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None" in src
print("CHERRY_DESKTOP_HELD_PREVIEW_SOURCE_PASS")
