#!/usr/bin/env python3
"""Source contracts for FinanceW navigation and icon controls."""

from pathlib import Path

root = Path(__file__).resolve().parents[2]
menu = (root / "widgets/FinanceW.qml").read_text(encoding="utf-8")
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
assert menu.count("ResizeCubeButton {") == 1
assert menu.count("CloseButton {") == 1
assert menu.count("MouseArea {") == 1
backdrop = menu[menu.index("id: financeDiagnosticsBackdrop"):
                menu.index("id: financeDiagnosticsPane")]
assert "z: 89" in backdrop
assert "acceptedButtons: Qt.AllButtons" in backdrop
assert "onPressed: function(mouse) { mouse.accepted = true; }" in backdrop
assert "onWheel: function(wheel) { wheel.accepted = true; }" in backdrop
assert "onClicked" not in backdrop
assert "financeWrite" not in backdrop

# Distinct header, divider, and canonical U+00D7 close control.
assert "id: financeHeader" in menu
assert "color: Colors.magenta" in menu
assert "id: headerDivider" in menu
assert "color: Colors.cyan" in menu
# Finance retains the same click-to-hide behavior and inherited 34×32 button.
# The glyph and three red glow planes belong to the shared component.
assert 'label: "×"' in shared_close
assert "height: width * 16 / 17" in shared_close
assert "contentGlowPressedOpacity: 1.0" in shared_close
assert "softGlowPressedOpacity: 1.0" in shared_close
assert "wideGlowPressedOpacity: 1.0" in shared_close
close_block = menu[menu.index("CloseButton {"):menu.index("id: headerDivider")]
for needle in (
    "id: closeButton",
    "anchors.right: parent.right",
    "anchors.rightMargin: 10",
    "anchors.verticalCenter: parent.verticalCenter",
    'Accessible.name: "Close Finance window"',
    "onCloseRequested: root.menuOpen = false",
):
    assert needle in close_block, needle
assert "destructive: true" not in close_block
assert "onLeftClicked:" not in close_block
assert "anchors.rightMargin: 7" in menu[menu.index("id: financeFeedIndicator"):menu.index("CloseButton {")]
assert "id: mainModeRail" in menu
assert "id: budgetSubRail" in menu
assert 'visible: root.selectedMainMode === "budget"' in menu

# Match the chassis background; accent lives in the title, not a tinted header.
assert 'text: "FINANCE // " + root.mainModeName().toUpperCase()' in menu
header = menu[menu.index("id: financeHeader"):menu.index("id: headerDivider")]
assert 'color: "transparent"' in header
assert "opacity: 0.20" not in header
header_divider = menu[menu.index("id: headerDivider"):menu.index("// MAIN MODE")]
assert "anchors.leftMargin: 12" in header_divider
assert "anchors.rightMargin: 12" in header_divider

# Main and Budget sub-mode icon artwork uses Gohu, with fit to avoid
# truncating decorated glyphs in the narrow 9:16 panel.
assert "NotoText {" not in menu
assert "Item {\n                            id: mainIconSlot" in menu
assert "Item {\n                                id: mainIcon" in menu
assert "Item {\n                            id: subIcon" in menu
assert "id: mainGlyphParts" in menu
assert "id: subGlyphParts" in menu
assert "GohuText {" in menu
assert "font.pixelSize: 24" in menu
assert "font.pixelSize: 22" in menu
assert menu.count("fontSizeMode: Text.Fit") == 2
assert "minimumPixelSize: 15" in menu
assert "minimumPixelSize: 12" in menu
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
assert menu.count('text: modelData.dollar || ""') == 2
assert menu.count("visible: !!modelData.dollar") == 2
# The 24px dollar stays vertically centered with the core chart; all
# ornaments retain their original sizes and combining glyphs.
for row_id, end_id in (("mainGlyphParts", "mainModeButton"),
                       ("subGlyphParts", "budgetSubButton")):
    start = menu.index("id: " + row_id)
    after = menu.index('visible: !!modelData.dollar', start)
    dollar_block = menu[after:menu.index("}", after)]
    assert "anchors.verticalCenter: parent.verticalCenter" in dollar_block, row_id
assert menu.count("anchors.verticalCenter: parent.verticalCenter") >= 2
assert menu.count("font.pixelSize: 24") == 3  # main Budget + two dollar glyphs
assert 'font.pixelSize: modelData.coreSize || 34' in menu
assert 'font.pixelSize: 31' in menu
for size in (31, 15, 12):
    assert f"font.pixelSize: {size}" in menu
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
assert "scale: Math.min(1, subIcon.width" in menu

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
    ("subGlyphParts", 12, "budgetSubButton.foregroundColor"),
):
    row = menu[menu.index("id: " + row_id):]
    for ornament in ("prefix", "suffix"):
        marker = 'text: modelData.' + ornament + ' || ""'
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
assert menu.count('anchors.verticalCenter: parent.verticalCenter') >= 5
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
    "contentGlowSource: subIcon",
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
assert "onCloseRequested: root.menuOpen = false" in close_block
assert "function cycleMainMode(direction)" in menu
assert "const modes = activeMainModes();" in menu
assert "return financeContentKeys.move(0,Number(direction)<0?-1:1)" in menu
assert "return mainModes.filter(function(mode) { return !mode.future; });" in menu
assert "root.moveNavigationZone(-1)" in menu
assert "root.activateNavigationCursor()" in menu
for forbidden in ("Process {", "Actual", "fetch(", "Qt.openUrlExternally", "Sqlite"):
    assert forbidden not in menu, forbidden

print("FinanceW navigation scaffold contracts: PASS")
