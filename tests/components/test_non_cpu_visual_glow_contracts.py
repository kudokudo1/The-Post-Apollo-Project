#!/usr/bin/env python3
"""Guard the bounded non-CPU sampled-glow normalization slice."""

from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]

# Guard actual sampled items while preserving intentional per-widget layering.
# Duplicate entries are deliberate when more than one semantic effect samples
# the same visible source.
SURFACES = {
    "modules/Clock.qml": (
        "clockLeftStar",
        "clockIcon",
        "clockRightStar",
        "clockHour",
        "clockColon",
        "clockMinute",
        "clockPeriodSeparator",
        "clockPeriod",
        "timeDifferenceUnderline",
    ),
    "modules/Volumebar.qml": (
        "volumebarIcon",
        "volumebarText",
    ),
    "modules/Workspaces.qml": (
        "workspacesButtonBackground",
        "workspacesText",
        "workspacesText",
    ),
}

for relative, sources in SURFACES.items():
    qml = (ROOT / relative).read_text(encoding="utf-8")
    direct = re.findall(r"(?m)^\s*DropShadow\s*\{", qml)
    safe = re.findall(r"(?m)^\s*SafeDropShadow\s*\{", qml)

    assert not direct, f"{relative}: unguarded source-attached DropShadow"
    assert len(safe) == len(sources), (
        f"{relative}: expected {len(sources)} guarded sampled glows, "
        f"found {len(safe)}"
    )

    for source in set(sources):
        expected = sources.count(source)
        actual = len(re.findall(rf"(?m)^\s*safeSource:\s*{re.escape(source)}\s*$", qml))
        assert actual == expected, (
            f"{relative}: expected {expected} safeSource attachment(s) "
            f"for {source}, found {actual}"
        )

workspaces = (ROOT / "modules/Workspaces.qml").read_text(encoding="utf-8")
assert workspaces.count("id: workspacesTextGlow") == 1
assert workspaces.count("id: workspacesActiveTextGlow") == 1
assert "visible: workspacesWorkspaceButton.isActive" in workspaces
assert "color: Colors.cyan" in workspaces
assert "color: workspacesText.workspaceColor" in workspaces
assert "workspacesButtonMouse.pressed ? 1.0" in workspaces
assert "workspacesButtonMouse.containsMouse ? 0.95" in workspaces

clock = (ROOT / "modules/Clock.qml").read_text(encoding="utf-8")
for source in (
    "clockLeftStar",
    "clockIcon",
    "clockRightStar",
    "clockHour",
    "clockColon",
    "clockMinute",
    "clockPeriodSeparator",
    "clockPeriod",
    "timeDifferenceUnderline",
):
    assert f"id: {source}" in clock
    assert f"safeSource: {source}" in clock

# Closed Clock keeps cyan for 12-hour and orange for 24-hour readings.
# TimeW-open inherits the canonical yellow dock fill and magenta open glow:
# each source-sampled glyph must follow the bound DockButton color. The four
# structural marks are white/muted while closed and magenta while open.
assert "open: clockArea.timeWindow !== null" in clock
assert "&& clockArea.timeWindow.menuOpen === true" in clock
assert "clockArea.is24Hour ? Colors.orange : Colors.cyan" in clock
assert "normalDockGlowColor: normalForegroundColor" in clock
assert "normalContentGlowColor: normalDockGlowColor" in clock
# Three digital readout glyphs inherit the dock foreground; the S.14
# clock artwork retains its independent vector palette.
assert clock.count("color: clockButton.foregroundColor") == 3
icon_start = clock.index("id: clockIcon\n")
icon_end = clock.index("SafeDropShadow", icon_start)
dock_mount = clock[icon_start:icon_end]
icon_region = (ROOT / "components/DockAnalogClockFace.qml").read_text()
assert "angles: clockArea.analogAngles" in dock_mount
assert "open: clockButton.open" in dock_mount
for part in ("face", "hour", "minute", "second", "hub"):
    assert f'source: face.layerSource("{part}")' in icon_region
    assert 'property bool weighted: false' in icon_region
    assert 'Qt.resolvedUrl("../assets/time/clock-s14-"+part' in icon_region
    assert '(weighted?"-weighted":"")+(weighted&&pressed?"-pressed":open?"-open":weighted&&hovered?"-hover":"")+".svg"' in icon_region
    normal = (ROOT / f"assets/time/clock-s14-{part}.svg").read_text()
    opened = (ROOT / f"assets/time/clock-s14-{part}-open.svg").read_text()
    for original_color in ("#ffffff", "#22d3ee", "#ef53c8", "#ff9e25"):
        normal = normal.replace(original_color, "#C74EC7")
    assert opened == normal
