#!/usr/bin/env python3
"""History graph surface is bounded by the viewport, not commit count."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitHistoryView.qml").read_text()
a=s.index("id: topologyCanvas")
b=s.index("Repeater {",a)
v=s[a:b]
assert "height: Math.max(1, historyScroll1.height)" in v
assert "y: historyScroll1.contentY" in v
assert "onViewportYChanged: requestPaint()" in v
assert "anchors.fill: parent" not in v
assert "i * 50 + 25 - viewportY" in v
assert "+ 25 - viewportY;" in v
assert "if (y2 < 0 || y1 > height)" in v
assert "root.displayedRows.length * 50" in s
assert "parentIndex <= i" in v
print("History viewport-sized Canvas source guards PASS")
