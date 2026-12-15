#!/usr/bin/env python3
"""Remote branch presentation contract; not a native memory measurement."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[2]
source = (root / "widgets/GitRepositoryView.qml").read_text()
start = source.index("ListView {\n                            id: repositoryScroll2")
end = source.index("NeonScrollBar {", start)
view = source[start:end]
assert "Repeater {" not in view
assert "model: root.remoteBranchRows()" in view
assert "delegate: Rectangle {" in view
assert "required property var modelData" in view
assert "width: repositoryScroll2.width" in view
assert "reuseItems: false" in view
assert int(re.search(r"cacheBuffer: (\d+)", view)[1]) <= 136
assert 'root.armedAction' in view and '"CONFIRM"' in view
assert 'root.armOrRun(' in view and '"delete-rbranch:" + full' in view
assert 'const slash = full.indexOf("/")' in view
assert 'if (slash <= 0)' in view
assert 'const remote = full.slice(0, slash)' in view
assert 'const branchName = full.slice(slash + 1)' in view
assert re.search(r"deleteRemoteBranch\(\s*remote,\s*branchName,\s*true\s*\)", view)
assert "root.selectedRemoteBranch =" in view
assert "flickable: repositoryScroll2" in source[end:end+200]
print("Remote branch ListView, bounded buffer, identity and action contract: PASS")
