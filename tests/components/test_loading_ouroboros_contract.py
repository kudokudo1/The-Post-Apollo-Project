"""Loading uses C10's exact outer paths, not the ordinary Reset action."""
from pathlib import Path
from xml.etree import ElementTree as ET
import re
root = Path(__file__).resolve().parents[2]
def read(path):
    return (root / path).read_text()
def paths(path):
    return [p.attrib["d"] for p in ET.parse(root / path).getroot().iter("{http://www.w3.org/2000/svg}path")]
reset = paths("assets/icons/reset-ouroboros.svg")
loading = paths("assets/icons/loading-ouroboros.svg")
native = read("components/LoadingOuroboros.qml")
assert len(reset) == len(loading) == 7
assert loading[0] == reset[0]
for full, hollow in zip(reset[1:], loading[1:]):
    assert hollow.startswith(full + " M")
assert re.findall(r'PathSvg\s*\{ path: "([^"]+)"', native) == reset
assert 'visible && phase === "running" && !reducedMotion' in native
assert 'phase === "success" ? 6' in native
assert 'Math.min(5, Math.floor(displayedProgress * 6))' in native
assert 'onStopped: rotor.rotation = 0' in native
assert 'lifecycle.observedRun' in native and 'lifecycle.failedProgress' in native
assert "MouseArea" not in native and "Timer" not in native and "Process" not in native
button = read("components/LoadingActionButton.qml")
assert "ActionButton {" in button and "ink: button.foregroundColor" in button
assert "Accessible.name: label" in button and "Controls.ToolTip.text: button.Accessible.name" in button
assert not re.search(r'\bon(?:LeftClicked|Clicked|Triggered)\s*:', button)
menu = read("components/TesseractMenu.qml")
assert "LoadingActionButton {" in menu and "onLeftClicked: root.observationRequested()" in menu
assert 'root.observationPhase === "sampled" ? "success"' in menu
assert 'root.observationPhase === "unavailable" ? "failure" : "idle"' in menu
assert "available: root.observationSupported && root.ownerControlsActive && !root.observationBusy" in menu
for name in ("ProjectorW.qml", "PrismW.qml"):
    assert 'observationPhase: root.outputObserver ? root.outputObserver.status : "idle"' in read("widgets/"+name)
# The same content can opt into a genuine repeat receipt; ordinary Reset
# remains static unless the owner explicitly supplies the lifecycle.
content = read("components/ResetActionContent.qml")
assert "property var repeatLifecycle: null" in content
assert "visible: !root.repeatLifecycle" in content
assert "active:!!root.repeatLifecycle" in content
assert 'phase:root.repeatLifecycle?.phase ?? "idle"' in content
assert "progress:root.repeatLifecycle?.progress ?? -1" in content
assert not re.search(r'\bon(?:LeftClicked|Clicked|Triggered)\s*:', content)
for control in ("ActionButton.qml", "ModeButton.qml"):
    assert "property var repeatLifecycle: null" in read("components/"+control)
assert "property bool loadingArtworkEnabled: !!repeatLifecycle" in read("components/ReloadButton.qml")
assert 'property string loadingPhase: repeatLifecycle?.phase ?? "idle"' in read("components/ReloadButton.qml")
assert "property real loadingProgress: repeatLifecycle?.progress ?? -1" in read("components/ReloadButton.qml")
receipt = read("components/RepeatOperationLifecycle.qml")
assert "if (busy) return null;" in receipt and "exact!==activeTicket" in receipt
assert "Timer" not in receipt and "Process" not in receipt
assert "active: reloadButton.loadingArtworkEnabled" in read("components/ReloadButton.qml")
print("Exact C10 silhouette and read-only loading owner contracts PASS")
