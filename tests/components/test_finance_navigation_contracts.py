#!/usr/bin/env python3
"""Source contracts for FinanceW navigation and icon controls."""

from pathlib import Path

root = Path(__file__).resolve().parents[2]
menu = (root / "widgets/FinanceW.qml").read_text(encoding="utf-8")
glyphSource = (root / "widgets/FinanceBudgetGlyph.qml").read_text(encoding="utf-8")
shared_close = (root / "components/CloseButton.qml").read_text(encoding="utf-8")

main_modes = [
    ('"banking"', '"Banking"', '"₊˚⋆🏛⊹"'),
    ('"budget"', '"Budget"', '"⋆$🗓₊˚"'),
    ('"market"', '"Market"', '"₊˚$🗠๋࣭⭑"'),
    ('"radar"', '"Radar"', '"࣪ ˖(˓🛰₊˚⊹"'),
    ('"research"', '"Research"', '"⋆˚🗃₊"'),
    ('"strategies"', '"Strategies"', '"˙°⚖︎๋࣭⭑"'),
    ('"safety"', '"Safety"', '"🛡๋࣭⭑"'),
    ('"agentic"', '"Agentic"', '"⋆˚⚡︎๋࣭⭑"'),
    ('"later-shop"', '"Later"', '"🛍"'),
    ('"later-print"', '"Later"', '"🖨"'),
]
sub_modes = [
    ('"budget"', '"Budget"', '"˗ˋˏ˖⛁⛀๋࣭⭑ˎˊ˗"'),
    ('"reports"', '"Reports"', '"₊˚$🗠๋࣭⭑"'),
    ('"schedules"', '"Schedules"', '"⋆$🗓₊˚"'),
]
for key, label, glyph in main_modes + sub_modes:
    assert f"id: {key}, name: {label}, icon: {glyph}" in menu, (key, glyph)
assert menu.count("future: true") == 2
assert 'interactive: !modelData.future' in menu
assert 'primaryGlowEnabled: !modelData.future' in menu
assert 'if (mainModes[i].id === id && !mainModes[i].future)' in menu
assert 'property string selectedMainMode: "budget"' in menu
assert 'property string selectedBudgetSubMode: "budget"' in menu
assert "onTriggered: {" in menu
assert "root.selectMainMode(modelData.id);" in menu
assert "onLeftClicked: {" in menu
assert "root.selectedBudgetSubMode = modelData.id;" in menu
assert "root.keyboardOwnershipRequested();" in menu

# Reuse the standard controls instead of introducing custom MouseAreas.
assert menu.count("ModeButton {") == 1
# Existing controls plus local-draft actions, ALLOCATE and CHECK WRITE LOCK.
# Navigation grammar remains unchanged. The ONE modal input shield is
# limited to the read-only diagnostics backdrop; it must not be used as
# a second navigation button or a finance write control.
# Two safe CURSOR A/B samples and the Budget Simple/Advanced selector
# extend the existing 20-control baseline. All real finance actions remain.
# M8 adds one read-only CANDIDATES action; M2c adds one Simple-mode
# read-only MOVE MONEY PREVIEW action without a writer or custom MouseArea.
assert menu.count("ActionButton {") == 25
assert menu.count('keyboardActivationSignal: "leftClicked"') >= 2
assert 'property string selectorPreviewActive: "a"' in menu
assert menu.count("ResizeButton {") == 0
assert menu.count("ResizeCubeButton {") == 0
assert menu.count("CloseButton {") == 0
assert menu.count("MouseArea {") == 1
backdrop = menu[menu.index("id: financeDiagnosticsBackdrop"):
                menu.index("id: financeDiagnosticsPane")]
assert "z: 89" in backdrop
assert "acceptedButtons: Qt.AllButtons" in backdrop
assert "onPressed: function(mouse) { mouse.accepted = true; }" in backdrop
assert "onWheel: function(wheel) { wheel.accepted = true; }" in backdrop
assert "onClicked" not in backdrop
assert "financeWrite" not in backdrop

