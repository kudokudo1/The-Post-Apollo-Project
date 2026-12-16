#!/usr/bin/env python3
"""Repository tag and project-file list virtualization contracts."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitRepositoryView.qml").read_text()
for view,model,row,action in (
    ("repositoryScroll3","root.repositoryService ? root.repositoryService.tags : []","tagRow","root.selectedTag ="),
    ("repositoryScroll7","root.projectLineRows","projectLineRow","root.selectProjectLine("),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    v=s[a:b]
    assert "model: "+model in v
    assert "cacheBuffer: 0" in v and "reuseItems: true" in v
    assert "delegate: Rectangle {" in v and "id: "+row in v
    assert action in v and "required property var modelData" in v
    assert "Repeater {" not in v
    assert "width: "+view+".width" in v
assert "id: tagColumn" not in s and "id: projectLineColumn" not in s
assert 'root.subMode === "files" ? root.projectLinesForView() : []' in s
assert s.count("root.projectLinesForView()")==1
assert "NO RULES MATCH FILTER" in s and "FILE IS EMPTY" in s
assert "clearTagRemoteCheck();" in s
print("Repository inventory virtualization contracts PASS")
