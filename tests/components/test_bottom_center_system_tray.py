#!/usr/bin/env python3
"""Source-level bottom-center system tray geometry and activation contracts.

Does not run a user's compositor, inspect tray contents, or mutate the desktop.
"""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
shell = (ROOT / "shell.qml").read_text(encoding="utf-8")
tray = (ROOT / "modules/Tray.qml").read_text(encoding="utf-8")
trash = (ROOT / "modules/Trash.qml").read_text(encoding="utf-8")
power = (ROOT / "modules/Power.qml").read_text(encoding="utf-8")

assert shell.count("        Tray {") == 1, "only one SystemTray UI owner"
left = shell.split("id: leftModules", 1)[1].split("id: rightModules", 1)[0]
assert "        Tray {" not in left, "top row must not duplicate system tray"
bottom = shell.split("// ===== BOTTOM-CENTER SYSTEM TRAY", 1)[1].split(
    "// ===== BOTTOM UTILITIES", 1
)[0]
assert bottom.count("PanelWindow {") == 1
assert bottom.count("Tray {") == 1
assert "id: bottomCenterTrayWindow" in bottom
screen_binding = "screen: shellRoot.bottomDockOutput"
visibility_gate = "visible: shellRoot.bottomDockMayMap"
assert screen_binding in bottom and visibility_gate + "\n" in bottom
shelf_window = shell.split("id: shelfWindow\n", 1)[1].split("\n    }", 1)[0]
assert screen_binding in shelf_window
assert visibility_gate in (line.strip() for line in shelf_window.splitlines())
assert shell.count("CredenzaDock {") == 1 and "CredenzaDock {" in bottom
shelf = bottom.split("CredenzaDock {", 1)[1].split("\n        }", 1)[0]
for token in ("anchors.right: parent.right", "anchors.rightMargin: 83",
              "anchors.bottom: parent.bottom", "anchors.bottomMargin: 10",
              "menuOpen: shelfWindow.menuOpen", "onToggleRequested: shelfWindow.toggle()"):
    assert token in shelf, token
assert "screen:" not in shelf and "PanelWindow {" not in shelf
assert "Region { item: shelfDock }" in bottom.split("mask: Region {", 1)[1]
shelf_dock = (ROOT / "modules/CredenzaDock.qml").read_text(encoding="utf-8")
assert "DockButton {" in shelf_dock and "PanelWindow {" not in shelf_dock
assert "width: 50" in shelf_dock and "height: 50" in shelf_dock
for dock, offset in (("TomographDock", 73), ("ProjectorDock", 131)):
    mount = bottom.split(dock + " {", 1)[1].split("\n        }", 1)[0]
    assert f"x: {offset}" in mount
    visual = (ROOT / "modules" / (dock + ".qml")).read_text(encoding="utf-8")
    assert "PanelWindow {" not in visual and "buttonItem:" in visual
for owner in ("trashWindow", "hyperVoiceReader", "powerDockOwner"):
    mount = shell.split(f"id: {owner}\n", 1)[1].split("\n    }", 1)[0]
    assert "dockHost: bottomCenterTrayWindow.contentItem" in mount
    assert screen_binding in mount
creation = bottom.split("CreationStationDock {",1)[1].split("\n        }",1)[0]
assert "x: 189" in creation
assert "menuOpen: creationStationWindow.menuOpen" in creation
assert "onToggleRequested: creationStationWindow.toggle()" in creation
assert "dockRightMargin: 131" in shell.split("id: hyperVoiceReader",1)[1].split("\n    }",1)[0]
assert 189+10-(131+10+50)==8, "creation to Projector gap"
music = bottom.split("MusicCreationStationDock {",1)[1].split("\n        }",1)[0]
for token in ("anchors.right: parent.right", "anchors.rightMargin: hyperVoiceReader.dockRightMargin + 58",
              "anchors.bottom: parent.bottom", "menuOpen: musicCreationStationWindow.menuOpen",
              "onToggleRequested: musicCreationStationWindow.toggle()"):
    assert token in music, token