# Canonical managed header preserves original owner close and mode identity.
chrome = (root / "components/WidgetChrome.qml").read_text(encoding="utf-8")
assert "managed: true" in menu
assert "managedHeaderExtrasItem: financeHeaderExtras" in menu
assert "parent: financeFrame.managedHeaderExtrasHost" in menu
assert "managedBodyItem: financeBody" in menu
assert "parent: financeFrame.managedBodyHost" in menu
assert 'widgetHeading: "FINANCE // " + root.mainModeName().toUpperCase()' in menu
assert "managedHeadingColor: Colors.magenta" in menu
assert "managedDividerColor: Colors.cyan" in menu
assert "onManagedCloseRequested: root.menuOpen = false" in menu
assert chrome.count("CrossCloseButton {") == 1
assert chrome.count("ResizeCubeButton {") == 1
assert 'label: "×"' in shared_close
assert "height: width * 16 / 17" in shared_close
for marker in ("contentGlowPressedOpacity: 1.0", "softGlowPressedOpacity: 1.0", "wideGlowPressedOpacity: 1.0"):
    assert marker in shared_close
assert "id: mainModeRail" in menu
assert "id: budgetSubRail" in menu
assert 'visible: root.selectedMainMode === "budget"' in menu

# Main and Budget sub-mode icon artwork uses Gohu, with fit to avoid
# truncating decorated glyphs in the narrow 9:16 panel.
assert "NotoText {" not in menu
assert "Item {\n                            id: mainIconSlot" in menu
assert "Item {\n                                id: mainIcon" in menu
assert "FinanceBudgetGlyph {\n                                id: subIcon" in menu
assert "id: subGlowMask" in menu and "safeSource: subGlowMask" in menu
assert "id: mainGlyphParts" in menu
assert "id: subGlyphParts" in glyphSource
assert "GohuText {" in menu
assert "font.pixelSize: 24" in menu
assert "font.pixelSize: 22" in glyphSource
assert menu.count("fontSizeMode: Text.Fit") == 1 and glyphSource.count("fontSizeMode: Text.Fit") == 1
assert "minimumPixelSize: 15" in menu
assert "minimumPixelSize: 12" in glyphSource
assert 'id: mainModeLabel' in menu
assert 'customLabelGlowSource: mainModeLabel' in menu
assert 'labelGlowEnabled: !modelData.future' in menu
assert 'color: mainModeButton.pressed ? Colors.black : Colors.white' in menu
assert 'mainModeButton.selected || mainModeButton.hovered' in menu
assert '? 0.48 : 0.34' in menu

# Existing core ornament sizes are unchanged; Banking uses the same
# centered segmented-icon method with its own 30px temple core.
segmented = {
    '"banking"': ("₊˚⋆", "", "🏛", "⊹", "₊˚⋆🏛⊹"),
    '"market"': ("₊˚", "$", "🗠๋࣭", "⭑", "₊˚$🗠๋࣭⭑"),
    '"radar"': ("࣪ ˖(˓", "", "🛰", "₊˚⊹", "࣪ ˖(˓🛰₊˚⊹"),
    '"strategies"': ("˙°", "", "⚖︎๋࣭", "⭑", "˙°⚖︎๋࣭⭑"),
    '"safety"': ("", "", "🛡๋࣭", "⭑", "🛡๋࣭⭑"),
    '"agentic"': ("⋆˚", "", "⚡︎๋࣭", "⭑", "⋆˚⚡︎๋࣭⭑"),
}
for key, (pre, dollar, core, post, full) in segmented.items():
    assert pre + dollar + core + post == full
    dollar_field = f'dollar: "{dollar}", ' if dollar else ""
    assert (f'prefix: "{pre}", ' + dollar_field
            + f'core: "{core}", suffix: "{post}"') in menu, key
for pre, dollar, core, post, full in (
    ("˗ˋˏ˖", "", "⛁⛀๋࣭", "⭑ˎˊ˗", "˗ˋˏ˖⛁⛀๋࣭⭑ˎˊ˗"),
    ("₊˚", "$", "🗠๋࣭", "⭑", "₊˚$🗠๋࣭⭑"),
):
    assert pre + dollar + core + post == full
    dollar_field = f'dollar: "{dollar}", ' if dollar else ""
    assert (f'prefix: "{pre}", ' + dollar_field
            + f'core: "{core}", suffix: "{post}"') in menu

# Market and Reports dollars now have the same Gohu font setting as
# Main Budget's $; chart symbols retain 34px and 31px sizes.
assert menu.count('dollar: "$"') == 2
assert menu.count('text: modelData.dollar || ""') == 1
assert glyphSource.count('text: subIcon.modelData.dollar || ""') == 1
assert menu.count("visible: !!modelData.dollar") == 1
assert glyphSource.count("visible: !!subIcon.modelData.dollar") == 1
# The 24px dollar stays vertically centered with the core chart; all
# ornaments retain their original sizes and combining glyphs.
for row_id, owner, field in (("mainGlyphParts", menu, "modelData"),
                              ("subGlyphParts", glyphSource, "subIcon.modelData")):
    start = owner.index("id: " + row_id)
    after = owner.index('visible: !!'+field+'.dollar', start)
    dollar_block = owner[after:owner.index("}", after)]
    assert "anchors.verticalCenter: parent.verticalCenter" in dollar_block, row_id
