#!/usr/bin/env python3
"""AppControl shared Main Mode migration invariants."""
from pathlib import Path
r = Path(__file__).resolve().parents[2]
source = (r / "widgets/AppControlW.qml").read_text()
mode = (r / "components/ModeButton.qml").read_text()
rail = source[source.index("id: modeButton"):source.index("// SEARCH / RESULTS PANE")]
assert rail.count("ModeButton {") == 1
assert "id: systemModeButton" in rail
for needle in ("onPointerMoved:", "onPointerExited:", "onWheel:", "onTriggered:",
               "customPrimaryGlowSource: index === appControlWindow.filesModeIndex ? modeCredenzaIcon : modeSymbol",
               "customPrimaryGlowSource: systemModeSymbol",
               "customLabelGlowSource: modeLabel",
               "favoritesFaceClickPulse = true", "fireKillRailOnce()",
               "sourceComponent: visible ? thermalIconComponent : undefined",
               "appControlWindow.switchMode(", "searchInput.forceActiveFocus()"):
    assert needle in rail, needle
# KILL's wider hover/firing faces change the centered wrapper width.
# Its only icon glow must share that moving parent. Other AppControl modes
# keep their existing default independent glow plane.
assert """primaryGlowHost:
                        index === appControlWindow.killModeIndex
                        ? modeSymbol.parent : null""" in rail
assert rail.count("primaryGlowHost:") == 2
assert "primaryGlowHost: systemModeSymbol.parent" in rail
assert rail.count("customPrimaryGlowSource: index === appControlWindow.filesModeIndex ? modeCredenzaIcon : modeSymbol") == 1

hash_glow = (r / "components/TextHashGlow.qml").read_text()
assert "sourceSharesGlowHost:" in hash_glow
assert "safeSource.parent === parent" in hash_glow
assert "sourceSharesGlowHost ? Qt.point(safeSource.x, safeSource.y)" in hash_glow
assert "safeSource.mapToItem(parent, 0, 0)" in hash_glow
assert "sourceAttached && parent !== null" in hash_glow
assert "id: modeMouse" not in rail and "id: systemModeMouse" not in rail
assert "RectangularShadow {" not in rail and "DropShadow {" not in rail
for n in ("signal pointerExited()", "signal wheel(var wheelEvent)",
          "onExited: modeButton.pointerExited()", "onWheel: function(wheelEvent)"):
    assert n in mode, n
print("AppControl Main Mode: PASS")

# DW6o: shared outer header leaves the three original body panes and their
# local mode/search/action contracts intact. Confirmation remains higher.
assert "id: appControlChrome" in source
assert "managed: true" in source
panel = (r / "components/AppControlPanel.qml").read_text()
assert "AppControlPanel {" in source
assert "standardHeight: 674 + managedHeaderHeight" in panel
assert "chassisResizeLocked: !menuOpen || destructiveConfirmOpen" in source
assert "tesseractResizeParent: appControlWindow.chassisCanGrow && !appControlWindow.chassisResizeLocked" in source
assert "onManagedResizeProgressRequested: tick => appControlWindow.requestChassisSizeTick(tick)" in source
assert source.count("anchors.topMargin: 12 + appControlWindow.managedHeaderHeight") == 3
assert "anchors.top: detailPane.top" in source
assert "anchors.top: resultsPane.top" in source
assert 'sizeOptions: [{ id: "fixed", label: "STANDARD" }]' in source
assert "if (!appControlWindow.destructiveConfirmOpen)" in source
assert "appControlChrome.dismissMenus()" in source
assert "z: 1003" in source
confirmation = (r / "widgets/appcontrol/DestructiveConfirmOverlay.qml").read_text()
assert "z: 9000" in confirmation
