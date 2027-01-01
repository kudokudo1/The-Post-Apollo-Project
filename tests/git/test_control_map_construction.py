#!/usr/bin/env python3
"""Control map first-demand incubation source contract."""
from pathlib import Path
s=(Path(__file__).resolve().parents[2]/"widgets/GitW.qml").read_text()
a=s.index("id: controlMapLoader")
b=s.index("// ===== SYNC CONTROLS",a)
v=s[a:b]
for needle in (
    "active: false", "asynchronous: true", "visible: (requested || warmPresentation) && status === Loader.Ready",
    "readonly property bool requested: root.controlMapDemand",
    "if (requested && !active)", "active = true;",
    "onRequestedChanged: requestConstruction()",
    "Component.onCompleted: requestConstruction()",
    "sourceComponent: FullHistoryMap.GitMapControlHost {",
    "anchors.fill: parent",
    "root.controlMapIntersectsViewport(controlMapSlot.y, height, gitControlCamera.height)",
    "operatorActive: controlMapLoader.requested",
    "topologyService: controlMapLoader.topologyBackend",
    "custodyController: controlMapLoader.custodyBackend",
    "selectedSha: root.selectedGitCommitSha",
    "root.selectedGitCommitSha === candidate",
):
    assert needle in v, needle
assert "active = false" not in v
assert s[:a].rstrip().endswith("Loader {")
assert "id: controlMapSlot" in s[:a]
assert "height: gitControlCamera.branchMapHeight" in s[:a]
assert "root.controlPageDemand && !root.controlMapFrameReady" in s
assert "SHOW BRANCH MAP" not in s and "HIDE BRANCH MAP" not in s
service=(Path(__file__).resolve().parents[2]/"services/git/GitService.qml").read_text()
assert "!gitService.initialControlReadPending" in s
assert service.index('printf "CONTROL_IDENTITY') < service.index("'diag_mark merged_refs'")
assert "if (!refreshContextChanged() && !lastError && parts.length === 4" in service
assert 'snapshot.branchUpstreams.some' in service
assert 'CHECKED-OUT BRANCH OR UPSTREAM CHANGED' in service
assert 'finishedEarlyPull && refreshReadBusy' in service
primary=s.split("component GitPrimaryAction: SharedComponents.ActionButton",1)[1].split(
    "component GitActionButton:",1)[0]
assert "function activateFromGitKeyboard()" in primary
assert "if (enabledAction)\n                triggered(null);" in primary
print("Control map first-demand incubation contracts PASS")
