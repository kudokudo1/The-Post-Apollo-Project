#!/usr/bin/env python3
"""Source contract for changed-file virtualization; no Git operations."""
from pathlib import Path
s = (Path(__file__).resolve().parents[2] / "widgets/GitChangesView.qml").read_text()
a = s.index("ListView {\n                            id: changesScroll1")
b = s.index("NeonScrollBar {", a)
view = s[a:b]
assert "Repeater {" not in view
assert "cacheBuffer: 176" in view and "reuseItems: false" in view
assert "model: root.changesService ? root.changesService.files : []" in view
assert "delegate: Rectangle {" in view
assert "required property var modelData" in view
assert "root.selectedPath" in view and "modelData.path" in view
assert "root.selectFile(" in view and "fileRow.modelData" in view
assert 'text: "WORKTREE CLEAN"' in view
assert "height: visible ? implicitHeight : 0" in view
assert "flickable: changesScroll1" in s[b:b+500]
assert 'geometryMode: "viewport"' in s[b:b+500]
print("Changed-file virtualization and exact selection contract: PASS")
