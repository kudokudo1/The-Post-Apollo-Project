#!/usr/bin/env python3
"""Repository secondary inventory virtualization source contracts."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitRepositoryView.qml").read_text()
for view,row,model,reuse in (
    ("repositoryScroll1","remoteRow","root.repositoryService ? root.repositoryService.remotes : []","true"),
    ("repositoryScroll4","worktreeRow","root.branchWorkspaceService ? root.branchWorkspaceService.worktrees : []","false"),
    ("repositoryScroll5","submoduleRow","root.repositoryService ? root.repositoryService.submodules : []","true"),
    ("repositoryScroll6","configRow","root.configViewRows","true"),
    ("repositoryScroll8","hookRow","root.repositoryService ? root.repositoryService.hooks : []","false"),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    v=s[a:b]
    assert "model: "+model in v
    assert "cacheBuffer: 0" in v and "reuseItems: "+reuse in v
    assert "delegate: Rectangle {" in v and "id: "+row in v
    assert "required property var modelData" in v
    assert "Repeater {" not in v
    assert "width: "+view+".width" in v
assert 'root.subMode === "config" ? root.configRowsForView() : []' in s
assert s.count("root.configRowsForView()")==1
for action in ("root.selectRemote(",".unlockWorktree(",".lockWorktree(",".setHookEnabled(","root.selectConfigRow("):
    assert action in s
for label in ("NO SUBMODULES","NO ACTIVE HOOK FILES","NO CONFIG MATCHES"):
    assert label in s
print("Repository secondary inventory contracts PASS")

# Fixed-height empty headers avoid ListView implicit geometry feedback.
assert "height: visible ? implicitHeight : 0" not in s
assert s.count("height: visible ? 42 : 0") >= 4
