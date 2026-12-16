#!/usr/bin/env python3
"""Guard History's fixed-size viewport row pool."""
from pathlib import Path
import math
s=(Path(__file__).resolve().parents[2]/"widgets/GitHistoryView.qml").read_text()
a=s.index("readonly property int firstRow:")
b=s.index("\n                            }",a)
v=s[a:b]
assert "Math.floor(historyScroll1.contentY / 50)" in v
assert "Math.ceil(Math.max(0, historyScroll1.height) / 50) + 1" in v
assert "root.displayedRows.length - firstRow" in v
assert "historyRowPool.firstRow + index" in v
assert "root.displayedRows[rowOrdinal] || ({})" in v
assert "y: rowOrdinal * 50" in v
assert "if (!commitRow.modelData.sha)" in v
assert "root.selectCommit(" in v
assert "root.displayedRows.length * 50" in s
assert "model: root.displayedRows" not in s
# Check the matching arithmetic for empty, partial, large and tail views.
for total in (0,1,7,4000):
    for height in (0,1,49,50,51,600,601):
        for y in (0,1,49,50,1234,max(0,total*50-height)):
            first=max(0,min(total,math.floor(y/50)))
            count=max(0,min(total-first,math.ceil(max(0,height)/50)+1))
            assert 0<=count<=math.ceil(height/50)+1
            assert first+count<=total
            if height>0:
                visible=[i for i in range(total) if i*50<y+height and (i+1)*50>y]
                assert all(first<=i<first+count for i in visible)
print("History bounded row pool contracts PASS")