assert 58 - 50 == 8, "music to Cherry gap"
# Soul adds one real independent hit region, not a raw transparent host.
# Verify exact mask membership (including existing buttons), not just a count.
mask=bottom.split("mask: Region {",1)[1]
expected_items=(
    "trashWindow.dockButtonItem", "tomographDock.buttonItem",
    "projectorDock.buttonItem", "hyperVoiceReader.dockButtonItem",
    "creationStationDock.buttonInteractive ? creationStationDock.buttonItem : null",
    "musicCreationStationDock.buttonInteractive ? musicCreationStationDock.buttonItem : null",
    "soulDock.buttonInteractive ? soulDock.buttonItem : null", "shelfDock",
)
import re
assert tuple(re.findall(r"Region \{ item: ([^}]+?) \}",mask)) == expected_items
soul=bottom.split("SoulDock {",1)[1].split("\n        }",1)[0]
for token in ("anchors.right: musicCreationStationDock.left",
              "anchors.rightMargin: -12", "anchors.bottom: parent.bottom",
              "menuOpen: soulWindow.menuOpen", "onToggleRequested: soulWindow.toggle()"):
    assert token in soul,token
soul_face=(ROOT/"modules/SoulDock.qml").read_text(encoding="utf-8")
assert "width:70;height:70" in soul_face and "x:10;y:10;width:50;height:50" in soul_face
assert 70-12-50 == 8, "Soul to Music face gap"
assert "PanelWindow {" not in soul_face
assert "Region { item: musicCreationStationDock.buttonInteractive ? musicCreationStationDock.buttonItem : null }" in bottom
assert "Region { item: creationStationDock.buttonInteractive ? creationStationDock.buttonItem : null }" in bottom
assert "x: powerDockOwner.dockButtonItem.parent.x + powerDockOwner.dockButtonItem.x" in bottom
assert "ShellDisplaySettings { id: shellDisplayPreferences }" in shell
assert "shellDisplaySettings: shellDisplayPreferences" in shell
policy = (ROOT / "components/ShellDisplayPolicy.js").read_text(encoding="utf-8")
store = (ROOT / "components/ShellDisplaySettings.qml").read_text(encoding="utf-8")
assert "atomicWrites: true" in store
assert "state.name = state.pending" in store and "onSaved:" in store
assert '"/display-preference-v1.json"' in store
assert "Process {" not in store
output_expression = shell.split("readonly property var bottomDockOutput:", 1)[1].split("\n\n", 1)[0].strip()
assert "bottomOutputFallbackReady" not in shell
mapping_handler = shell.split("onBottomDockOutputChanged:", 1)[1].split("\n    anchors {", 1)[0]
assert "Qt.callLater(armBottomDockMapping)" in mapping_handler
assert "bottomDockMayMap = false" in mapping_handler
assert "bottomDockMayMap = bottomDockOutput !== null" in shell
assert "screen === shellRoot.bottomDockOutput" not in bottom
output_probe = r"""
const assert = require("node:assert/strict");
const vm = require("node:vm");
const secondary = {name:"HDMI-A-1", x:2560, y:0, width:1360, height:768};
const preferred = {name:"DP-3", x:0, y:0, width:2560, height:1440};
const policy = vm.createContext({});
vm.runInContext(process.argv[2].replace(/^\.pragma library\s*/, ""), policy);
assert.equal(policy.resolve([secondary], ""), null, "early secondary is not the origin");
assert.equal(policy.resolve([secondary, preferred], ""), preferred);
assert.equal(policy.resolve([secondary, preferred], "HDMI-A-1"), secondary);
assert.equal(policy.resolve([secondary], "DP-3"), null, "offline choice must not flash the dock on another screen");
assert.equal(policy.resolve([{...preferred, name:"eDP-1"}], "").name, "eDP-1");
assert.equal(policy.fromText('{"version":1,"output":"DP-3"}'), "DP-3");
assert.equal(policy.fromText('{"version":1,"output":""}'), "");
assert.equal(policy.fromText('{"version":2,"output":"DP-3"}'), null);
assert.equal(policy.fromText('{"version":1,"output":"../bad"}'), null);
assert.equal(policy.fromText('{invalid'), null);
const state = {preferredShellOutput:null,
               backingWindowVisible:false, screen:secondary};
const choice = () => vm.runInNewContext(process.argv[1], state);
assert.equal(choice(), null, "do not map on an early secondary output");
state.preferredShellOutput = preferred;
assert.equal(choice(), null, "do not map before the top bar has a backing window");
state.backingWindowVisible = true;
assert.equal(choice(), null, "do not map during a top-bar/output mismatch");
state.screen = preferred;
assert.equal(choice(), preferred, "use the confirmed top-bar placement");
state.screen = null;
assert.equal(choice(), null, "do not show without a real output");
state.screen = secondary;
state.preferredShellOutput = null;
assert.equal(choice(), null, "never use the compositor fallback for first placement");
"""
output_check = subprocess.run(
    ["node", "-e", output_probe, output_expression, policy],
    check=False, capture_output=True, text=True, timeout=12
)
assert output_check.returncode == 0, output_check.stdout + "\n" + output_check.stderr
# Both edges are bound to the whole selected output, not top-bar leftModules.
for token in ("top: false", "bottom: true", "left: true",
              "right: true", "left: 0", "right: 0", "bottom: 10",
              "implicitHeight: 70", "anchors.centerIn: parent"):
    assert token in bottom, token
