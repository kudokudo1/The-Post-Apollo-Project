#!/usr/bin/env python3
"""Branch plan presentation is virtualized without changing operation ownership."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitBranchesView.qml").read_text()
for view,model,height in (
    ("restackPlanFlick","stackPlanner ? stackPlanner.plan : []",42),
    ("submitPlanFlick","stackSubmitService ? stackSubmitService.plan : []",46),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    v=s[a:b]
    assert "model: "+model in v
    assert "cacheBuffer: 0" in v and "reuseItems: true" in v
    assert "delegate: Rectangle {" in v
    assert "required property var modelData" in v
    assert "height: "+str(height) in v
    assert "width: "+view+".width" in v
    assert "Repeater {" not in v
assert "id: restackPlanRows" not in s and "id: submitPlanRows" not in s
assert "stackPlanner.plan.slice(0, 3)" in s
assert "onTriggered: root.previewRestack()" in s
print("Branches plan virtualization contracts PASS")
