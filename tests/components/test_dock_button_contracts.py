#!/usr/bin/env python3
"""Static contracts for the shared dock button and approved numeric grammar."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COMPONENT = (ROOT / "components/DockButton.qml").read_text(encoding="utf-8")
GIT = (ROOT / "modules/Git.qml").read_text(encoding="utf-8")
TEMPLATE = (ROOT / "components/Basicbutton.qml.template").read_text(encoding="utf-8")
QMLDIR = (ROOT / "components/qmldir").read_text(encoding="utf-8")


def require(text: str, needle: str, message: str) -> None:
    assert needle in text, f"{message}: missing {needle!r}"


for needle, message in (
    ("default property alias contentData: contentHost.data", "custom module artwork slot"),
    ("property bool open: false", "persistent open state"),
    ("property Item contentGlowSource: contentHost", "exact custom artwork glow source"),
    ("property color openFillColor: Colors.yellow", "canonical yellow open fill"),
    ("property color openForegroundColor: Colors.magenta", "canonical magenta open foreground"),
    ("property color openGlowColor: Colors.magenta", "canonical magenta open glow"),
    ("property real contentGlowOpenOpacity: 1.0", "Git content glow energy"),
    ("property real softGlowOpenOpacity: 0.86", "Git tight halo energy"),
    ("property real wideGlowOpenOpacity: 0.22", "Git original wide glow energy"),
    ("property real softGlowSpread: 3", "Git tight halo spread"),
    ("property real wideGlowSpread: 10", "Git wide halo spread"),
    ("signal leftClicked(var mouseEvent)", "left-click contract"),
    ("signal rightClicked(var mouseEvent)", "right-click contract"),
    ("signal wheel(var wheelEvent)", "wheel forwarding contract"),
    ("property real contentGlowHoverRadius: contentGlowActiveRadius", "per-state glow radius override"),
    ("property int contentGlowHoverSamples: contentGlowActiveSamples", "per-state glow sample override"),
    ("readonly property bool hovered:", "hover state contract"),
    ("readonly property bool pressed:", "pressed state contract"),
    ("id: contentLayer", "content and content glow must share the legacy Git stacking plane"),
    ("mapToItem(contentLayer, 0, 0)", "content glow geometry must be local to the content stacking plane"),
):
    require(COMPONENT, needle, message)

# Apollo Hub's centered, styled-calendar cluster is sampled once as a
# direct child. Its moving x/y must keep the glow in the same position.
HUB_DOCK = (ROOT / "modules/ApolloHub.qml").read_text(encoding="utf-8")
for needle in ("property bool trackArtworkGlowLocally: true",
               "readonly property bool artworkIsLocalSource:",
               "contentHost.x + dockButton.contentGlowSource.x",
               "contentHost.y + dockButton.contentGlowSource.y",
               "contentGlowSource.mapToItem(contentLayer, 0, 0)"):
    require(COMPONENT, needle, "optional local dock artwork tracking")
for needle in ("contentGlowSource: hubMark",
               "trackArtworkGlowLocally: true",
               'textFormat: Text.StyledText',
               "normalContentGlowColor: Colors.magenta"):
    require(HUB_DOCK, needle, "Apollo Hub single-cluster glow")

# Automatic direct-child placement must preserve the original fallback for
# whole-content, deeply nested, or reviewed special art. Do not make the
# effect sample its own host or drop source teardown protection.
assert "sourceAttached && dockButton.trackArtworkGlowLocally" in COMPONENT
assert "dockButton.contentGlowSource.parent === contentHost" in COMPONENT
assert "contentGlowSource.mapToItem(contentLayer, 0, 0)" in COMPONENT
assert "safeSource: dockButton.contentGlowSource" in COMPONENT
assert "requestedVisible: dockButton.contentGlowEnabled" in COMPONENT
require(QMLDIR, "DockButton 1.0 DockButton.qml", "component registration")
require(GIT, "DockButton {", "Git must prove the reusable component")
require(GIT, "open: menuOpen", "Git open state must drive the component")
require(GIT, "contentGlowSource: gitMark", "Git glow must stay attached to the exact mark")
require(GIT, "onLeftClicked:", "Git must use component left-click behavior")
assert "signal rightClicked" not in GIT, "Git must inherit DockButton right-click signal without redeclaring it"
assert "onRightClicked:" not in GIT, "Git must not recursively re-emit the inherited right-click signal"
require(TEMPLATE, "DockButton {", "future button template must use reusable component")
require(TEMPLATE, "contentGlowSource: templateText", "template must demonstrate exact content glow targeting")
require(COMPONENT, "z: 0\n\n        Item {\n            id: contentHost", "content layer retains its own stacking plane")

for forbidden in ("RectangularShadow {", "DropShadow {", "MouseArea {"):
    assert forbidden not in GIT, f"Git should not duplicate DockButton internals: {forbidden}"

print("Dock button contracts: PASS")


DOCK_MODULES = {
    "modules/Applauncher.qml": (
        "DockButton {",
        "implicitWidth: 65",
        "implicitHeight: 50",
        "normalForegroundColor: Colors.white",
        "normalDockGlowColor: Colors.cyan",
    ),
    "modules/Bluetooth.qml": (
        "DockButton {",
        "implicitWidth: 85",
        "implicitHeight: 50",
        "normalForegroundColor: Colors.white",
        "normalDockGlowColor: Colors.cyan",
    ),
    "modules/Calendar.qml": (
        "DockButton {",
        "implicitWidth: 113",
        "implicitHeight: 50",
        "radius: 7",
        "normalDockGlowColor: Colors.cyan",
    ),
    "modules/Clock.qml": (
        "DockButton {",
        "Math.ceil(clockRow.implicitWidth)",
        "implicitHeight: 50",
        "contentGlowEnabled: false",
        "clockArea.is24Hour ? Colors.orange : Colors.cyan",
    ),
    "modules/Cpu.qml": (
        "DockButton {",
        "implicitWidth: 70",
        "implicitHeight: 50",
        "open: menuOpen",
        "normalDockGlowColor: Colors.cyan",
    ),
    "modules/Git.qml": (
        "DockButton {",
        "implicitHeight: 50",
        "open: menuOpen",
    ),
    "modules/Hospital.qml": (
        "DockButton {",
        "implicitHeight: 50",
        "Math.max(72, hospitalMark.implicitWidth + 18)",
        "open: menuOpen",
        "normalDockGlowColor: Colors.magenta",
    ),
    "modules/Network.qml": (
        "DockButton {",
        "implicitHeight: 50",
        "root.implicitWidth + 8",
        "contentGlowEnabled: energized && sourceLocalGlowAvailable",
        "normalDockGlowColor: root.networkGlowColor",
    ),
    "modules/NotificationsHub.qml": (
        "DockButton {",
        "implicitWidth: 130",
        "implicitHeight: 50",
        "open: menuOpen",
        "normalForegroundColor: Colors.white",
    ),
    "modules/Power.qml": (
        "DockButton {",
        "id: powerButton",
        "width: 50",
        "height: 50",
        "normalForegroundColor: Colors.white",
        "normalDockGlowColor: Colors.cyan",
        "wideGlowIdleOpacity: 0.0",
    ),
    "modules/Sessions.qml": (
        "DockButton {",
        "Math.max(63, Math.ceil(sessionsIcon.implicitWidth) + 14)",
        "implicitHeight: 50",
        "open: menuOpen",
        "normalDockGlowColor: Colors.omnitrix",
    ),
    "modules/Volumebar.qml": (
        "DockButton {",
        "implicitHeight: 50",
        "Math.max(130, Math.ceil(root.implicitWidth) + (contentEdgePadding * 2))",
        "contentGlowEnabled: false",
        "onWheel: function(wheelEvent)",
    ),
    "modules/Weather.qml": (
        "DockButton {",
        "implicitWidth: Math.ceil(weatherContent.implicitWidth) + 6",
        "implicitHeight: 50",
        "open: menuOpen",
        "normalForegroundColor: weatherColor",
        "normalDockGlowColor: weatherColor",
        "hoverDockGlowColor: Colors.orange",
        "pressedDockGlowColor: Colors.magenta",
        "contentGlowSource: weatherGlowArtwork",
        "openFillColor: Colors.yellow",
    ),
}

for path, needles in DOCK_MODULES.items():
    source = (ROOT / path).read_text(encoding="utf-8")
    for needle in needles:
        require(source, needle, f"DockButton migration contract for {path}")

# The leading U+08EA left ornament is a combining mark and disappeared
# when it was separated into independently styled glyph layers. Keep both
# marks in their last verified-visible plain-text shaping run at +7px.
social_module = (ROOT / "modules/Sessions.qml").read_text(encoding="utf-8")
for needle in (
    "GohuText {",
    "id: sessionsIcon",
    "anchors.centerIn: parent",
    "font.pixelSize: 21",
    "textFormat: Text.StyledText",
    "color: sessionsDock.open ? sessionsDock.openForegroundColor : Colors.white",
    'text: "<font color=\'transparent\'>࣪˖☎︎</font>๋࣭✧"',
    "id: sessionsLeftOrnaments",
    "anchors.left: parent.left",
    "anchors.leftMargin: 7",
    "id: sessionsPhoneAdvance",
    "id: sessionsPhoneFace",
    "visible: false",
    "x: sessionsLeftOrnaments.implicitWidth",
    "+ (sessionsPhoneAdvance.implicitWidth - implicitWidth) / 2",
    "font.pixelSize: 24",
    "anchors.baseline: parent.baseline",
    'text: "☎︎"',
    "anchors.baseline: parent.baseline",
    "font.pixelSize: sessionsIcon.font.pixelSize",
    "textFormat: Text.PlainText",
    'text: "࣪˖"',
    "normalForegroundColor: Colors.omnitrix",
    "hoverForegroundColor: Colors.omnitrix",
    "pressedForegroundColor: Colors.omnitrix",
    "contentGlowSource: sessionsIcon",
    "onLeftClicked: {",
    "Qt.callLater(function () {",
    "sessionsDock.messagingWindow.menuOpen =",
):
    require(social_module, needle, "Social telephone dock identity")
assert "Sessions.png" not in social_module
assert "ColorOverlay {" not in social_module
assert "SafeDropShadow {" not in social_module
assert social_module.count("contentGlowSource: sessionsIcon") == 1
# The original left two-symbol cluster is visible as one plain-text
# shaping run. Never split its combining mark into styled/transparent spans.
assert social_module.count(
    "color: sessionsDock.open ? sessionsDock.openForegroundColor : Colors.white"
) == 2
assert 'text: "<font color=\'transparent\'>࣪˖☎︎</font>๋࣭✧"' in social_module
assert 'text: "࣪˖"' in social_module
assert 'text: "࣪<font color=' not in social_module
assert '<font color=\'transparent\'>࣪</font>' not in social_module
assert 'id: sessionsLeftOuterStar' not in social_module
assert 'id: sessionsLeftInnerStar' not in social_module
assert 'color: "transparent"' not in social_module
assert "open: menuOpen" in social_module
assert "property color openForegroundColor: Colors.magenta" in COMPONENT
assert "property color openGlowColor: Colors.magenta" in COMPONENT
assert "readonly property color contentGlowColor: open" in COMPONENT

assert social_module.count("GohuText {") == 4
assert social_module.count("NotoText {") == 0
# Original glyph advances remain unchanged, so the actual dock size is not
# coupled to the larger overlaid handset. No global letter-spacing changes.
assert "font.letterSpacing:" not in social_module
assert social_module.count("anchors.leftMargin: 7") == 1
assert "font.pixelSize: 22" not in social_module
assert "Math.max(65, Math.ceil(sessionsIcon.implicitWidth) + 16)" not in social_module
assert "implicitHeight: 50" in social_module
assert "implicitWidth: Math.max(63, Math.ceil(sessionsIcon.implicitWidth) + 14)" in social_module
assert "font.pixelSize: 21" in social_module
assert "font.pixelSize: 24" in social_module
assert "text: \"<font color='transparent'>࣪˖☎︎</font>๋࣭✧\"" in social_module
assert social_module.count("contentGlowSource: sessionsIcon") == 1
# The visible cluster must use the exact source string with no span
# boundaries, and keep the established position and original width reference.
left_run = social_module.split("id: sessionsLeftOrnaments", 1)[1].split(
    "        }\n\n        // Measure the original phone width", 1)[0]
assert "anchors.leftMargin: 7" in left_run
assert "textFormat: Text.PlainText" in left_run
assert 'text: "࣪˖"' in left_run
assert "color: sessionsDock.open ? sessionsDock.openForegroundColor : Colors.white" in left_run
assert "GohuText {" not in left_run
assert "font.letterSpacing:" not in left_run
assert "Translate {" not in left_run
assert "color: \"transparent\"" not in left_run
assert "id: sessionsPhoneFace" in social_module
assert "font.pixelSize: 24" in social_module

LEGACY_ROOT_MOUSE_IDS = (
    "appmenuMouse",
    "bluetoothDockMouse",
    "calendarMouse",
    "clockMouse",
    "cpuMouse",
    "networkDockMouse",
    "powerMouse",
    "sessionsMouse",
    "volumebarDockMouse",
    "weatherMouse",
)

for path in DOCK_MODULES:
    source = (ROOT / path).read_text(encoding="utf-8")
    for legacy_id in LEGACY_ROOT_MOUSE_IDS:
        assert f"id: {legacy_id}" not in source, (
            f"{path} reintroduced legacy root MouseArea {legacy_id}"
        )

# Composite containers are intentionally not a single DockButton:
# Workspaces owns many workspace buttons, Tray owns many tray-item buttons,
# Notifications.qml is the popup surface, and stub modules remain empty.
for path in (
    "modules/Workspaces.qml",
    "modules/Tray.qml",
    "modules/Notifications.qml",
):
    source = (ROOT / path).read_text(encoding="utf-8")
    assert "DockButton {" not in source, (
        f"{path} should not be flattened into one root DockButton"
    )

# Operator-selected dock defaults are distinct from mode/action/chassis defaults.
for needle in (
    "normalContentGlowColor: Colors.cyan",
    "hoverContentGlowColor: Colors.orange",
    "pressedContentGlowColor: Colors.magenta",
    "normalDockGlowColor: Colors.cyan",
    "hoverDockGlowColor: Colors.orange",
    "pressedDockGlowColor: Colors.magenta",
    "contentGlowIdleOpacity: 0.75",
    "contentGlowHoverOpacity: 0.95",
    "contentGlowActiveRadius: 14",
    "contentGlowActiveSamples: 15",
    "softGlowIdleOpacity: 0.40",
    "softGlowHoverOpacity: 0.50",
    "wideGlowIdleOpacity: 0.07",
):
    require(COMPONENT, needle, "operator-approved dock grammar")

for needle in (
    "normalContentGlowColor: Colors.orange",
    "hoverContentGlowColor: Colors.orange",
    "pressedContentGlowColor: Colors.orange",
    "normalDockGlowColor: Colors.yellow",
    "hoverDockGlowColor: Colors.yellow",
    "pressedDockGlowColor: Colors.yellow",
):
    require(GIT, needle, "Git keeps distinct semantic colors")

for name in ("Applauncher", "Bluetooth", "Calendar", "Cpu", "NotificationsHub"):
    source = (ROOT / f"modules/{name}.qml").read_text(encoding="utf-8")
    for state, color in (("normal", "cyan"), ("hover", "orange"), ("pressed", "magenta")):
        require(source, f"{state}ContentGlowColor: Colors.{color}", "default icon glow state")
        require(source, f"{state}DockGlowColor: Colors.{color}", "default chassis glow state")
    assert "contentGlowIdleOpacity:" not in source
    assert "contentGlowHoverOpacity:" not in source

network = (ROOT / "modules/Network.qml").read_text(encoding="utf-8")
# Restored source-local Qt layer effects preserve the original text geometry.
# Crucially only the shadow COLOR alpha varies, not the composite layer opacity.
assert network.count("layer.effect: DropShadow {") == 7
assert "SafeDropShadow {" not in network
assert "mapToItem(parent, 0, 0)" not in network
assert network.count("color: networkDock.sampledGlowColor") == 6
assert network.count("radius: networkDock.contentGlowRadius") == 6
assert network.count("samples: networkDock.contentGlowSamples") == 6
assert "opacity: networkDock.contentGlowOpacity" not in network
require(network, "networkDock.contentGlowColor.a * networkDock.contentGlowOpacity", "shadow-only alpha")
require(network, "layer.effect: DropShadow", "Qt-managed historical icon layer")
assert network.count("layer.enabled: networkDock.idleLocalGlow") == 7
assert "contentGlowEnabled: energized && sourceLocalGlowAvailable" in network
assert "contentGlowSource: root" in network
assert "trackArtworkGlowLocally: true" in network
assert "readonly property bool idleLocalGlow: sourceLocalGlowAvailable && !energized" in network
require(COMPONENT, "GraphicsInfo.api !== GraphicsInfo.Software", "software source remains visible")
assert "source: networkIconRow" not in network
assert "anchors.fill: networkIconRow" not in network
for target in ("networkOpen", "networkText", "networkClose", "networkSignalText", "networkSpeedText"):
    require(network, f"id: {target}", "original network glyph source")
assert "readonly property real contentGlowRadius:" in COMPONENT
assert "readonly property int contentGlowSamples:" in COMPONENT
power = (ROOT / "modules/Power.qml").read_text(encoding="utf-8")
require(power, "softGlowSpread: 1", "Power historical design exception")
# Two visually parallel destructive confirmations share hover illumination.
# This is a cosmetic parity check only; their separate command/cancel wiring
# and the historical top-level Power recipe must remain unchanged.
require(
    power,
    "opacity: confirmshutdownMouse.pressed ? 0.55 : confirmshutdownMouse.containsMouse ? 0.55 : 0",
    "Shutdown confirmation hover glow",
)
require(
    power,
    "opacity: confirmrebootMouse.pressed ? 0.55 : confirmrebootMouse.containsMouse ? 0.55 : 0",
    "Reboot confirmation hover glow parity",
)
for command, action in (
    ('command: ["systemctl", "reboot"]', "rebootProcess.running = true"),
    ('command: ["systemctl", "poweroff"]', "shutdownProcess.running = true"),
    ('command: ["swaylock"]', "lockProcess.running = true"),
    ('command: ["swaymsg", "exit"]', "logoutProcess.running = true"),
):
    require(power, command, "Power action command unchanged")
    require(power, action, "Power action trigger unchanged")
require(power, "confirmShutdown = false;", "Shutdown cancel pathway retained")
require(power, "confirmReboot = false;", "Reboot cancel pathway retained")
require(power, "contentGlowIdleOpacity: 0.30", "Power historical content intensity")
require(power, "contentGlowIdleRadius: 19", "Power historical glow geometry")
require(power, "softGlowSpread: 1", "Power historical perimeter recipe")
require(power, "wideGlowIdleOpacity: 0.0", "Power historical absence of idle front wash")

# Power confirmation overlays keep exclusive keyboard focus; never allow
# Return/arrow keys to act on the hidden normal menu. Escape cancels only the
# confirmation and restores the normal menu (not a power action).
confirm_guard = power.index("if (confirmShutdown || confirmReboot) {")
menu_guard = power.index("if (!menuOpen)", confirm_guard)
normal_escape = power.index("if (event.key === Qt.Key_Escape)", menu_guard)
assert confirm_guard < menu_guard < normal_escape, "Confirmation must preempt normal key handling"
confirmation_keys = power[confirm_guard:menu_guard]
for needle in (
    "if (event.key === Qt.Key_Escape)",
    "confirmShutdown = false;",
    "confirmReboot = false;",
    "menuOpen = true;",
    "event.accepted = true;",
    "return;",
):
    assert needle in confirmation_keys, ("Power confirmation keyboard isolation", needle)
assert "Process.running" not in confirmation_keys
assert "lockProcess.running" not in confirmation_keys
assert "logoutProcess.running" not in confirmation_keys
assert "shutdownProcess.running" not in confirmation_keys
assert "rebootProcess.running" not in confirmation_keys
for keyword in ("Qt.Key_Up", "Qt.Key_Down", "Qt.Key_Return", "Qt.Key_Enter"):
    assert keyword not in confirmation_keys, "Destructive confirmation must not bind hidden-menu keys"


hospital = (ROOT / "modules/Hospital.qml").read_text(encoding="utf-8")
assert hospital.count("color: dock.foregroundColor") == 3, (
    "Hospital heartbeats must follow the center glyph foreground/open-state identity"
)
assert "color: Colors.white" not in hospital
for path in ("modules/Clock.qml", "modules/Volumebar.qml"):
    source = (ROOT / path).read_text(encoding="utf-8")
    require(source, "contentGlowEnabled: false", "instrument per-cluster glow retained")
    require(source, "0.75", "instrument idle content energy")
    require(source, "0.95", "instrument hover content energy")

# Restore historical glow strengths on the rear plane, not the old front wash.
for spread, depth in (("softGlowSpread", -2), ("wideGlowSpread", -3)):
    assert f"spread: dockButton.{spread}\n        z: {depth}" in COMPONENT
assert "border.width: borderEnabled ? borderWidth : 0" in COMPONENT

# Isolation pass: disabling the sampled border effect must not remove the
# actual border, content glow, or established external chassis halos.
assert "property bool borderGlowEnabled: true" in COMPONENT
assert "border.width: borderEnabled ? borderWidth : 0" in COMPONENT
assert "border.color: activeBorderColor" in COMPONENT
assert "requested: dockButton.borderEnabled && dockButton.borderGlowEnabled" in COMPONENT
assert "&& dockButton.visible" in COMPONENT
assert "lineThickness: dockButton.borderWidth" in COMPONENT
assert "requestedVisible: dockButton.contentGlowEnabled" in COMPONENT
assert "visible: dockButton.softGlowEnabled" in COMPONENT
assert "visible: dockButton.wideGlowEnabled" in COMPONENT

# Operator authorized restoring rear chassis illumination separately from
# the optional over-border effect. The face must cover the shadow siblings.
assert "property bool contentGlowEnabled: true" in COMPONENT
assert "property bool softGlowEnabled: true" in COMPONENT
assert "property bool wideGlowEnabled: true" in COMPONENT
face = COMPONENT.split("id: rearGlowFace", 1)[1].split("id: contentLayer", 1)[0]
assert "z: 0" in face and "color: dockButton.color" in face
assert "border.width: dockButton.border.width" in face
assert "border.color: dockButton.border.color" in face
assert COMPONENT.index("id: rearGlowFace") < COMPONENT.index("id: contentLayer")
assert COMPONENT.count("&& dockButton.color.a === 1") == 3
assert "property bool borderGlowEnabled: true" in COMPONENT
assert "border.width: borderEnabled ? borderWidth : 0" in COMPONENT

# Operator-approved missing module borders. Workspace is a composite dock,
# not a DockButton; its outer border must not change workspace-number cells.
for path, ident, accent in (
    ("modules/Weather.qml", "weatherDock", "Colors.white"),
    ("modules/Power.qml", "powerButton", "Colors.white"),
    ("modules/Trash.qml", "trashButton", "Colors.white"),
):
    source = (ROOT / path).read_text(encoding="utf-8")
    block = source.split("id: " + ident + "\n", 1)[1].split("\n\n", 1)[0]
    assert "borderEnabled: true" in block, path
    assert "normalBorderColor: " + accent in block, path
    assert "borderGlowEnabled: true" not in block, path
workspace = (ROOT / "modules/Workspaces.qml").read_text(encoding="utf-8")
outer = workspace.split("id: workspacesDock", 1)[1].split("RectangularShadow {", 1)[0]
assert "border.width: 1" in outer
assert "border.color: Colors.white" in outer

# Workspace has an independent composite chassis; keep its original strengths
# and artwork, but both geometry shadows belong underneath its outer face.
for ident, depth in (("workspacesDockSoftGlow", -2), ("workspacesDockWideGlow", -3)):
    block = workspace.split("id: " + ident, 1)[1].split("\n    }", 1)[0]
    assert f"z: {depth}" in block
assert workspace.index("id: rearGlowFace") < workspace.index("id: workspacesRow")

# Shared geometry-only perimeter renderer used by standard and composite docks.
front = (ROOT / "components/DockPerimeterGlow.qml").read_text(encoding="utf-8")
assert "DockPerimeterGlow 1.0 DockPerimeterGlow.qml" in QMLDIR
binding = COMPONENT.split('objectName: "dockButtonBorderGlow"', 1)[1].split(
    'spread: dockButton.softGlowSpread', 1)[0]
assert 'z: 3' in binding
assert 'property real borderGlowSpread: 4' in COMPONENT
assert 'delegate: RectangularShadow {' in front
assert 'model: 4' in front
assert 'blur: frontGlow.reach' in front
assert 'spread: 0' in front
assert 'color: perimeterGlow.glowColor' in front
assert 'opacity: perimeterGlow.glowOpacity' in front
assert 'glowColor: dockButton.activeBorderGlowColor' in binding
assert 'glowOpacity: dockButton.borderGlowOpacity' in binding
assert 'Rectangle {' not in front
assert 'border.width: borderEnabled ? borderWidth : 0' in COMPONENT
assert 'border.color: activeBorderColor' in COMPONENT
assert 'GaussianBlur {' not in front and 'SafeDropShadow {' not in front
assert 'property int borderGlowSourceWidth' not in COMPONENT
for state, tint in (("normal", "normalDockGlowColor"), ("hover", "hoverDockGlowColor"),
                    ("pressed", "pressedDockGlowColor"), ("open", "openGlowColor")):
    assert f"property color {state}BorderGlowColor: {tint}" in COMPONENT
for path in ("modules/Applauncher.qml", "modules/Tasks.qml", "modules/Screenshot.qml"):
    source = (ROOT / path).read_text(encoding="utf-8")
    assert "normalBorderColor: Colors.white" in source
    assert "normalBorderGlowColor: Colors.blue" in source
for path in ("modules/Git.qml", "modules/ApolloHub.qml"):
    source = (ROOT / path).read_text(encoding="utf-8")
    assert "normalBorderGlowColor:" not in source
for path in ("modules/Workspaces.qml", "modules/Tray.qml", "modules/TomographDock.qml"):
    source = (ROOT / path).read_text(encoding="utf-8")
    assert "DockPerimeterGlow {" in source, path
assert "DockPerimeterGlow {" not in (ROOT / "modules/ProjectorDock.qml").read_text(encoding="utf-8")
for state, opacity in (("Idle", "0.70"), ("Hover", "0.80"), ("Pressed", "0.90"), ("Open", "1.00")):
    assert f"property real borderGlow{state}Opacity: {opacity}" in COMPONENT

# SwayPX-inspired rear halo is explicitly local to the two pilot docks.
assert "property real softGlowBlur: 10" in COMPONENT
assert "blur: dockButton.softGlowBlur" in COMPONENT
for path in ("modules/Git.qml", "modules/ApolloHub.qml"):
    source = (ROOT / path).read_text(encoding="utf-8")
    for needle in ("borderWidth: 1", "softGlowBlur: 20", "softGlowSpread: 0",
                   "softGlowIdleOpacity: 1.0", "softGlowHoverOpacity: 1.0",
                   "softGlowPressedOpacity: 1.0", "softGlowOpenOpacity: 1.0"):
        assert needle in source, (path, needle)

# Rounded modules follow their own corner geometry; square modules remain unchanged.
assert 'perimeterGlow.perimeterRadius, width / 2, height / 2' in front
assert 'frontGlow.width - 2 * frontGlow.cornerRadius' in front
assert 'model: frontGlow.arcRadius > 0 ? 12 : 0' in front
assert 'rotation: angle * 180 / Math.PI + 90' in front
rear = COMPONENT.split('blur: dockButton.softGlowBlur', 1)[1]
assert 'radius: dockButton.radius\n        spread: dockButton.wideGlowSpread' in rear
assert 'radius: dockButton.radius\n        blur: dockButton.softGlowBlur' in COMPONENT

# Tomograph's bottom-left dock has independent front and rear color planes.
tomograph = (ROOT / "modules/TomographDock.qml").read_text(encoding="utf-8")
button = tomograph.split("    TomographButton {", 1)[1].split("\n    }", 1)[0]
for token in ("idleBorderColor: Colors.white", "softGlowEnabled: false",
              "wideGlowEnabled: false", "perimeterGlowEnabled: false"):
    assert token in button, token
for name, depth, spread, states in (("tomographRearSoftGlow", -2, 3, ("0.86", "0.60", "0.50", "0.40")),
                                     ("tomographRearWideGlow", -3, 10, ("0.22", "0.12", "0.09", "0.07"))):
    plane = tomograph.split('objectName: "' + name + '"', 1)[1].split("\n    }", 1)[0]
    for token in ("anchors.fill: tomographButton", f"z: {depth}", f"spread: {spread}",
                  "radius: tomographButton.radius", "color: Colors.cyan", *states):
        assert token in plane, (name, token)
perimeter = tomograph.split("DockPerimeterGlow {", 1)[1].split("\n    }", 1)[0]
assert "glowColor: Colors.magenta" in perimeter
assert "z: 3" in perimeter
assert "lineThickness: tomographButton.activeBorderWidth" in perimeter

# Media perimeter follows the note's existing playback/open palette.
media = (ROOT / "modules/Mediaplayer.qml").read_text(encoding="utf-8")
assert "readonly property color accentColor: mpdPlaying ? Colors.cyan : Colors.orange" in media
assert "readonly property color artworkAccentColor: open ? Colors.magenta : accentColor" in media
for state in ("normal", "hover", "pressed", "open"):
    assert f"{state}BorderGlowColor: artworkAccentColor" in media
assert "normalBorderColor: Colors.white" in media
assert "color: mediaDock.open ? mediaDock.openGlowColor : mediaDock.accentColor" in media

assert "readonly property color frontAccentColor: open || mpdPlaying ? Colors.magenta : Colors.orange" in media