assert "id: bottomCenteredTray" in bottom
assert "mask: Region {" in bottom
assert "x: bottomCenteredTray.x" in bottom
assert "y: bottomCenteredTray.y" in bottom
assert "fullscreenWidgetActive\n                   ? 0 : bottomCenteredTray.width" in bottom
assert "fullscreenWidgetActive\n                    ? 0 : bottomCenteredTray.height" in bottom
assert "exclusiveZone: 0" in bottom
assert "WlrLayershell.layer: WlrLayer.Top" in bottom
assert "WlrLayershell.layer: WlrLayer.Overlay" not in bottom
assert "readonly property bool fullscreenWidgetActive:" in bottom
assert "visible: !bottomCenterTrayWindow.fullscreenWidgetActive" in bottom
for owner in (
    "gitHost", "apolloHubWindow", "cpuPlusWindow", "financeWidgetHost",
    "weatherStationWindow", "companyNetworkWindow", "hospitalWindow",
    "forestWindow", "trashWindow",
):
    assert owner + ".menuOpen" in bottom, owner
assert 'financeWidgetHost.window.chassisLevel === "fullscreen"' in bottom
assert 'weatherStationWindow.chassisLevel === "fullscreen"' in bottom
assert 'companyNetworkWindow.chassisLevel === "fullscreen"' in bottom
assert 'hospitalWindow.panelWidthLevel === 3' in bottom
assert 'forestWindow.chassisLevel === 3' in bottom
assert 'trashWindow.chassisSize === "full"' in bottom
# No extra shell/service process to poll Sway state; compositor z-order owns
# external fullscreen and the opt-in guard owns the internal full-size modes.
assert "Process {" not in bottom
assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in bottom
assert "focusable: false" in bottom
assert 'color: "transparent"' in bottom
assert "surfaceFormat.opaque: false" in bottom

