#!/usr/bin/env python3
"""Source safety contracts for opt-in global Super-key widget toggles.

Global Sway dispatch cannot be proved without the user's live config/seat.
This test verifies the exact eight chords route to the existing widget owners.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
SWAY = (ROOT / "config/sway/post-apollo-widget-hotkeys.conf").read_text(
    encoding="utf-8")
SHELL = (ROOT / "shell.qml").read_text(encoding="utf-8")
MEDIA = (ROOT / "modules/Mediaplayer.qml").read_text(encoding="utf-8")

expected = {
    "Mod4+t": "todo",
    "Mod4+m": "social",
    "Mod4+Shift+m": "finance",
    "Mod4+n": "notifications",
    "Mod4+a": "apolloHub",
    "Mod4+Shift+t": "clock",
    "Mod4+Shift+w": "weatherStation",
    "Mod4+r": "media",
}
chords = re.findall(
    r"^bindsym --no-repeat (Mod4(?:\+Shift)?\+[a-z])"
    r"\s+exec qs ipc call controlMenus (\w+)\s*$",
    SWAY, flags=re.MULTILINE,
)
assert len(chords) == len(expected), chords
assert dict(chords) == expected, chords
assert len({chord for chord, _ in chords}) == len(expected), "duplicate chord"
assert "Mod4+grave" not in SWAY, "Koinoikos prefix must stay untouched"
assert not re.search(r"^(include|mode|exec_always|bindcode)\b", SWAY, re.M)
assert "guarded" in SWAY, "include must remain conflict-gated"
assert "No automatic reload" in SWAY
INSTALLER = (ROOT / "scripts/ensure_post_apollo_widget_hotkeys.py").read_text(
    encoding="utf-8")
assert 'def inspect(' in INSTALLER
assert 'checked_config(config, candidate, validator)' in INSTALLER
assert 'return False, "SKIPPED // user shortcuts take priority:' in INSTALLER
assert 'os.replace(temp, target)' in INSTALLER
assert 'swaymsg reload' not in INSTALLER
assert 'Quickshell.watchFiles = false;' in SHELL
BOOTSTRAP = (ROOT / "services/system/SwayWidgetHotkeyBootstrap.qml").read_text(encoding="utf-8")
assert "SwayWidgetHotkeyBootstrap {" in SHELL
assert "Process {" not in SHELL, "root must remain process-free"
assert "POST_APOLLO_AUTO_WIDGET_HOTKEYS" in BOOTSTRAP
assert '"--install"' in BOOTSTRAP
assert "ensure_post_apollo_widget_hotkeys.py" in BOOTSTRAP

# Reuse the one existing controlMenus endpoint. No second widget instance.
assert SHELL.count('target: "controlMenus"') == 1
handler = SHELL.split('target: "controlMenus"', 1)[1].split(
    "// ===== SERVICES", 1)[0]
routes = {
    "todo": "tasksWindow.toggle()",
    "finance": "financeWidgetHost.toggle()",
    "notifications": "notificationsHubWindow.toggle()",
    "apolloHub": "apolloHubWindow.toggle()",
    "clock": "timewWindow.toggle()",
    "weatherStation": "weatherStationWindow.toggle()",
    "media": "sharedMediaDock.toggleDeck()",
    "git": "gitHost.toggle()",
    "hospital": "hospitalWindow.toggle()",
}
router = SHELL.split("function routeControlMenu(action)",1)[1].split("TabletPadOwner",1)[0]
for method, call in routes.items():
    assert f'function {method}(): void {{ shellRoot.routeControlMenu("{method}"); }}' in handler, method
    assert call in router, (method, call)
assert 'function social(): void { shellRoot.routeControlMenu("social"); }' in handler
assert "Qt.callLater(function()" in router
assert "messagingWindow.menuOpen=!messagingWindow.menuOpen;" in router
assert "ControlMenuPolicy.dispatch(action" in router
assert "onActionRequested:action=>shellRoot.routeControlMenu(action)" in SHELL
assert "sharedMediaDock.deckOpen =" not in router
# Media's owner must calculate initial placement for keyboard and click.
# Escape closing through the parent retains the existing QML binding.
assert MEDIA.count("function toggleDeck()") == 1
assert "onLeftClicked: mediaRoot.toggleDeck()" in MEDIA
assert "mediaDock.mapToItem(null, 0, 0).x" in MEDIA
# Layout ownership now separates the default dock-relative placement from
# a user-restored position on the same output. Preserve both paths.
toggle = MEDIA.split("function toggleDeck()", 1)[1].split(
    "readonly property var hubMediaController", 1)[0]
assert re.search(r"if \(!mediaRoot\.deckOpen\)\s*\{", toggle)
assert "screenWidth - deckPanel.panelWidth - 8" in toggle
assert re.search(r"deckPanel\.layoutDefaultLeft = Math\.max\(\s*"
                 r"8, Math\.min\(maxLeft, Math\.round\(50 \+ dockSceneX\)\)"
                 r"\s*\);", toggle)
assert re.search(r"if \(!deckPanel\.layoutPositionInUse\)\s*"
                 r"deckPanel\.panelLeftMargin = deckPanel\.layoutDefaultLeft;", toggle)
assert toggle.count("deckPanel.panelLeftMargin =") == 1
DECK = (ROOT / "widgets/MediaDeckW.qml").read_text(encoding="utf-8")
assert 'layoutPositionOutput === screen.name' in DECK
assert 'layoutPositionOutput = screen.name;' in DECK
assert 'panelLeftMargin = state.x;' in DECK
assert 'deck.panelLeftMargin = deck.layoutDefaultLeft;' in DECK
assert MEDIA.count("mediaRoot.deckOpen = !mediaRoot.deckOpen;") == 1
assert "menuOpen: mediaRoot.deckOpen" in MEDIA
assert "onCloseRequested: mediaRoot.deckOpen = false" in MEDIA

print("Super widget hotkeys source contracts: PASS")
