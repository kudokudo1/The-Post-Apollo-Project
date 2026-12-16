#!/usr/bin/env python3
"""Control output presentation must not format hidden logs."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
a=s.index("id: localOutputText")
b=s.index("NeonScrollBar",a)
v=s[a:b]
assert 'text: !root.controlPageDemand ? ""' in v
assert v.index("!root.controlPageDemand") < v.index("gitOutputPanel.normalGitOutput(")
assert "? gitService.actionOutput" in v
assert "wrapMode: Text.WrapAnywhere" in v
assert "function normalGitOutput(" in s
print("Control output demand contract PASS")