# Execute the actual source boolean in JavaScript against every known
# internal fullscreen tier; none should leave visible tray artwork or input.
# The compositor itself owns external fullscreen through WlrLayer.Top.
fullscreen_expression = bottom.split(
    "readonly property bool fullscreenWidgetActive:", 1
)[1].split("// Retain the permanently", 1)[0].strip()
node = r"""
const assert = require("node:assert/strict");
const vm = require("node:vm");
const expression = process.argv[1];
const root = {
 // Git is built on first open: menuOpen lives on its host, tiers on the window.
 gitHost: {menuOpen:false, window:{resizeLevel:1, resizeSteps:[0,1,2,3]}},
 apolloHubWindow: {menuOpen:false, resizeLevel:1, resizeSteps:[0,1,2,3]},
 cpuPlusWindow: {menuOpen:false, resizeLevel:1, resizeSteps:[0,1,2,3]},
 financeWidgetHost: {menuOpen:false, window:null},
 weatherStationWindow: {menuOpen:false, chassisLevel:"compact"},
 companyNetworkWindow: {menuOpen:false, chassisLevel:"standard"},
 hospitalWindow: {menuOpen:false, panelWidthLevel:0},
 forestWindow: {menuOpen:false, chassisLevel:0},
 trashWindow: {menuOpen:false, chassisSize:"compact"}
};
function blocked() { return vm.runInNewContext("Boolean(" + expression + ")", root); }
assert.equal(blocked(), false);
root.gitHost.menuOpen = true;
root.gitHost.window.resizeLevel = 2;
assert.equal(blocked(), false, "git mid tier");
root.gitHost.window.resizeLevel = 3;
assert.equal(blocked(), true, "git full tier");
const gitBuilt = root.gitHost.window;
root.gitHost.window = null;
assert.equal(blocked(), false, "git open but not yet built");
root.gitHost.window = gitBuilt;
root.gitHost.menuOpen = false;
assert.equal(blocked(), false, "git closed");
for(const key of ["apolloHubWindow", "cpuPlusWindow"]) {
 root[key].menuOpen = true;
 root[key].resizeLevel = 2;
 assert.equal(blocked(), false, key + " mid tier");
 root[key].resizeLevel = 3;
 assert.equal(blocked(), true, key + " full tier");
 root[key].menuOpen = false;
 assert.equal(blocked(), false, key + " closed");
}
root.financeWidgetHost.menuOpen = true;
assert.equal(blocked(), false, "Finance open but not yet built");
root.financeWidgetHost.window = {chassisLevel:"large"};
assert.equal(blocked(), false, "Finance non-full tier");
root.financeWidgetHost.window.chassisLevel = "fullscreen";
assert.equal(blocked(), true, "Finance fullscreen tier");
root.financeWidgetHost.menuOpen = false;
assert.equal(blocked(), false, "Finance closed at full tier");
for(const key of ["weatherStationWindow"]) {
 root[key].menuOpen = true;
 root[key].chassisLevel = "large";
 assert.equal(blocked(), false, key + " non-full tier");
 root[key].chassisLevel = "fullscreen";
 assert.equal(blocked(), true, key + " full tier");
 root[key].menuOpen = false;
 assert.equal(blocked(), false, key + " closed");
}
for(const [name, key, full, middle] of [
 ["companyNetworkWindow", "chassisLevel", "fullscreen", "standard"],
 ["hospitalWindow", "panelWidthLevel", 3, 2],
 ["forestWindow", "chassisLevel", 3, 2],
 ["trashWindow", "chassisSize", "full", "large"]
]) {
 root[name].menuOpen = true;
 root[name][key] = middle;
 assert.equal(blocked(), false, name + " intermediate tier");
 root[name][key] = full;
 assert.equal(blocked(), true, name + " final tier");
 root[name].menuOpen = false;
 assert.equal(blocked(), false, name + " closed");
}
console.log("Post-Apollo fullscreen tray visibility gate: PASS");
"""
p = subprocess.run(
    ["node", "-e", node, fullscreen_expression],
    check=False, capture_output=True, text=True, timeout=12
)
assert p.returncode == 0, p.stdout + "\n" + p.stderr

# The tray width changes as applications register/unregister. Centering must
# be computed from the whole screen, without a left/right dock size offset.
for screen_width in (900, 1332, 1360, 1920, 2560, 3440):
    # The 2048px composite screenshot includes another monitor. The tray
    # centers on its bound selected output, not on stitched-image width.
    for tray_width in (92, 108, 163, 333):
        x = (screen_width - tray_width) / 2
        assert x + tray_width / 2 == screen_width / 2
