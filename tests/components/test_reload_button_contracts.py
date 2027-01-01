#!/usr/bin/env python3
"""Shared ReloadButton UI and TimeW resync owner contract (source-only)."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
RELOAD = (ROOT / "components/ReloadButton.qml").read_text(encoding="utf-8")
CLOSE = (ROOT / "components/CloseButton.qml").read_text(encoding="utf-8")
BASE = (ROOT / "components/ActionButton.qml").read_text(encoding="utf-8")
QMLDIR = (ROOT / "components/qmldir").read_text(encoding="utf-8")
TIME = (ROOT / "widgets/TimeW.qml").read_text(encoding="utf-8")


def require(token):
    assert token in RELOAD, f"ReloadButton missing {token!r}"


assert re.search(r"(?m)^ActionButton\s*\{", RELOAD)
assert "ReloadButton 1.0 ReloadButton.qml" in QMLDIR
# Close uses a sampled hash and Prism rim. Reload retains its semantic
# glyph and outline intensity, not a broad rectangular wash.
assert "contentGlowEnabled: true" in CLOSE
assert "softGlowEnabled: false" in CLOSE and "wideGlowEnabled: false" in CLOSE
assert "PrismBorderGlow {" in CLOSE

# Preserve TimeW geometry and the actual existing Unicode glyph, not a
# replacement emoji or a function that immediately resynchronizes the host.
for token in (
    "property color semanticColor: Colors.yellow",
    "property color hoverSurfaceColor: Colors.orange",
    "implicitWidth: 35", "implicitHeight: 32",
    "width: implicitWidth", "height: implicitHeight",
    'label: "⟳"', "labelPixelSize: 22", "contentPadding: 3",
    "acceptedButtons: Qt.LeftButton", 'Accessible.name: "Reload"',
    "destructive: false", "accentColor: semanticColor",
    "signal reloadRequested()",
    "onLeftClicked: reloadButton.reloadRequested()",
):
    require(token)

# The semantic glyph and border stay yellow while orange serves only as
# the hover/selected surface; press swaps to a yellow surface with black ink.
expected_colors = {
    "idleFillColor": "Colors.black",
    "hoverFillColor": "hoverSurfaceColor",
    "pressedFillColor": "accentColor",
    "selectedFillColor": "hoverSurfaceColor",
    "keyboardSelectedFillColor": "hoverSurfaceColor",
    "idleForegroundColor": "accentColor",
    "hoverForegroundColor": "accentColor",
    "pressedForegroundColor": "Colors.black",
    "selectedForegroundColor": "accentColor",
    "keyboardSelectedForegroundColor": "accentColor",
    "idleBorderColor": "accentColor",
    "hoverBorderColor": "accentColor",
    "pressedBorderColor": "Colors.black",
    "selectedBorderColor": "accentColor",
    "keyboardSelectedBorderColor": "accentColor",
}
for prop, value in expected_colors.items():
    assert re.search(rf"(?m)^\s*{prop}:\s*{re.escape(value)}\s*$", RELOAD), prop
for stage in ("idle", "hover", "pressed", "selected", "keyboardSelected"):
    for layer in ("ContentGlow", "SoftGlow", "WideGlow"):
        require(f"{stage}{layer}Color: accentColor")
for prop in (
    "idleBorderWidth: 1", "hoverBorderWidth: 1",
    "pressedBorderWidth: 1", "selectedBorderWidth: 1",
    "keyboardSelectedBorderWidth: 1",
    "radius: 0", "clip: false",
    "trackLabelGlowLocally: true", "contentGlowEnabled: true",
    "contentGlowRadius: 7", "contentGlowSamples: 7",
    "softGlowEnabled: true", "softGlowSpread: 3", "softGlowMargin: 0",
    "washSafePerimeter: true", "wideGlowEnabled: false", "wideGlowSpread: 10",
):
    require(prop)

# Pin the Reload-specific glyph and rim intensity independently from the
# Close visual. Legacy broad parameters are inactive in this recipe.
for prefix, values in (
    ("contentGlow", (.34,.72,1.,.72,.72)),
    ("softGlow", (.48,.70,1.,.70,.70)),
    ("wideGlow", (.22,.32,1.,.32,.32)),
):
    for suffix, expected in zip(("Idle","Hover","Pressed","Selected","KeyboardSelected"), values):
        key=prefix+suffix+"Opacity"
        match=re.search(rf"(?m)^\s*{key}:\s*([0-9.]+)\s*$",RELOAD)
        assert match and float(match.group(1))==expected, key

for token in (
    "property Item contentGlowSource:", "showLabel ? labelText : contentHost",
    "actionButton.contentGlowSource === labelText",
    "contentHost.x + labelText.x", "contentHost.y + labelText.y",
    "safeSource: actionButton.contentGlowSource",
):
    assert token in BASE, f"base glyph-sampling invariant missing {token!r}"

for forbidden in (
    "MouseArea {", "DropShadow {", "SafeDropShadow {",
    "RectangularShadow {", "TimeSettings.", "menuOpen =",
    "quickshell --", "Process {", "onTriggered:",
):
    assert forbidden not in RELOAD, f"shared button owns forbidden behavior {forbidden!r}"

header = TIME.split("id: timeHeaderExtras", 1)[1].split("id: chassis", 1)[0]
assert header.count("ReloadButton {") == 1
assert 'id: syncButton' in header
assert 'semanticColor: Colors.yellow' in header
assert 'hoverSurfaceColor: Colors.orange' in header
assert 'Accessible.name: "Time resync options"' in header
assert 'selected: timew.resyncPopupOpen' in header
assert 'onReloadRequested: timew.toggleResyncPopup()' in header
assert "onLeftClicked: timew.toggleResyncPopup()" not in header
assert "function toggleResyncPopup()" in TIME
assert "TimeSettings.prepareResync();" in TIME
assert "function dismissResyncPopup()" in TIME
assert "width: implicitWidth" in header
assert "managedHeaderExtrasItem: timeHeaderExtras" in TIME
assert "parent: timewFrame.managedHeaderExtrasHost" in header
frame = (ROOT / "components/WindowPanelFrame.qml").read_text(encoding="utf-8")
chrome = (ROOT / "components/WidgetChrome.qml").read_text(encoding="utf-8")
assert "externalExtras: panelFrame.managedHeaderExtrasItem" in frame
assert "root.externalExtras.implicitWidth" in chrome
assert "CrossCloseButton {" not in TIME
assert "onManagedCloseRequested: timew.menuOpen = false" in TIME
assert "CrossCloseButton {" in chrome
assert "onCloseRequested: root.closeRequested()" in chrome

print("Shared ReloadButton semantic colors, wash-safe rim and TimeW wiring: PASS")

# Managed headers and process restart must not reinstate a broad shadow.
chrome = (ROOT / "components/WidgetChrome.qml").read_text()
managed = chrome.split("ReloadButton {", 1)[1].split("Loader {", 1)[0]
assert "washSafePerimeter:" not in managed
process = (ROOT / "widgets/appcontrol/TaskManagerView.qml").read_text()
restart = process.split("id: taskRestartAction", 1)[1].split("onHoverEntered:",1)[0]
assert "wideGlowEnabled: false" in restart

app = (ROOT / "widgets/AppControlW.qml").read_text()
app_restart = app.split("id: appRestartAction",1)[1].split("id: appFreezeAction",1)[0]
assert "semanticColor: Colors.yellow" in app_restart
assert "washSafePerimeter:" not in app_restart and "wideGlowEnabled:" not in app_restart
assert "appControlWindow.restartSelectedApplication();" in app_restart