assert menu.count("anchors.verticalCenter: parent.verticalCenter") >= 2
assert menu.count("font.pixelSize: 24") + glyphSource.count("font.pixelSize: 24") == 3  # main Budget + two dollar glyphs
assert 'font.pixelSize: modelData.coreSize || 34' in menu
assert 'font.pixelSize: 31' in glyphSource
for size in (31, 15, 12):
    assert f"font.pixelSize: {size}" in (menu + glyphSource)
assert "font.pixelSize: modelData.coreSize || 34" in menu
for ident, size in (("banking", 30), ("radar", 30), ("strategies", 28), ("safety", 28)):
    row = next(line for line in menu.splitlines()
               if f'id: "{ident}", name:' in line)
    assert f'coreSize: {size}' in row, (ident, row)
for ident in ("market", "agentic"):
    row = next(line for line in menu.splitlines()
               if f'id: "{ident}", name:' in line)
    assert "coreSize:" not in row, (ident, row)
assert menu.count("coreSize:") == 4
assert "scale: Math.min(1, mainIcon.width" in menu
assert "scale: Math.min(1, subIcon.width" in glyphSource

# AppControl-like borderless main rail and a shared geometric center.
# The core must be centered regardless of asymmetrical ornaments.
main_rail = menu[menu.index("// MAIN MODE:"):menu.index("id: mainRailDivider")]
assert "width: 102" in main_rail
assert "spacing: 8" in main_rail
assert "height: 55" in main_rail
assert "bordered: false" in main_rail
assert "bordered: true" not in main_rail
assert "id: mainModeContent" in main_rail
assert "anchors.centerIn: parent" in main_rail
assert "id: mainCoreGlyph" in main_rail
assert "id: mainLeadingGlyphs" in main_rail
assert "id: mainTrailingGlyph" in main_rail
assert "anchors.right: mainCoreGlyph.left" in main_rail
assert "anchors.left: mainCoreGlyph.right" in main_rail
assert "2 * Math.max(mainLeadingGlyphs.implicitWidth," in main_rail
assert "mainTrailingGlyph.implicitWidth)" in main_rail
assert "anchors.horizontalCenter: parent.horizontalCenter" in main_rail
assert "id: mainModeLabel" in main_rail
assert "customPrimaryGlowSource: mainIcon" in main_rail
assert "customLabelGlowSource: mainModeLabel" in main_rail
# Each source and its TextHashGlow must share a directly owned coordinate
# plane, so mapToItem() cannot leave stale icon/label shadows scattered
# when button contents are centered, resized, or reflowed.
assert "primaryGlowHost: mainIconSlot" in main_rail
assert "labelGlowHost: mainModeLabelSlot" in main_rail
assert "id: mainIconSlot" in main_rail
assert "id: mainModeLabelSlot" in main_rail
assert "height: 31" in main_rail
assert "height: mainModeLabel.implicitHeight" in main_rail
assert "height: parent.height" in main_rail
assert main_rail.count("customPrimaryGlowSource: mainIcon") == 1
assert main_rail.count("customLabelGlowSource: mainModeLabel") == 1
assert main_rail.count("primaryGlowHost: mainIconSlot") == 1
assert main_rail.count("labelGlowHost: mainModeLabelSlot") == 1
# Do not introduce additional shadows or flatten the shared close/wide halo.
assert "SafeDropShadow {" not in main_rail
assert "TextHashGlow {" not in main_rail
assert "RectangularShadow {" not in main_rail
# Ornaments are vertically centered relative to the larger core glyph
# while retaining the 15/12 px small decorations and original source strings.
for row_id, ornament_px, expected_color in (
    ("mainGlyphParts", 15, "mainModeButton.primaryColor"),
    ("subGlyphParts", 12, "subIcon.ink"),
):
    owner = menu if row_id == "mainGlyphParts" else glyphSource
    row = owner[owner.index("id: " + row_id):]
    for ornament in ("prefix", "suffix"):
        marker = 'text: ' + ("modelData." if row_id == "mainGlyphParts" else "subIcon.modelData.") + ornament + ' || ""'
        pos = row.index(marker)
        block = row[row.rfind("GohuText {", 0, pos):row.index("}", pos)]
        expected_anchor = (
            "anchors.verticalCenter: mainCoreGlyph.verticalCenter"
            if row_id == "mainGlyphParts" and ornament == "suffix"
            else "anchors.verticalCenter: parent.verticalCenter"
        )
        assert expected_anchor in block, (row_id, ornament)
        assert f"font.pixelSize: {ornament_px}" in block, (row_id, ornament)
        assert f"color: {expected_color}" in block, (row_id, ornament)
