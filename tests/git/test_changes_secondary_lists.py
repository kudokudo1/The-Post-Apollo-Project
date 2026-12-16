#!/usr/bin/env python3
"""Stash and conflict list virtualization guards."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitChangesView.qml").read_text()
for view,model,row,action in (
    ("changesScroll5","stashes","stashRow","root.changesService.previewStash("),
    ("changesScroll7","conflicts","conflictRow","root.selectFile("),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    v=s[a:b]
    assert "model: root.changesService ? root.changesService."+model+" : []" in v
    assert "cacheBuffer: 0" in v and "reuseItems: true" in v
    assert "delegate: Rectangle {" in v
    assert "id: "+row in v and action in v
    assert "required property var modelData" in v
    assert "Repeater {" not in v
    assert "width: "+view+".width" in v
assert "NO STASHES" in s and "NO UNRESOLVED CONFLICTS" in s
assert "id: stashColumn" not in s and "id: conflictColumn" not in s
print("Changes secondary list virtualization contracts PASS")
