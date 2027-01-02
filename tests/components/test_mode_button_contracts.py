#!/usr/bin/env python3
"""Static Main Mode component contracts; runtime/visual testing remains separate."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COMP = ROOT / "components"
mode = (COMP / "ModeButton.qml").read_text(encoding="utf-8")
close = (COMP / "ModeButtonCloseHalo.qml").read_text(encoding="utf-8")
wide = (COMP / "ModeButtonWideHalo.qml").read_text(encoding="utf-8")
hash_glow = (COMP / "TextHashGlow.qml").read_text(encoding="utf-8")
recipes = (COMP / "VisualLanguage.qml").read_text(encoding="utf-8")
qmldir = (COMP / "qmldir").read_text(encoding="utf-8")

assert "ModeButton 1.0 ModeButton.qml" in qmldir
assert not (COMP / "ModeButton.qml.template").exists()
assert "default property alias contentData: customContentHost.data" in mode
for token in (
    "property bool customArtwork: false",
    "property bool horizontalContent: false",
    "property bool textOnly: false",
    "property bool keyboardActive: false",
    "property bool keyboardSelected: false",
    "property bool heldHoverPaint: false",
    "heldHoverPaint || (keyboardActive ? keyboardSelected : pointerInside)",
    "readonly property bool secondaryHovered:",
    "keyboardActive && pointerInside && !keyboardSelected",
    "onPositionChanged: modeButton.pointerMoved()",
    "onClicked: mouse=>{modeButton.activationModifiers=mouse.modifiers;modeButton.triggered();modeButton.activationModifiers=Qt.NoModifier}",
    "enabled: modeButton.interactive",
    "acceptedButtons: Qt.LeftButton",
    "property bool bordered: false",
    "property real borderThickness: 1",
    "property color idleFillColor: Colors.black",
    "property color selectedFillColor: Colors.yellow",
    "property color hoveredFillColor: Colors.yellow",
    "property color pressedFillColor: Colors.magenta",
    "property color pressedBorderColor: Colors.black",
    "property color perimeterGlowColor:",
    "selected && !heldHoverPaint ? selectedPrimaryColor",
    ": settingsIdleRimGlow && !hovered && !pressed ? idlePrimaryColor : hoverPrimaryColor",
    "color: modeButton.fixedArtworkCaption ? Colors.white : modeButton.textOnly",
    "quietOpacity: modeButton.textOnly",
    "requestedVisible: modeButton.primaryGlowEnabled",
    "requestedVisible: modeButton.labelGlowEnabled",
    "modeButtonRecipe: true",
    "ModeButtonCloseHalo {",
    "ModeButtonWideHalo {",
    "safeSource: modeButton.primaryGlowSource",
    "safeSource: modeButton.labelGlowSource",
):
    assert token in mode, f"Main Mode component missing: {token}"
# Apollo Hub uses default ModeButton artwork. Keep glows in the independent
# content plane (never inside the Grid, which would lay them out as cells),
# but follow the live icon and caption positions reactively.
HUB = (ROOT / "widgets/ApolloHubW.qml").read_text(encoding="utf-8")
for needle in ("property bool trackDefaultGlowsLocally: true",
               "id: defaultArtworkGrid",
               "defaultArtworkGrid.x",
               "defaultArtworkGrid.y",
               "((modeButton.textOnly || modeButton.visualArtwork) ? defaultLabel.x : defaultIcon.x)",
               "((modeButton.textOnly || modeButton.visualArtwork) ? defaultLabel.y : defaultIcon.y)",
               "defaultLabel.x",
               "defaultLabel.y"):
    assert needle in mode, f"Missing reactive default main-mode glow: {needle}"
# Keep all four x/y placement expressions guarded by the original
# ModeButton content effect plane. A caller with a custom effect host must
# retain the established sourceOrigin path instead of using Grid coordinates
# relative to the wrong parent.
# The approved multi-color Settings artwork is rendered once without a
# recolored sampled icon; when a caption exists, its own local glow follows it.
assert "visualArtwork ? (defaultLabel.visible ? defaultLabel : null) : textOnly ? defaultLabel : defaultIcon" in mode
assert "(textOnly || visualArtwork) ? null : defaultLabel" in mode
assert ": magickArtwork&&!textOnly ? null" in mode
assert ": magickArtwork&&!textOnly ? defaultLabel" in mode
assert "readonly property bool visualArtwork: importantArtwork || magickArtwork" in mode
assert "source:active?Qt.resolvedUrl(\"MagickArtwork.qml\"):\"\"" in mode
assert "active: modeButton.settingsArtwork && !modeButton.customArtwork" in mode
assert "sourceComponent: SettingsControlArtwork {" in mode and "activeInk: modeButton.settingsInkActive" in mode
assert "sourceComponent: ImportantClockArtwork {" in mode and "angles: modeButton.clockAngles" in mode
assert mode.count("pressedInk: modeButton.ordinaryArtworkInteraction && modeButton.pressed")==2
assert "property var clockAngles: null" in mode
assert "visible: !modeButton.textOnly && !modeButton.visualArtwork" in mode
assert mode.count("modeButton.effectivePrimaryGlowHost === contentLayer") == 2
assert mode.count("modeButton.effectiveLabelGlowHost === contentLayer") == 2
assert mode.count(": sourceOrigin.x") == 2
assert mode.count(": sourceOrigin.y") == 2
assert mode.count("&& !modeButton.customArtwork && sourceAttached") == 4
assert "trackDefaultGlowsLocally: true" in HUB
assert HUB.count("trackDefaultGlowsLocally: true") == 1

assert "implicitWidth:" not in mode and "implicitHeight:" not in mode
assert "pressed ? pressedBorderColor" in mode
assert "primaryHovered ? hoveredFillColor" in mode
assert "selected ? selectedFillColor" in mode
assert "selected ? selectedPrimaryColor" in mode
assert "hovered ? hoverPrimaryColor" in mode
assert "hovered ? hoverPrimaryColor" in mode
for effect, spread, z in ((close, "modeCloseSpread", "-1"), (wide, "modeWideSpread", "1")):
    assert f"spread: VisualLanguage.{spread}" in effect
    assert f"z: {z}" in effect
    assert "modeHaloPressedStrength" in effect
    assert "modeHaloSelectedStrength" in effect
    assert "modeHaloHoverStrength" in effect
    assert "glowStrength:" in effect
for token in ("property bool modeButtonRecipe: false", "property bool modeSelected: false",
              "property bool modeHovered: false", "modeIconIdleRadius",
              "modeIconSelectedSamples", "modeIconIdleOpacity", "safeSource.mapToItem"):
    assert token in hash_glow, f"TextHashGlow missing: {token}"
for token in (
    "modeIconIdleOpacity: 0.45", "modeIconHoverOpacity: 0.75",
    "modeIconPressedOpacity: 0.95", "modeIconSelectedOpacity: 1.00", "modeIconIdleRadius: 10",
    "modeIconHoverRadius: 14", "modeIconSelectedRadius: 18",
    "modeIconIdleSamples: 7", "modeIconHoverSamples: 9",
    "modeIconSelectedSamples: 17", "modeCloseSpread: 3",
    "modeWideSpread: 10", "modeHaloColor: Colors.orange",
    "modeLabelIdleOpacity: 0.34", "modeLabelActiveOpacity: 0.48",
    "modeLabelPressedOpacity: 0.42", "modeLabelGlowIdleOpacity: 0.06",
    "modeLabelGlowActiveOpacity: 0.10",
):
    assert token in recipes, f"Main Mode recipe missing: {token}"
print("Main Mode button contracts: PASS")

assert "modePressed: modeButton.pressed" in mode
assert "property bool modePressed: false" in hash_glow
assert ": modePressed ? VisualLanguage.modeIconPressedOpacity" in hash_glow
assert "modeLabelGlowRadius: 5" in recipes
assert "modeLabelGlowSamples: 7" in recipes
print("Main Mode illumination hierarchy: PASS")
