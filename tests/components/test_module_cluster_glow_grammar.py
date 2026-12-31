#!/usr/bin/env python3
"""Nurse 3A: dock cluster/structural-white source contracts.

These checks verify intended source construction, not visual parity in Qt.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]


def module(name):
    return (ROOT / "modules" / f"{name}.qml").read_text(encoding="utf-8")


dock = (ROOT / "components/DockButton.qml").read_text(encoding="utf-8")
# Operator-confirmed: open-magenta wins even for specialized yellow/green docks.
for state in ("contentGlowColor", "dockGlowColor"):
    match = re.search(
        rf"readonly property color {state}: open\s*\? openGlowColor",
        dock,
    )
    assert match, f"{state} must give open-magenta priority"
assert "property color openGlowColor: Colors.magenta" in dock
assert "property color openFillColor: Colors.yellow" in dock

# The icon is ONE text item, not multiple Row-positioned glyph fragments.
# Decorative text foreground follows the DockButton state: white when closed,
# magenta on open. Preserve the original single-line shaping and glow source.
shared_bluetooth = (ROOT / "components/NetworkBluetoothGlyph.qml").read_text()
for name, glow_source, glyphs in (
    ("Applauncher", "appmenuIcon", ("-⋆", "♱", "⋆-")),
    ("NotificationsHub", "text", ("-⋆", "🗒", "⋆-")),
    ("Calendar", "calendarText", (" ⌯⌲ ", "🗓", " ⋆˙⟡ ")),
    ("Bluetooth", "bluetoothText", ("(", "˓", "✟", "˒", ")")),
    ("Git", "gitMark", ("≽", "(", "•⩊•マ≼")),
):
    qml = module(name)
    assert f"contentGlowSource: {glow_source}" in qml, name
    assert (shared_bluetooth if name=="Bluetooth" else qml).count("textFormat: Text.StyledText") == 1, name
    assert "anchors.centerIn: parent" in qml, name
    assert "<font color='" in qml or name=="Bluetooth", name
    state_foreground = {
        "Applauncher": "appmenuRoot.foregroundColor",
        "NotificationsHub": "dock.foregroundColor",
        "Calendar": "calendarDock.foregroundColor",
        "Bluetooth": "bluetoothDock.foregroundColor",
        "Git": "dock.foregroundColor",
    }[name]
    if name == "Git":
        assert '" + dock.foregroundColor + "' in qml, name
        assert 'color: dock.open ? dock.openForegroundColor : Colors.yellow' in qml
    else:
        assert f"color: {state_foreground}" in qml, name
        if name == "Bluetooth":
            # Bluetooth's resting radio mark has a blue core, but the
            # surrounding parentheses and all interaction foregrounds follow
            # the original shared state. One cyan sampled halo remains.
            assert "coreInk: bluetoothDock.glyphCoreColor" in qml
            assert "glyphCoreColor: energized ? foregroundColor : Colors.blue" in qml
            assert "normalContentGlowColor: Colors.cyan" in qml
            assert "hoverContentGlowColor: Colors.orange" in qml
            assert "pressedContentGlowColor: Colors.magenta" in qml
            assert not re.search(r"^\s*open\s*:", qml, re.M)
        else:
            assert f'" + {state_foreground} + "' in qml, name
    for glyph in glyphs:
        assert glyph in (shared_bluetooth if name=="Bluetooth" else qml), (name, glyph)
    assert "SafeDropShadow {" not in qml, name

for name in ("Applauncher", "NotificationsHub", "Calendar", "Bluetooth"):
    assert "Row {" not in module(name), name
# Operator screenshot: Bluetooth is optically low even when its single
# Text box is mathematically centered. A source-local -2px correction keeps
# artwork and DockButton glow aligned without splitting glyphs or moving layout.
bluetooth = module("Bluetooth")
assert "anchors.centerIn: parent" in bluetooth
assert "anchors.verticalCenterOffset: -2" in bluetooth
assert "contentGlowSource: bluetoothText" in bluetooth
assert "Row {" not in bluetooth
assert shared_bluetooth.count("textFormat: Text.StyledText") == 1
assert 'readonly property color innerWaveInk: Colors.white' in shared_bluetooth
assert 'visible: !engraving.hotspot' in shared_bluetooth
assert '(hotspot ? coreInk : "#00000000")' in shared_bluetooth
assert 'strokeColor: engraving.coreInk' in shared_bluetooth

assert module("Git").count("Row {") == 1, "Git retains one compound branch/cat layout"
assert 'text: "≽<font color=\'" + dock.foregroundColor + "\'>(</font>•⩊•マ≼"' in module("Git")
hospital = module("Hospital")
assert hospital.count("color: dock.foregroundColor") == 3
assert "color: Colors.white" not in hospital
assert "open: menuOpen" in hospital
for name in ("Applauncher", "NotificationsHub", "Git"):
    assert "open: menuOpen" in module(name), name
# Structural marks must glow magenta in the open state through DockButton's
# existing composite source and shared open-first glow priority.
assert "contentGlowSource: hospitalMark" in hospital

# Social's decorative left and right marks are white at rest, but use the
# shared magenta open foreground and single composite magenta icon glow.
social = module("Sessions")
assert "open: menuOpen" in social
assert social.count(
    "color: sessionsDock.open ? sessionsDock.openForegroundColor : Colors.white"
) == 2
assert "contentGlowSource: sessionsIcon" in social
assert "normalForegroundColor: Colors.omnitrix" in social
assert "normalContentGlowColor: Colors.omnitrix" in social
assert "normalDockGlowColor: Colors.omnitrix" in social
assert "property color openForegroundColor: Colors.magenta" in dock
assert "property color openGlowColor: Colors.magenta" in dock
assert social.count("GohuText {") == 4
assert "id: sessionsPhoneFace" in social
assert "color: sessionsDock.foregroundColor" in social
assert "font.pixelSize: 24" in social
assert 'text: "<font color=\'transparent\'>࣪˖☎︎</font>๋࣭✧"' in social
assert "anchors.leftMargin: 7" in social
assert 'text: "࣪˖"' in social
assert "id: sessionsLeftOuterStar" not in social
assert "id: sessionsLeftInnerStar" not in social
assert "transform: Translate" not in social
assert social.count('color: "transparent"') == 0
assert "contentGlowSource: sessionsIcon" in social


volume = module("Volumebar")
assert "contentGlowEnabled: false" in volume
assert volume.count("textFormat: Text.StyledText") == 2
assert 'safeSource: volumebarIcon' in volume
assert 'safeSource: volumebarText' in volume
assert 'safeSource: volumebarPercent' not in volume
assert 'id: volumebarPercent' not in volume
assert ("root.vol.toString() + \"<font color='\" + (volumebarDock.open" in volume
        and "? volumebarDock.openForegroundColor : Colors.white) + \"'>%</font>\"" in volume)
assert 'text: "⊹˖"' not in volume
assert 'return "<font color=\'" + volumebarDock.ornamentInk + "\'>⊹˖(</font>ᴗ˳ᴗ' in volume
assert "open: !!mixerWindow && mixerWindow.menuOpen" in volume
assert "openFillColor: Colors.yellow" in volume
assert "openForegroundColor: Colors.magenta" in volume
assert "openGlowColor: Colors.magenta" in volume
assert volume.count("volumebarDock.open ? volumebarDock.foregroundColor") == 2
assert volume.count("volumebarDock.open ? volumebarDock.contentGlowColor") == 2
assert "color: volumebarDock.open ? volumebarDock.foregroundColor" in volume
assert ": root.ready && root.muted ? Colors.white" in volume
assert "readonly property color ornamentInk:open?foregroundColor:Colors.white" in volume
assert ": !root.ready ? Colors.blue : root.volumeColor" in volume
assert "if (mixerWindow) mixerWindow.toggle();" in volume
assert volume.count("opacity: volumebarDock.pressed ? 1.0 : volumebarDock.hovered ? 0.95 : 0.75") == 2


tray = module("Tray")
assert re.search(r"(?m)^\s*SafeDropShadow\s*\{", tray)
assert not re.search(r"(?m)^\s*DropShadow\s*\{", tray)
assert "safeSource: trayIcon" in tray
assert "trayButtonMouse.containsMouse ? 0.95 : 0.75" in tray
# Workspace-style semantics: only a compositor-visible window gets a
# magenta active card/icon glow. The OUTER tray still uses native-menu
# magenta, hover-orange, and idle-cyan colors.
assert "trayMenuOpen ? Colors.magenta" in tray
assert "trayButtonPressed || trayButtonHovered ? Colors.orange : Colors.cyan" in tray
assert "trayMenuOpen ? 0.72" in tray
assert "trayMenuOpen ? 0.18" in tray
assert "id: trayActiveButtonBackground" in tray
assert "id: trayButtonBackground" in tray
assert "safeSource: trayButtonBackground" in tray
assert "id: trayButtonBackgroundGlow" in tray
assert "id: trayActiveIconGlow" in tray
# Both sampled halos must be magenta on a visible app. Leaving cyan behind
# magenta over the same icon can visually desaturate toward white.
assert "color: trayButton.appOnDesktop ? Colors.magenta : Colors.cyan" in tray
assert "color: Colors.cyan" not in tray
assert tray.count("safeSource: trayIcon") == 2
assert "trayButton.appOnDesktop ? Colors.magenta" in tray
assert "readonly property bool cardEmphasized: trayButton.appOnDesktop" in tray
assert "visible: trayButton.appOnDesktop" in tray
assert 'command: ["swaymsg", "-t", "get_tree", "-r"]' in tray
assert "onOpened: trayDock.openMenuAnchor = trayNativeMenu" in tray
assert "Component.onDestruction:" in tray
# No phantom local toggle can precede a real system-tray activation.
# External application menu/open state is not inferred from a click.
assert "clickTest" not in tray
assert "trayButton.modelData.activate();" in tray
assert "if (mouse.button === Qt.LeftButton)" in tray
assert "if (mouse.button === Qt.RightButton)" in tray
# The idle line is white; the front and rear glow planes retain their
# shared stateful accent. Active border transitions remain unchanged.
assert 'readonly property color accentColor:' in tray
assert 'border.color: trayMenuOpen ? Colors.magenta : trayButtonPressed || trayButtonHovered ? Colors.orange : Colors.white' in tray
perimeter = tray.split("DockPerimeterGlow {", 1)[1].split("\n    }", 1)[0]
assert "glowColor: trayDock.accentColor" in perimeter
assert "lineThickness: trayDock.border.width" in perimeter
assert "z: 3" in perimeter
assert tray.count('color: trayDock.accentColor') == 4
assert 'color: trayButtonMouse.pressed ? Colors.cyan' not in tray
assert "trayDock.trayButtonPressed = false;" in tray
assert "readonly property bool trayButtonHovered: trayHoverHandler.hovered" in tray
assert "HoverHandler {" in tray
assert "trayDock.trayButtonHovered =" not in tray
assert 'model: SystemTray.items' in tray

workspaces = module("Workspaces")
assert workspaces.count("safeSource: workspacesText") == 2
assert "workspacesButtonHovered ? 0.09 : 0.07" in workspaces
assert workspaces.count("workspacesButtonMouse.containsMouse ? 0.95") == 2
assert workspaces.count(": 0.75") >= 2
assert "visible: workspacesWorkspaceButton.isActive" in workspaces

# Wi-Fi's Qt layer effects MUST remain attached to the original glyph
# containers. Detached source-mapped copies visibly ghosted and displaced
# the SSID/telemetry in the operator's screenshots.
network = module("Network")
assert "SafeDropShadow {" not in network
assert "mapToItem(parent, 0, 0)" not in network
assert network.count("layer.effect: DropShadow {") == 7  # six + Ethernet pulse
assert network.count("color: networkDock.sampledGlowColor") == 6
assert network.count("radius: networkDock.contentGlowRadius") == 6
assert network.count("samples: networkDock.contentGlowSamples") == 6
assert network.count("layer.enabled: networkDock.idleLocalGlow") == 7
assert "contentGlowEnabled: energized && sourceLocalGlowAvailable" in network
assert "contentGlowSource: root" in network
assert "trackArtworkGlowLocally: true" in network
assert "readonly property bool idleLocalGlow: sourceLocalGlowAvailable && !energized" in network
assert "GraphicsInfo.api !== GraphicsInfo.Software" in dock
assert "opacity: networkDock.contentGlowOpacity" not in network
assert "readonly property color sampledGlowColor: Qt.rgba(" in network
assert "networkDock.contentGlowColor.a * networkDock.contentGlowOpacity" in network
assert 'layer.effect: DropShadow' in network  # Qt supplies the source texture
assert 'source: networkIconRow' not in network
assert 'anchors.fill: networkIconRow' not in network
assert "color: networkDock.open ? networkDock.foregroundColor : root.ethernetConnected ? Colors.cyan : Colors.white" in network  # wired status pulse
for item, expected in (
    ("networkOpen", '"("'),
    ("networkClose", '")"'),
):
    block = network[network.index(f"id: {item}"):][:540]
    assert f"text: {expected}" in block, item
    assert "color: networkDock.open ? networkDock.foregroundColor : Colors.white" in block, item
    assert "layer.effect: DropShadow {" in block, item

assert 'root.signalKnown ? root.signalPercent + "%" : "--"' in network
assert 'root.ethernetMode ? (root.ethernetConnected ? "LINK" : "DOWN")' in network
assert "NetworkReadPolicy.speedLabel(root.linkSpeed,root.wifiEnabled && !!root.active)" in network
assert "NetworkReadPolicy.speedLabel(root.ethernetSpeed,root.ethernetCarrier)" in network
assert "Layout.preferredWidth: 65" in network
assert "Layout.alignment: Qt.AlignVCenter" in network
assert "root.networkColor" in network
assert "property color networkGlowColor:" in network
assert 'command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/connection_editor_launch.py")]' in network
assert "root.ethernetMode = !root.ethernetMode" in network
assert "NetworkReadPolicy.signalTier(root.active.signalStrength)" in network
assert "stateName===\"medium\"" in (ROOT / "components/NetworkSatelliteIcon.qml").read_text()
dock_source = (ROOT / "components/DockButton.qml").read_text(encoding="utf-8")
assert "readonly property real contentGlowRadius:" in dock_source
assert "readonly property int contentGlowSamples:" in dock_source

# Preserve separately approved specialty behavior pending runtime review.
assert "softGlowSpread: 1" in module("Power")
# Media's newer per-glyph shadows intentionally replaced its old combined
# source. This contract must verify the current exception, not the stale form.
media = module("Mediaplayer")
assert "contentGlowEnabled: false" in media
assert "contentGlowSource: null" in media
for glyph in ("leadingStars", "trebleClef", "trailingStar"):
    assert f"safeSource: {glyph}" in media

print("Dock cluster and structural-white contracts: PASS")
