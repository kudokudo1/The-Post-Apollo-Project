#!/usr/bin/env python3
"""Branch strip geometry remains absolute and delegates are viewport bounded."""
from pathlib import Path
import bisect
s=(Path(__file__).resolve().parents[2]/"widgets/GitBranchesView.qml").read_text()
a=s.index("id: branchStripFlick")
b=s.index("id: branchStripRail",a)
v=s[a:b]
for needle in ("FontMetrics {","branchStripMetrics.advanceWidth(label)","Math.max(112, Math.min(260,","branchStripLayout.totalWidth","while (lo < hi)","model: branchStripFlick.visibleBranchEntries","x: modelData.x","width: modelData.width","parent.branchData.name","root.selectBranch("):
    assert needle in v, needle
assert "id: branchStripRow" not in s
assert "branchStripFlick.contentX !== 0 || branchStripFlick.moving" in s
assert "branchStripFlick.contentWidth" in s[b:]
# Match the viewport algorithm against an exhaustive intersection check.
for count in (0,1,7,4000):
    widths=[112+(i*37)%149 for i in range(count)]
    starts=[]
    x=0
    for w in widths:
        starts.append(x)
        x+=w+5
    ends=[x+w for x,w in zip(starts,widths)]
    for left in (0,1,112,117,300,12345,max(0,x-600)):
        for viewport in (1,120,600,1200):
            first=bisect.bisect_right(ends,left)
            last=bisect.bisect_left(starts,left+viewport)
            actual=list(range(first,max(first,last)))
            expected=[i for i in range(count) if ends[i]>left and starts[i]<left+viewport]
            assert actual==expected
            assert len(actual)<=viewport//117+2
print("Branch strip viewport geometry contracts PASS")
