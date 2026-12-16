#!/usr/bin/env python3
"""Demand-bound Control selectors: source guards, not native memory evidence."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
assert 'root.menuOpen && root.activePage === "git" && root.gitView === "control"' in s
for demand, expression in (
    ("controlPageDemand && root.localTargetMenuOpen", "root.localTargetResults()"),
    ("controlPageDemand && root.remoteTargetMenuOpen", "root.remoteTargetResults(7)"),
    ("controlPageDemand", "root.remoteActivityPoints()"),
    ("controlPageDemand && root.localTargetMenuOpen", "root.localActivityPoints()"),
):
    assert s.count(demand+" ? "+expression+" : []")==1
for expression in ("root.localTargetResults()", "root.remoteTargetResults(7)", "root.remoteActivityPoints()", "root.localActivityPoints()"):
    assert s.count(expression)==1,expression
assert "const points = root.controlRemoteActivity;" in s
assert "const rows = root.localTargetRows;" in s
assert "model: root.localTargetRows" in s
assert "model: root.remoteTargetRows" in s
assert "model: root.controlLocalActivity" in s
assert "activityPoints: root.controlRemoteActivity" in s
assert "visible: root.controlPageDemand && root.localTargetMenuOpen" in s
print("GitW Control selector demand contracts PASS")
