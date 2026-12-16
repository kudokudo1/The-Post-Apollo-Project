#!/usr/bin/env python3
"""Local dropdown virtualization source guard; native interaction is separate."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
a=s.index("                                    ListView {\n                                        id: localTargetFlick")
b=s.index("                                    NeonScrollBar {\n                                        flickable: localTargetFlick",a)
v=s[a:b]
assert "model: root.localTargetRows" in v
assert "cacheBuffer: 0" in v and "reuseItems: true" in v
assert "Repeater {" not in v
assert "header: Rectangle {" in v and "delegate: Rectangle {" in v
assert "root.showTrackChoice()" in v and "selectTrackCheckoutRemote()" in v
assert "selectLocalText(" in v and "root.localTargetMenuOpen = false" in v
assert "required property var modelData" in v
assert "localTargetMenuColumn" not in s
assert "const trackOffset = root.showTrackChoice() ? 1 : 0;" in s
assert "flickable: localTargetFlick" in s
print("GitW local selector virtualization source guards PASS")
