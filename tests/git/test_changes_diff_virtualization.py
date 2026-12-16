#!/usr/bin/env python3
"""Diff list virtualization preserves original model ordinals and actions."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitChangesView.qml").read_text()
for view,model,row,action in (
    ("changesScroll3","root.changesService ? root.changesService.hunks : []","hunkRow","root.selectedHunkIndex ="),
    ("changesScroll4","root.selectedHunkLines()","lineRow","root.selectedLineIndex ="),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    v=s[a:b]
    assert "model: "+model in v
    assert "cacheBuffer: 0" in v and "reuseItems: true" in v
    assert "required property int index" in v and "required property var modelData" in v
    assert row+".index;" in v and action in v
    assert "root.clearArm();" in v
    assert "Repeater {" not in v
    assert "width: "+view+".width" in v
    assert "mountingParent: "+view+".parent.parent" in s[b:b+400]
assert "lineRow\n                                                        .modelData" in s or ".selectable" in s
for label in ("UNTRACKED FILE // STAGE WHOLE FILE FIRST","NO HUNKS IN THIS SIDE","SELECT A HUNK"):
    assert label in s
assert "id: hunkColumn" not in s and "id: lineColumn" not in s
print("Changes diff list virtualization contracts PASS")
