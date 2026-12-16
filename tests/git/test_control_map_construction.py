#!/usr/bin/env python3
"""Control map first-demand incubation source contract."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
a=s.index("id: controlMapLoader")
b=s.index("// ===== SYNC CONTROLS",a)
v=s[a:b]
for needle in (
    "active: false", "asynchronous: true", "visible: requested && status === Loader.Ready",
    "readonly property bool requested: root.controlMapDemand",
    "if (requested && !active)", "active = true;",
    "onRequestedChanged: requestConstruction()",
    "Component.onCompleted: requestConstruction()",
    "sourceComponent: FullHistoryMap.GitMapControlHost {",
    "height: visible ? gitControlCamera.branchMapHeight : 0",
    "operatorActive: controlMapLoader.requested",
    "topologyService: controlMapLoader.topologyBackend",
    "custodyController: controlMapLoader.custodyBackend",
    "selectedSha: root.selectedGitCommitSha",
    "root.selectedGitCommitSha === candidate",
):
    assert needle in v, needle
assert "active = false" not in v
assert s[:a].rstrip().endswith("Loader {")
print("Control map first-demand incubation contracts PASS")
