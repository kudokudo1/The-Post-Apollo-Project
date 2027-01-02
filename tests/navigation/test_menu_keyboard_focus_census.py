"""Static binding census supplements native guard witnesses, not compositor acceptance."""
from pathlib import Path
import re
root=Path(__file__).resolve().parents[2]
def read(path):return (root/path).read_text(encoding="utf-8")
for path, expected, guard, anchor in [
    ("widgets/GitW.qml",22,"menuShortcutFocusAvailable","gitKeyboardFocusAnchor.Window.active"),
    ("widgets/HospitalW.qml",21,"menuShortcutFocusAvailable","keyboardFocusAnchor.Window.active"),
]:
    text=read(path)
    assert f"readonly property bool {guard}:" in text
    assert "MenuFocus.protectedFocus(root.activeFocusItem)" in text
    blocks=re.findall(r'Shortcut \{(.*?)\n    \}',text,re.S)
    apps=[b for b in blocks if 'context: Qt.ApplicationShortcut' in b]
    assert len(apps)==expected,(path,len(apps))
    for b in apps:
        if 'sequence: "Esc"' in b:assert anchor in b
        elif 'root.standardModeKeysAvailable' in b or 'root.mainModeKeysAvailable' in b:pass
        else:assert guard in b,b[:100]
for path,owner in [
    ("widgets/ApolloHubW.qml","hub"),("widgets/CpuPlusW.qml","cpuPlusWindow"),
    ("widgets/notifications/NotificationsHubW.qml","root"),
    ("widgets/messanger/MessagingW.qml","messagingWindow"),("widgets/MediaDeckW.qml","deck"),
]:
    assert f"MenuFocus.protectedFocus({owner}.activeFocusItem)" in read(path),path
# TimeW is a PanelWindow wrapper, not the QWindow that owns the active
# editor. Both shortcut availability and explicit anchor restoration must
# inspect the real content item's window, including dynamically loaded input.
timew=read("widgets/TimeW.qml")
native_focus="MenuFocus.protectedFocus(timew.contentItem.Window.window?.activeFocusItem)"
navigation=timew.split("readonly property bool navigationKeysAvailable:",1)[1].split("readonly property",1)[0]
assert "standardKeysAvailable" in navigation and f"!{native_focus}" in navigation
restore=timew.split("function restoreKeyboardFocus() {",1)[1].split("}",1)[0]
assert f"if (standardKeysAvailable && !{native_focus})" in restore
assert "keyboardAnchor.forceActiveFocus()" in restore
assert "MenuFocus.protectedFocus(timew.activeFocusItem)" not in timew
shell=read("shell.qml")
swap=shell.split('sequence: "Ctrl+Tab"',1)[1].split("onActivated:",1)[0]
assert "hospitalWindow.menuShortcutFocusAvailable" in swap
assert "gitHost.window?.menuShortcutFocusAvailable" in swap
app=read("widgets/AppControlW.qml")
assert app.count("MenuFocus.searchNavigationReserved(")==2
assert "function handleKey(event)" in app
print("PASS 43 legacy application shortcut bindings and shell owner handoff guard; local widget guard census")