assert (menu + glyphSource).count('anchors.verticalCenter: parent.verticalCenter') >= 5
assert "anchors.verticalCenter: mainCoreGlyph.verticalCenter" in menu


# Permanent Omnitrix vertical line with independent, source-safe glow.
divider = menu[menu.index("id: mainRailDivider"):menu.index("id: workArea")]
assert "width: 2" in divider
assert "color: Colors.omnitrix" in divider
assert "id: mainRailDividerGlow" in divider
assert "safeSource: mainRailDivider" in divider
assert "radius: 10" in divider
assert "samples: 21" in divider

# Specialized sub-mode foreground + independent glow.
assert 'id === "budget" ? Colors.omnitrix' in menu
assert 'id === "reports" ? Colors.white : Colors.green' in menu
assert 'id === "schedules" ? Colors.green : Colors.omnitrix' in menu
for line in (
    "idleContentGlowColor: identityGlow",
    "hoverContentGlowColor: identityGlow",
    "selectedContentGlowColor: identityGlow",
    "contentGlowEnabled: false",
    "contentGlowSource: null",
    "safeSource: subGlowMask",
    "ink: budgetSubButton.identityGlow",
    "ink: budgetSubButton.foregroundColor",
):
    assert line in menu, line

# Preserve the 9:16 surface, mapped-close safety and zero backend scope.
assert "readonly property int frameWidth: chassisFrame.width" in menu
assert "readonly property int frameHeight: chassisFrame.height" in menu
assert "visible: true" in menu
assert "width: root.menuOpen ? root.frameWidth : 0" in menu
assert "WlrKeyboardFocus.None" in menu
assert "WlrKeyboardFocus.OnDemand" in menu
assert "WlrKeyboardFocus.Exclusive" in menu
assert "property bool keyboardActive: false" in menu
assert "property bool keyboardLock: false" in menu
assert "id: financeKeyboardAnchor" in menu
assert "menuOpen && keyboardActive" in menu
for sequence in ("Tab", "Shift+Tab", "Shift+Left", "Shift+Right",
                 "Up", "Down", "Left", "Right", "Return", "Enter", "Esc"):
    assert f'sequence: "{sequence}"' in menu, sequence
assert "context: Qt.WindowShortcut" in menu
assert "enabled: root.standardKeysAvailable" in menu
# Escape is the existing X-style close, even while the transaction editor
# is open. All non-Escape mode/navigation shortcuts retain their edit guard.
esc = menu.split('sequence: "Esc"', 1)[1].split("onActivated:", 1)[0]
assert "context: Qt.WindowShortcut" in esc
assert "enabled: root.menuOpen && root.keyboardActive" in esc
assert "root.menuOpen = false" in menu
assert "!transactionDraftPane.open" in menu
assert "transactionDraftPane.clear();" in menu
assert "onManagedCloseRequested: root.menuOpen = false" in menu
assert "function cycleMainMode(direction)" in menu
assert "keyboardActive: root.standardKeysAvailable && root.modeRailKeyboardPrimary" in menu
assert "keyboardSelected: keyboardActive && selected" in menu
assert "synchronizeMainNavigation();" in menu
assert "root.observeModeRailPointer(point.scenePosition)" in menu
assert "const modes = activeMainModes();" in menu
assert "return financeContentKeys.move(0,Number(direction)<0?-1:1)" in menu
assert "return mainModes.filter(function(mode) { return !mode.future; });" in menu
assert "root.moveNavigationZone(-1)" in menu
assert "root.activateNavigationCursor()" in menu
for forbidden in ("Process {", "Actual", "fetch(", "Qt.openUrlExternally", "Sqlite"):
    assert forbidden not in menu, forbidden

print("FinanceW navigation scaffold contracts: PASS")