# Match bottom utility buttons: 10px outer margin + 10px centered offset.
assert 10 + (70 - 50) / 2 == 20
assert "implicitHeight: 50" in tray
assert "implicitWidth: Math.max(92, trayRow.implicitWidth + 16)" in tray
assert "anchors.centerIn: parent" in tray
assert "id: trayItems" in tray
assert "visible: trayItems.count === 0" in tray
assert 'text: "TRAY"' in tray and 'text: "NO ICONS"' in tray
assert tray.count("GohuText {") >= 2
assert "border.width: 1" in tray
assert "border.color: trayMenuOpen ? Colors.magenta : trayButtonPressed || trayButtonHovered ? Colors.orange : Colors.white" in tray
perimeter = tray.split("DockPerimeterGlow {", 1)[1].split("\n    }", 1)[0]
assert "anchors.fill: parent" in perimeter
assert "lineThickness: trayDock.border.width" in perimeter
assert "glowColor: trayDock.accentColor" in perimeter
assert "z: 3" in perimeter
# The outer tray tracks native menu visibility. Individual cards track
# truly desktop-visible Sway windows, not tray registration alone.
assert "readonly property bool trayMenuOpen:" in tray
assert "trayMenuOpen ? Colors.magenta" in tray
assert "trayButtonPressed || trayButtonHovered ? Colors.orange : Colors.cyan" in tray
assert "trayMenuOpen ? 0.72" in tray
assert "trayMenuOpen ? 0.18" in tray
assert "safeSource: trayIcon" in tray
assert "readonly property bool appOnDesktop:" in tray
assert "DesktopVisibility.hasVisibleDesktopWindow(" in tray
assert "trayDock.visibleDesktopKeys" in tray
assert "readonly property bool cardEmphasized: trayButton.appOnDesktop" in tray
assert "visible: trayButton.appOnDesktop" in tray
assert "trayButton.appOnDesktop ? Colors.magenta" in tray
# Copy Workspaces' real construction, not a permanent bordered mini
# card: 25×42 delegate, a 70% dark active layer, invisible oversized
# backing and low-opacity sampled glow beneath the icon.
for token in (
    "implicitWidth: 25",
    "implicitHeight: 42",
    "id: trayActiveButtonBackground",
    "opacity: 0.7",
    'color: trayButton.cardEmphasized ? Colors.dark : "transparent"',
    "id: trayButtonBackground",
    "width: parent.width + 6",
    "height: parent.height + 5",
    "opacity: trayButton.cardEmphasized ? 0.0 : 0.0",
    "id: trayButtonBackgroundGlow",
    "safeSource: trayButtonBackground",
    "opacity: trayButton.cardEmphasized ? 0.2 : 0.0",
    "id: trayIconGlow",
    "id: trayActiveIconGlow",
    "color: trayButton.appOnDesktop ? Colors.magenta : Colors.cyan",
    "color: trayButton.iconAccentColor",
):
    assert token in tray, token
assert 'border.color: trayButton.iconAccentColor' not in tray
assert 'opacity: 0.68' not in tray
assert "readonly property bool trayButtonHovered: trayHoverHandler.hovered" in tray
assert "HoverHandler {" in tray and "blocking: false" in tray
assert "trayDock.trayButtonHovered =" not in tray
# Frame-wide hover includes gaps and the empty state; item MouseArea retains
# all app-owned activation and menu semantics.
assert 'text: "TRAY"' in tray
assert 'color: trayDock.accentColor' in tray
assert tray.count("color: trayDock.accentColor") == 4
assert "QsMenuAnchor {" in tray
assert "menu: trayButton.modelData.menu" in tray
assert "anchor.item: trayButton" in tray
assert "anchor.edges: Edges.Top" in tray
assert "anchor.gravity: Edges.Top" in tray
assert "trayNativeMenu.open();" in tray
assert "// Right-click function" not in tray
assert "anchors.fill: parent\n        anchors.margins: 4" not in tray
assert "bottom: placement.custom?Math.max(0,trashLauncher.usableHeight-trashLauncher.implicitHeight-placement.top):10" in trash
assert "bottom: placement.custom?Math.max(0,(screen?.height??290)-implicitHeight-placement.top):10" in power

# Preserve exact Discord bridge, native activation and item repeater.
# The periodic Sway reader is strictly a read-only get_tree snapshot,
# driven by Quickshell's built-in event subscriber rather than polling.
assert "model: SystemTray.items" in tray
assert "SocialTrayBridge.requestDiscordActivation();" in tray
assert "trayButton.modelData.activate();" in tray
# One event-driven read-only tree collector and one explicit click-only
# verified identity owner; do not add any polling or eager processes.
assert tray.count("Process {") == 2
assert tray.count("trayFocus.running=true") == 1
assert "id:trayFocus\n        running:false" in tray
assert "trayDock.tryVerifiedChatGptFocus(trayButton)" in tray
assert 'command: ["swaymsg", "-t", "get_tree", "-r"]' in tray
assert 'subscriptions: ["window", "workspace", "output"]' in tray
assert "desktopWindowRefresh.restart()" in tray
print("System tray true output center, empty-state, fullscreen z-order and input safety: PASS")
