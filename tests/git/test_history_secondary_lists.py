#!/usr/bin/env python3
"""Structural guards for the three virtualized secondary History lists."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitHistoryView.qml").read_text()
for view,model,row,action in (
    ("historyScroll3","changedFiles","changedFileRow","showFileDiff("),
    ("historyScroll6","queryRows","queryRow","root.selectCommit("),
    ("historyScroll7","reflogRows","reflogRow","root.selectReflogEntry("),
):
    a=s.index("id: "+view)
    assert s[:a].rstrip().endswith("ListView {")
    b=s.index("flickable: "+view,a)
    block=s[a:b]
    assert "model: root.historyService ? root.historyService."+model+" : []" in block
    assert "cacheBuffer: 0" in block and "reuseItems: true" in block
    assert "delegate: Rectangle {" in block
    assert "id: "+row in block
    assert action in block
    assert "Repeater {" not in block
    assert "width: "+view+".width" in block
for obsolete in ("fileColumn","queryResultColumn","reflogColumn"):
    assert "id: "+obsolete not in s
assert 'text: "NO QUERY RESULTS"' in s
assert "id: historyRowPool" in s
print("History secondary list virtualization guards PASS")