assert "readonly property var analogAngles: handAngles(adjustedDate)" in clock
assert "const seconds = date.getSeconds();" in clock
assert "const minutes = date.getMinutes() + seconds / 60;" in clock
assert "const hours = (date.getHours() % 12) + minutes / 60;" in clock
assert "return { hour: hours * 30, minute: minutes * 6, second: seconds * 6 };" in clock
assert clock.count("SystemClock {") == 1
assert icon_region.count("transform: Rotation {") == 3
for hand in ("hour", "minute", "second"):
    hand_id = "clock" + hand.title() + "Hand"
    assert f"origin.x: {hand_id}.width * 0.5" in icon_region
    assert f"origin.y: {hand_id}.height * 0.405" in icon_region
    assert f"angle: face.angles.{hand}" in icon_region
assert icon_region.index("id: clockHub") > icon_region.index("id: clockSecondHand")
face = (ROOT / "assets/time/clock-s14-face.svg").read_text()
assert all(f'id="{part}-hand"' not in face for part in ("hour", "minute", "second"))
assert 'id="center-star"' not in face
assert 'id="center-star"' in (ROOT / "assets/time/clock-s14-hub.svg").read_text()
closed_svg = (ROOT / "assets/time/clock-s14.svg").read_text()
open_svg = (ROOT / "assets/time/clock-s14-open.svg").read_text()
expected_open_svg = closed_svg
for original_color in ("#ffffff", "#22d3ee", "#ef53c8", "#ff9e25"):
    expected_open_svg = expected_open_svg.replace(original_color, "#C74EC7")
assert open_svg == expected_open_svg
assert "width: 46" in dock_mount and "height: 46" in dock_mount
assert "fillMode: Image.PreserveAspectFit" in icon_region
assert "safeSource: clockIcon" in clock
assert (ROOT / "assets/time/clock-s14.svg").is_file()
for readout_id in ("clockHour", "clockMinute", "clockPeriod"):
    start = clock.index(f"id: {readout_id}\n")
    end = clock.index("SafeDropShadow", start)
    assert "color: clockButton.foregroundColor" in clock[start:end]
assert clock.count("color: clockButton.contentGlowColor") == 8
assert 'Qt.formatDateTime(clockArea.adjustedDate, "hh AP").split(" ")[0]' in clock
assert 'Qt.formatDateTime(clockArea.adjustedDate, "HH")' in clock
assert 'text: "//"' in clock
assert "width: clockPeriodSeparator.implicitWidth + 4" in clock
assert 'text: Qt.formatDateTime(clockArea.adjustedDate, "AP")' in clock
assert '? "24H"' not in clock
assert "property int contentLeftPadding: 2" in clock
assert "property int contentRightPadding: 4" in clock
assert "Math.ceil(clockRow.implicitWidth)" in clock
assert "+ contentLeftPadding" in clock
assert "+ contentRightPadding" in clock
assert "(clockButton.contentLeftPadding" in clock
assert "- clockButton.contentRightPadding) / 2" in clock
assert clock.count("? clockButton.openForegroundColor : Colors.white") == 4
assert clock.count("opacity: clockButton.open ? 1.0 : 0.6") == 4
assert clock.count("radius: 8") >= 4
assert clock.count("samples: 15") >= 8
assert clock.count("opacity: 1.0") >= 4
period_start = clock.index("id: clockPeriod\n")
period_end = clock.index("SafeDropShadow", period_start)
period_text = clock[period_start:period_end]
assert "color: Colors.white" not in period_text
assert "opacity: 0.6" not in period_text
assert "color: clockButton.foregroundColor" in period_text
assert "font.pixelSize: 11" not in clock
assert "font.pixelSize: 17" not in clock
assert "font.pixelSize: 20" in clock
assert "color: Colors.magenta" not in clock
# Only the reference-deviation underline switches yellow (closed) to magenta
# (open). The original eight clock glyph sources retain their own colors.
glyph_region, warning_region = clock.split("// Underline exactly the readout cluster", 1)
assert "color: Colors.yellow" not in glyph_region
assert warning_region.count("color: clockButton.open ? Colors.magenta : Colors.yellow") == 2

print("Non-CPU sampled-glow structural contracts: PASS")

# A ninth independent sampled glow serves only the optional dock warning
# underline. It does not recolor or merge the eight original glyph sources.
assert 'safeSource: timeDifferenceUnderline' in clock
assert 'requestedVisible: timeDifferenceUnderline.visible' in clock
assert 'TimeSettings.dockTimeUnderlined(clock.date.getTime())' in clock
assert 'width: clockReadout.width' in clock
